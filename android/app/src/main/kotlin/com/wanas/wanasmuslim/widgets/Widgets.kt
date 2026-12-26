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
        if (intent.action == REFRESH) Widgets.updateAll(context) else super.onReceive(context, intent)
    }
}

/** The next prayer only. */
class NextPrayerWidget : AppWidgetProvider() {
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

    private val providers = listOf(PrayerWidget::class.java, NextPrayerWidget::class.java)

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
            val wide = provider == PrayerWidget::class.java
            manager.updateAppWidget(ids, render(context, schedule, now, wide))
        }
        if (placed) scheduleRefresh(context, schedule?.nextChange(now))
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

    /** Redraws at the next change. The half-hour system update covers a late one. */
    private fun scheduleRefresh(context: Context, at: Long?) {
        if (at == null) return
        val alarms = context.getSystemService(AlarmManager::class.java)
        val pending = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, PrayerWidget::class.java).setAction(REFRESH),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        // RTC: it need not wake a sleeping phone, only be right when it is looked at.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            alarms.setExact(AlarmManager.RTC, at + 1000, pending)
        } else {
            alarms.set(AlarmManager.RTC, at + 1000, pending)
        }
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
            "tasks" -> TasksWidget::class.java
            else -> LinksWidget::class.java
        }
        return AppWidgetManager.getInstance(context)
            .requestPinAppWidget(ComponentName(context, provider), null, null)
    }
}
