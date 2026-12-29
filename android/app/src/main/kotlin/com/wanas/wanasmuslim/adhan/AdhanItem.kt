package com.wanas.wanasmuslim.adhan

import org.json.JSONObject

/** One prayer alert or follow-up, as lib/data/reminders/adhan_backend.dart writes it. */
data class AdhanItem(
    val at: Long,
    val prayer: String,
    val event: String,
    val title: String,
    val body: String,
    val popup: Boolean,
    val ringInSilent: Boolean,
    /** Sounds while Do Not Disturb is on. */
    val ringInDnd: Boolean,
    val alarmClock: Boolean,
    val sound: String?,
    val volume: Int?,
    val unless: String? = null,
    val link: String? = null,
    val stopOnVolume: Boolean = false,
    /** Sums to answer before the sound can be stopped; 0 asks none. */
    val questions: Int = 0,
    /** Which ring this is when an unanswered challenge rings again. */
    val attempt: Int = 0,
    /** A try from the settings, not a prayer's time. */
    val preview: Boolean = false,
) {
    /** The alarm stream sounds on a silent phone and under Do Not Disturb. */
    val loud: Boolean get() = ringInSilent || ringInDnd

    fun toJson(): String = JSONObject()
        .put("at", at)
        .put("prayer", prayer)
        .put("event", event)
        .put("title", title)
        .put("body", body)
        .put("popup", popup)
        .put("ringInSilent", ringInSilent)
        .put("ringInDnd", ringInDnd)
        .put("alarmClock", alarmClock)
        .putOpt("sound", sound)
        .putOpt("volume", volume)
        .putOpt("unless", unless)
        .putOpt("link", link)
        .put("stopOnVolume", stopOnVolume)
        .put("questions", questions)
        .put("attempt", attempt)
        .put("preview", preview)
        .toString()

    companion object {
        fun from(map: Map<*, *>): AdhanItem = AdhanItem(
            at = (map["at"] as Number).toLong(),
            prayer = map["prayer"] as String,
            event = map["event"] as String,
            title = map["title"] as String,
            body = map["body"] as String,
            popup = map["popup"] == true,
            ringInSilent = map["ringInSilent"] == true,
            // An item saved before this setting sounded where its alarm did.
            ringInDnd = map["ringInDnd"] as Boolean? ?: (map["ringInSilent"] == true),
            alarmClock = map["alarmClock"] != false,
            sound = map["sound"] as String?,
            volume = (map["volume"] as Number?)?.toInt(),
            unless = map["unless"] as String?,
            link = map["link"] as String?,
            stopOnVolume = map["stopOnVolume"] == true,
            questions = (map["questions"] as Number?)?.toInt() ?: 0,
            attempt = (map["attempt"] as Number?)?.toInt() ?: 0,
            preview = map["preview"] == true,
        )

        fun parse(json: String): AdhanItem {
            val o = JSONObject(json)
            return from(o.keys().asSequence().associateWith { o.get(it) })
        }
    }
}
