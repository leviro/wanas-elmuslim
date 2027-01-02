package com.wanas.wanasmuslim.widgets

import android.content.Context
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/** One prayer, with its time already written the way the app writes it. */
data class Moment(
    val name: String,
    val label: String,
    val at: Long,
    val iqamaLabel: String,
    val iqamaAt: Long,
)

/** A day's prayers under the date they are shown with. */
data class Day(val date: String, val prayers: List<Moment>, val key: String = "")

/**
 * The coming prayer times the app handed over, so the widgets can draw while
 * the app is closed. The format is written by lib/app/widget_sync.dart.
 */
class Schedule private constructor(
    val city: String,
    val notice: Boolean,
    private val days: List<Day>,
    private val skies: List<Pair<Long, String>>,
) {
    fun next(now: Long): Pair<Day, Moment>? {
        for (day in days) {
            val prayer = day.prayers.firstOrNull { it.at > now }
            if (prayer != null) return day to prayer
        }
        return null
    }

    /** The prayer whose iqama is still ahead: the running one, else the next. */
    fun awaiting(now: Long): Moment? =
        days.asSequence().flatMap { it.prayers }.firstOrNull { it.iqamaAt > now }

    fun sky(now: Long): String = skies.lastOrNull { it.first <= now }?.second ?: "night"

    /** When a countdown next ends: the coming adhan or iqama. */
    fun nextTarget(now: Long): Long? =
        listOfNotNull(next(now)?.second?.at, awaiting(now)?.iqamaAt).minOrNull()

    /** When the sky behind the widgets next changes. */
    fun nextSky(now: Long): Long? = skies.firstOrNull { it.first > now }?.first

    /** The user's logical day (`yyyy-MM-dd`) at [now]: a day starts at Fajr. */
    fun logicalDay(now: Long): String? {
        var current: Day? = null
        var latestFajr = Long.MIN_VALUE
        for (day in days) {
            val fajr = day.prayers.firstOrNull()?.at ?: continue
            if (fajr <= now && fajr > latestFajr) {
                latestFajr = fajr
                current = day
            }
        }
        if (current == null || current.key.isEmpty()) return null
        val next = nextFajr(now)
        if (next == null && now - latestFajr >= 24L * 60 * 60 * 1000) return null
        return current.key
    }

    /** Epoch millis of the next Fajr after [now], when the next logical day starts. */
    fun nextFajr(now: Long): Long? =
        days.mapNotNull { it.prayers.firstOrNull()?.at }
            .filter { it > now }
            .minOrNull()

    companion object {
        private const val PREFS = "wanas_widgets"
        private const val KEY = "schedule"

        fun save(context: Context, json: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(KEY, json).apply()
        }

        fun raw(context: Context): String? =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)

        fun load(context: Context): Schedule? {
            val json = raw(context) ?: return null
            return try {
                parse(JSONObject(json))
            } catch (_: JSONException) {
                null
            }
        }

        private fun parse(root: JSONObject): Schedule {
            val days = root.getJSONArray("days").map { day ->
                val prayers = day.getJSONArray("prayers").map {
                    Moment(
                        it.getString("name"),
                        it.getString("time"),
                        it.getLong("at"),
                        // A schedule saved before iqama times were handed over.
                        it.optString("iqamaTime"),
                        it.optLong("iqama", it.getLong("at")),
                    )
                }
                val key = day.optString("day").ifEmpty {
                    prayers.firstOrNull()?.let {
                        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(it.at))
                    } ?: ""
                }
                Day(day.getString("date"), prayers, key)
            }
            val skies = root.getJSONArray("skies").map { it.getLong("at") to it.getString("sky") }
            return Schedule(root.getString("city"), root.optBoolean("notice", false), days, skies)
        }

        private fun <T> JSONArray.map(read: (JSONObject) -> T): List<T> =
            (0 until length()).map { read(getJSONObject(it)) }
    }
}
