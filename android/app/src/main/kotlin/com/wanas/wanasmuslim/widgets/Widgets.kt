package com.wanas.wanasmuslim.widgets

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import com.wanas.wanasmuslim.Links
import com.wanas.wanasmuslim.R

private const val REFRESH = "com.wanas.wanasmuslim.WIDGET_REFRESH"

/** City, next prayer with a countdown, and the day's five times. */
class PrayerWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        Widgets.updateAll(context)

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            REFRESH, PrayerNotice.REFRESH -> Widgets.updateAll(context)
            PrayerNotice.REPOST -> PrayerNotice.update(context)
            else -> super.onReceive(context, intent)
        }
    }
}

/** The next prayer only. */
class NextPrayerWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        Widgets.updateAll(context)
}

/** A strip with the next prayer and its iqama. */
class IqamaWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        Widgets.updateAll(context)
}

/** One tap into the sections used most. */
class LinksWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = RemoteViews(context.packageName, R.layout.widget_links)
        for ((id, link) in listOf(
            R.id.link_quran to "quran:resume",
            R.id.link_adhkar to "adhkar",
            R.id.link_tasbih to "tasbih",
            R.id.link_prayer to "prayer",
        )) {
            views.setOnClickPendingIntent(id, Links.pending(context, link))
        }
        manager.updateAppWidget(ids, views)
    }
}

object Widgets {
    private val nameIds = intArrayOf(R.id.name0, R.id.name1, R.id.name2, R.id.name3, R.id.name4)
    private val timeIds = intArrayOf(R.id.time0, R.id.time1, R.id.time2, R.id.time3, R.id.time4)

    private val backgrounds = mapOf(
        "night" to R.drawable.widget_sky_night,
        "dawn" to R.drawable.widget_sky_dawn,
        "sunrise" to R.drawable.widget_sky_sunrise,
        "noon" to R.drawable.widget_sky_noon,
        "afternoon" to R.drawable.widget_sky_afternoon,
        "sunset" to R.drawable.widget_sky_sunset,
    )

    /** Ink on the daytime skies, white on the others, as in lib/theme/sky.dart. */
    private class Ink(sky: String) {
        private val bright = sky == "sunrise" || sky == "noon" || sky == "afternoon"
        val on = (if (bright) 0xFF0E1D3A else 0xFFFFFFFF).toInt()
        val muted = (if (bright) 0xC70E1D3A else 0xC7FFFFFF).toInt()
        val highlight = (if (bright) 0xFF6E2C0B else 0xFFFFD29A).toInt()
    }

    private val providers = listOf(
        PrayerWidget::class.java,
        NextPrayerWidget::class.java,
        IqamaWidget::class.java,
    )

    fun updateAll(context: Context) {
        Tasks.update(context)
        val manager = AppWidgetManager.getInstance(context)
        val schedule = Schedule.load(context)
        val now = System.currentTimeMillis()
        var placed = false
        for (provider in providers) {
            val ids = manager.getAppWidgetIds(ComponentName(context, provider))
            if (ids.isEmpty()) continue
            placed = true
            manager.updateAppWidget(
                ids,
                if (provider == IqamaWidget::class.java) {
                    strip(context, schedule, now)
                } else {
                    render(context, schedule, now, provider == PrayerWidget::class.java)
                },
            )
        }
        PrayerNotice.update(context, schedule, now)
        if (placed && schedule != null) scheduleRefresh(context, schedule, now)
    }

    private fun render(context: Context, schedule: Schedule?, now: Long, wide: Boolean): RemoteViews {
        val views = RemoteViews(
            context.packageName,
            if (wide) R.layout.widget_prayer else R.layout.widget_next,
        )
        val sky = schedule?.sky(now) ?: "night"
        val ink = Ink(sky)
        views.setInt(R.id.root, "setBackgroundResource", backgrounds.getValue(sky))
        views.setOnClickPendingIntent(R.id.root, Links.pending(context, "prayer"))
        for (id in intArrayOf(R.id.city, R.id.next_name, R.id.next_time, R.id.countdown)) {
            views.setTextColor(id, ink.on)
        }
        views.setTextColor(R.id.next_time, ink.highlight)

        val next = schedule?.next(now)
        if (schedule == null || next == null) {
            views.setTextViewText(R.id.next_name, context.getString(R.string.widget_empty))
            views.setTextViewTextSize(R.id.next_name, android.util.TypedValue.COMPLEX_UNIT_SP, 14f)
            for (id in intArrayOf(R.id.city, R.id.next_time, R.id.countdown)) {
                views.setViewVisibility(id, View.GONE)
            }
            if (wide) {
                views.setViewVisibility(R.id.date, View.GONE)
                views.setViewVisibility(R.id.times, View.GONE)
            }
            return views
        }
        val (day, prayer) = next
        // A launcher redraws over the views it has, so what the empty state
        // changed is set back.
        views.setTextViewTextSize(
            R.id.next_name,
            android.util.TypedValue.COMPLEX_UNIT_SP,
            if (wide) 20f else 22f,
        )
        for (id in intArrayOf(R.id.city, R.id.next_time, R.id.countdown)) {
            views.setViewVisibility(id, View.VISIBLE)
        }
        if (wide) {
            views.setViewVisibility(R.id.date, View.VISIBLE)
            views.setViewVisibility(R.id.times, View.VISIBLE)
        }
        views.setTextViewText(R.id.city, schedule.city)
        views.setTextViewText(R.id.next_name, prayer.name)
        views.setTextViewText(R.id.next_time, prayer.label)
        views.setChronometer(
            R.id.countdown,
            SystemClock.elapsedRealtime() + (prayer.at - now),
            context.getString(R.string.widget_remaining),
            true,
        )
        views.setChronometerCountDown(R.id.countdown, true)
        if (wide) {
            views.setTextViewText(R.id.date, day.date)
            views.setTextColor(R.id.date, ink.muted)
            day.prayers.take(nameIds.size).forEachIndexed { i, moment ->
                val isNext = moment.at == prayer.at
                views.setTextViewText(nameIds[i], moment.name)
                views.setTextViewText(timeIds[i], moment.label)
                views.setTextColor(nameIds[i], if (isNext) ink.highlight else ink.muted)
                views.setTextColor(timeIds[i], if (isNext) ink.highlight else ink.on)
            }
        }
        return views
    }

