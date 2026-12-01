package com.prayertimesasia.core

/**
 * Device details a person can choose to send with a note, so the team can find a problem faster.
 * Only plain facts about the app and the phone. Never a name, an email, an exact location or an
 * advertising ID. The same lines are shown to the person before anything is sent.
 * Same keys and wording as web/src/core/deviceDetails.ts and the iPhone app.
 */
data class DetailLine(val key: String, val label: String, val value: String)

object DeviceDetails {
    const val REPLY_YES = "We will write back soon."
    const val REPLY_NO = "Your note has been passed to the team."

    data class Input(
        val product: String,
        val version: String,
        val system: String,
        val language: String,
        val screen: String,
        /** "Yes" or "No". */
        val alerts: String? = null,
        val look: String,
        val theme: String,
        val largeText: Boolean,
        val countryCode: String? = null,
        val city: String? = null,
        val lastProblem: String? = null,
        val more: List<DetailLine> = emptyList(),
    )

    /** The lines shown and sent, in the same order as the web app. */
    fun lines(i: Input): List<DetailLine> = buildList {
        add(DetailLine("device_product", "Product", i.product))
        add(DetailLine("device_version", "Version", i.version))
        add(DetailLine("device_system", "System", i.system))
        add(DetailLine("device_language", "Language", i.language))
        add(DetailLine("device_look", "Look", "${i.look}, ${i.theme}"))
        add(DetailLine("device_text_size", "Text size", if (i.largeText) "Large" else "Normal"))
        add(DetailLine("device_screen", "Screen", i.screen))
        i.alerts?.let { add(DetailLine("device_alerts", "Alerts allowed", it)) }
        if (!i.countryCode.isNullOrEmpty()) add(DetailLine("device_country", "Country", i.countryCode.uppercase()))
        if (!i.city.isNullOrEmpty()) add(DetailLine("device_city", "City", i.city))
        addAll(i.more)
        if (!i.lastProblem.isNullOrEmpty()) add(DetailLine("device_last_problem", "Last problem", i.lastProblem))
    }

    /** The lines as plain text, added to the note itself so they are there even without the form fields. */
    fun text(lines: List<DetailLine>): String = (listOf("Device details") + lines.map { "${it.label}: ${it.value}" }).joinToString("\n")
}
