package com.prayertimesasia.app.ui.makers

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.os.Build
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The last time the app closed unexpectedly, as one short plain line. Android keeps this itself
 * (ApplicationExitInfo, Android 11 and later), so nothing extra is stored. It is sent with a note
 * only when the person switches device details on, and the exact line is shown first.
 */
object LastProblem {
    fun describe(reason: Int): String? = when (reason) {
        ApplicationExitInfo.REASON_CRASH, ApplicationExitInfo.REASON_CRASH_NATIVE -> "App closed unexpectedly"
        ApplicationExitInfo.REASON_ANR -> "App stopped answering"
        ApplicationExitInfo.REASON_INITIALIZATION_FAILURE -> "App could not start"
        else -> null
    }

    fun line(what: String, whenMs: Long): String =
        "$what on ${SimpleDateFormat("d MMM", Locale.ENGLISH).format(Date(whenMs))}"

    fun read(context: Context): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        return runCatching {
            val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            am.getHistoricalProcessExitReasons(context.packageName, 0, 10)
                .firstNotNullOfOrNull { e -> describe(e.reason)?.let { line(it, e.timestamp) } }
        }.getOrNull()
    }
}