    /**
     * Before the adhan it counts down to it; between the adhan and the iqama it
     * keeps that prayer and counts down to the iqama.
     */
    private fun strip(context: Context, schedule: Schedule?, now: Long): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_iqama)
        val sky = schedule?.sky(now) ?: "night"
        val ink = Ink(sky)
        views.setInt(R.id.root, "setBackgroundResource", backgrounds.getValue(sky))
        views.setOnClickPendingIntent(R.id.root, Links.pending(context, "prayer"))
        for (id in intArrayOf(R.id.next_name, R.id.countdown, R.id.iqama_time)) {
            views.setTextColor(id, ink.on)
        }
        views.setTextColor(R.id.next_time, ink.highlight)
        for (id in intArrayOf(R.id.countdown_label, R.id.iqama_label)) {
            views.setTextColor(id, ink.muted)
        }
        val rest = intArrayOf(
            R.id.next_time,
            R.id.countdown,
            R.id.countdown_label,
            R.id.iqama_time,
            R.id.iqama_label,
        )
        val prayer = schedule?.awaiting(now)
        if (prayer == null) {
            views.setTextViewText(R.id.next_name, context.getString(R.string.widget_empty))
            views.setTextViewTextSize(R.id.next_name, android.util.TypedValue.COMPLEX_UNIT_SP, 13f)
            for (id in rest) views.setViewVisibility(id, View.GONE)
            return views
        }
        for (id in rest) views.setViewVisibility(id, View.VISIBLE)
        views.setTextViewTextSize(R.id.next_name, android.util.TypedValue.COMPLEX_UNIT_SP, 18f)
        views.setTextViewText(R.id.next_name, prayer.name)
        views.setTextViewText(R.id.next_time, prayer.label)
        views.setTextViewText(R.id.iqama_time, prayer.iqamaLabel)
        val called = prayer.at <= now
        views.setTextViewText(
            R.id.countdown_label,
            context.getString(if (called) R.string.widget_to_iqama else R.string.widget_to_adhan),
        )
        val target = if (called) prayer.iqamaAt else prayer.at
        views.setChronometer(R.id.countdown, SystemClock.elapsedRealtime() + (target - now), null, true)
        views.setChronometerCountDown(R.id.countdown, true)
        return views
    }

    /**
     * A countdown left alone runs below zero, so its end is set as an alarm
     * clock: some phones hold every other alarm back for most of an hour (seen
     * on a realme 11). The sky behind it can wait.
     */
    private fun scheduleRefresh(context: Context, schedule: Schedule, now: Long) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        fun refresh(code: Int) = PendingIntent.getBroadcast(
            context,
            code,
            Intent(context, PrayerWidget::class.java).setAction(REFRESH),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        schedule.nextTarget(now)?.let {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
                alarms.setAlarmClock(
                    AlarmManager.AlarmClockInfo(it + 1000, Links.pending(context, "prayer")),
                    refresh(0),
                )
            } else {
                alarms.set(AlarmManager.RTC_WAKEUP, it + 1000, refresh(0))
            }
        }
        schedule.nextSky(now)?.let { alarms.set(AlarmManager.RTC, it + 1000, refresh(1)) }
    }

    /**
     * ColorOS launchers accept a request to place a widget and then never show
     * it (seen on a realme 11), so the app does not offer it there.
     */
    private val ignoresPinRequests = setOf("oppo", "realme", "oneplus")

    fun canPin(context: Context): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            Build.MANUFACTURER.lowercase() !in ignoresPinRequests &&
            AppWidgetManager.getInstance(context).isRequestPinAppWidgetSupported

    /** Asks the launcher to place a widget. False when it cannot. */
    fun pin(context: Context, kind: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || !canPin(context)) return false
        val provider = when (kind) {
            "prayer" -> PrayerWidget::class.java
            "next" -> NextPrayerWidget::class.java
            "iqama" -> IqamaWidget::class.java
            "tasks" -> TasksWidget::class.java
            else -> LinksWidget::class.java
        }
        return AppWidgetManager.getInstance(context)
            .requestPinAppWidget(ComponentName(context, provider), null, null)
    }
}
