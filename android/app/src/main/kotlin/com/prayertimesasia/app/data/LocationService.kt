package com.prayertimesasia.app.data

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.app.PendingIntent
import android.content.Intent
import com.prayertimesasia.app.alarms.TravelReceiver
import android.os.Build
import android.os.Looper
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import com.prayertimesasia.core.AsiaRegions
import com.prayertimesasia.core.Cities
import com.prayertimesasia.core.Coordinates
import com.prayertimesasia.core.Place
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.util.Locale
import java.util.TimeZone
import kotlin.coroutines.resume

/**
 * GPS position through the platform LocationManager - no Google Play services,
 * so it works on any Android. One good fix is enough for prayer times; the
 * position never leaves the phone.
 */
/**
 * "Follow me when I travel" needs "Allow all the time" location, which Google Play must approve first.
 * Until that is approved this stays false: no background permission is asked for, the switch and the
 * one-time question are hidden, and the place still updates whenever the app is opened.
 */
const val TRAVEL_FOLLOW_AVAILABLE = false

class LocationService(private val context: Context) {
    private val manager = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager?
    private var listener: LocationListener? = null

    val hasPermission: Boolean
        get() = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

    /** "Allow all the time" is given (Android 10 and later; earlier versions have no separate switch). */
    val hasBackgroundPermission: Boolean
        get() = Build.VERSION.SDK_INT < 29 ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_BACKGROUND_LOCATION) == PackageManager.PERMISSION_GRANTED

    private fun travelIntent() = PendingIntent.getBroadcast(context, 7,
        Intent(context, TravelReceiver::class.java),
        // The system adds the location to this intent, so it must be mutable.
        PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0))

    /** Follow me when I travel: ask for a note only after a big move (about 2 km, at most every 10 minutes), which uses almost no battery. */
    @SuppressLint("MissingPermission")
    fun startFollowing() {
        val lm = manager ?: return
        if (!TRAVEL_FOLLOW_AVAILABLE || !hasPermission || !hasBackgroundPermission) return
        val provider = if (LocationManager.NETWORK_PROVIDER in lm.getProviders(true)) LocationManager.NETWORK_PROVIDER else LocationManager.PASSIVE_PROVIDER
        runCatching { lm.requestLocationUpdates(provider, 10 * 60_000L, 2000f, travelIntent()) }
    }

    fun stopFollowing() {
        runCatching { manager?.removeUpdates(travelIntent()) }
    }

    /** Starts listening (if allowed) and reports the last known fix straight away. */
    @SuppressLint("MissingPermission")
    fun refresh(onLocation: (Location) -> Unit) {
        val lm = manager ?: return
        if (!hasPermission) return
        stop()
        val providers = runCatching { lm.getProviders(true) }.getOrDefault(emptyList())
        // The last known fix can be days old and from another town or country;
        // alerts are written days ahead with its times, so only a recent one.
        providers.mapNotNull { runCatching { lm.getLastKnownLocation(it) }.getOrNull() }
            .maxByOrNull { it.time }?.takeIf { usable(it) }?.let(onLocation)
        val l = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (usable(location)) onLocation(location)
                if (location.hasAccuracy() && location.accuracy < 1000) stop()
            }

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: android.os.Bundle?) {}
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
        }
        listener = l
        for (p in listOf(LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER)) {
            if (p in providers) runCatching { lm.requestLocationUpdates(p, 10_000L, 500f, l, Looper.getMainLooper()) }
        }
    }

    /** Fresh (10 minutes) and, with precise location allowed, within 3 km: a rough cell guess can land across a border. */
    private fun usable(location: Location): Boolean {
        if (System.currentTimeMillis() - location.time > 10 * 60_000L) return false
        val precise = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        return !(precise && location.hasAccuracy() && location.accuracy > 3000)
    }

    private var preciseListener: LocationListener? = null

    /** Precise location is allowed, not only approximate. */
    val hasPrecisePermission: Boolean
        get() = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

    /** Location is switched on for the whole phone. */
    val isPhoneLocationOn: Boolean
        get() = manager?.let { LocationManagerCompat.isLocationEnabled(it) } ?: false

    /**
     * Near the Kaaba a few hundred metres matter, so while the Qibla screen is open there the GPS stays on and
     * follows a person walking. Every fix is reported as it comes. Always paired with [stopPrecise].
     */
    @SuppressLint("MissingPermission")
    fun startPrecise(onFix: (Location) -> Unit) {
        val lm = manager ?: return
        if (!hasPermission) return
        stopPrecise()
        val providers = runCatching { lm.getProviders(true) }.getOrDefault(emptyList())
        val l = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                // Some phones hand back a saved fix first. One with no accuracy could be anywhere, so it is not used.
                if (System.currentTimeMillis() - location.time < 30_000L && location.hasAccuracy()) onFix(location)
            }

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: android.os.Bundle?) {}
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
        }
        preciseListener = l
        for (p in listOf(LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER)) {
            if (p in providers) runCatching { lm.requestLocationUpdates(p, 2_000L, 0f, l, Looper.getMainLooper()) }
        }
    }

    fun stopPrecise() {
        preciseListener?.let { l -> runCatching { manager?.removeUpdates(l) } }
        preciseListener = null
    }

    fun stop() {
        listener?.let { l -> runCatching { manager?.removeUpdates(l) } }
        listener = null
    }

    /** A place for a fix: reverse-geocoded when a geocoder is available, else a guess from the phone's time zone. */
    suspend fun place(location: Location): Place {
        val coords = Coordinates(location.latitude, location.longitude)
        val tz = TimeZone.getDefault().id
        val offline = offlinePlace(location)
        val address = reverse(location.latitude, location.longitude) ?: return offline
        val code = address.countryCode
        return Place(
            name = address.subLocality ?: address.locality ?: address.adminArea ?: address.countryName ?: "Current location",
            region = if (address.subLocality != null) address.locality else address.adminArea,
            countryCode = code,
            countryName = AsiaRegions.profile(code)?.name ?: address.countryName,
            timeZoneId = tz,
            coordinates = coords,
            district = address.subAdminArea,
        )
    }

    /** A quick guess with no network: the fix, and the country from the phone's time zone. */
    fun offlinePlace(location: Location): Place {
        val tz = TimeZone.getDefault().id
        val guess = AsiaRegions.countryCode(tz)
        return Place(name = "Current location", countryCode = guess, countryName = AsiaRegions.profile(guess)?.name,
            timeZoneId = tz, coordinates = Coordinates(location.latitude, location.longitude))
    }

    private suspend fun reverse(lat: Double, lng: Double): Address? {
        if (!Geocoder.isPresent()) return null
        val geocoder = Geocoder(context, Locale.ENGLISH)
        return if (Build.VERSION.SDK_INT >= 33) {
            suspendCancellableCoroutine { cont ->
                runCatching {
                    geocoder.getFromLocation(lat, lng, 1, object : Geocoder.GeocodeListener {
                        override fun onGeocode(addresses: MutableList<Address>) { if (cont.isActive) cont.resume(addresses.firstOrNull()) }
                        override fun onError(errorMessage: String?) { if (cont.isActive) cont.resume(null) }
                    })
                }.onFailure { if (cont.isActive) cont.resume(null) }
            }
        } else {
            withContext(Dispatchers.IO) {
                @Suppress("DEPRECATION")
                runCatching { geocoder.getFromLocation(lat, lng, 1)?.firstOrNull() }.getOrNull()
            }
        }
    }

    /**
     * City search for planning a trip or when GPS is off: the built-in list of
     * Asian cities first (works offline), then the phone's own geocoder if it has one.
     */
    suspend fun search(query: String): List<Place> {
        val local = Cities.search(query).map { it.place() }
        if (query.trim().length < 3 || !Geocoder.isPresent()) return local
        val geocoder = Geocoder(context, Locale.ENGLISH)
        val found: List<Address> = if (Build.VERSION.SDK_INT >= 33) {
            suspendCancellableCoroutine { cont ->
                runCatching {
                    geocoder.getFromLocationName(query, 6, object : Geocoder.GeocodeListener {
                        override fun onGeocode(addresses: MutableList<Address>) { if (cont.isActive) cont.resume(addresses.toList()) }
                        override fun onError(errorMessage: String?) { if (cont.isActive) cont.resume(emptyList()) }
                    })
                }.onFailure { if (cont.isActive) cont.resume(emptyList()) }
            }
        } else {
            withContext(Dispatchers.IO) {
                @Suppress("DEPRECATION")
                runCatching { geocoder.getFromLocationName(query, 6) ?: emptyList() }.getOrDefault(emptyList())
            }
        }
        val geocoded = found.filter { it.hasLatitude() && it.hasLongitude() }.map { a ->
            val coords = Coordinates(a.latitude, a.longitude)
            val code = a.countryCode
            Place(
                name = a.featureName?.takeIf { it.any(Char::isLetter) } ?: a.locality ?: a.adminArea ?: query,
                region = a.adminArea,
                countryCode = code,
                countryName = AsiaRegions.profile(code)?.name ?: a.countryName,
                timeZoneId = Cities.zoneFor(coords, code) ?: TimeZone.getDefault().id,
                coordinates = coords,
                district = a.subAdminArea,
            )
        }
        return (local + geocoded.filter { g -> local.none { it.isNear(g) } }).take(12)
    }
}
