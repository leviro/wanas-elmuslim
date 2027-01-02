package com.wanas.wanasmuslim.widgets

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Typeface
import android.os.Build
import android.text.SpannableString
import android.text.Spanned
import android.text.style.StyleSpan
import android.widget.RemoteViews
import com.wanas.wanasmuslim.Links
import com.wanas.wanasmuslim.R

/**
 * Permanent notification showing the next prayer countdown and all five prayer
 * times of the next prayer's day. Driven by the same schedule JSON as widgets.
 */
object PrayerNotice {
    const val REFRESH = "com.wanas.wanasmuslim.NOTICE_REFRESH"
    const val REPOST = "com.wanas.wanasmuslim.NOTICE_REPOST"

    private const val CHANNEL = "wanas_prayer_notice"
    private const val ID = 7003

    private val columnIds = intArrayOf(
        R.id.column0,
        R.id.column1,
        R.id.column2,
        R.id.column3,
        R.id.column4,
    )
    private val nameIds = intArrayOf(R.id.name0, R.id.name1, R.id.name2, R.id.name3, R.id.name4)
    private val timeIds = intArrayOf(R.id.time0, R.id.time1, R.id.time2, R.id.time3, R.id.time4)

    fun update(
        context: Context,
        schedule: Schedule? = Schedule.load(context),
        now: Long = System.currentTimeMillis(),
    ) {
        if (schedule == null || !schedule.notice) {
            cancel(context)
            return
        }
        val next = schedule.next(now)
        if (next == null) {
            cancel(context)
            return
        }
        val (day, prayer) = next
        val title = "${prayer.name} · ${prayer.label}"
        val summary = day.prayers.joinToString(" · ") { "${it.name} ${compact(it.label)}" }

        val builder = Notification.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_wanas)
            .setContentTitle(title)
            .setContentText(summary)
            .setWhen(prayer.at)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_STATUS)
            .setColor(context.getColor(R.color.notice_accent))
            .setContentIntent(Links.pending(context, "prayer"))
            .setDeleteIntent(repostIntent(context))
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomContentView(
                render(context, R.layout.notice_collapsed, title, day, prayer, showDate = false),
            )
            .setCustomBigContentView(
                render(context, R.layout.notice_expanded, title, day, prayer, showDate = true),
            )
        if (schedule.city.isNotBlank()) builder.setSubText(schedule.city)

        channel(context).notify(ID, builder.build())
        scheduleRefresh(context, prayer.at + 1_000L)
    }

    fun cancel(context: Context) {
        context.getSystemService(NotificationManager::class.java).cancel(ID)
        context.getSystemService(AlarmManager::class.java).cancel(refreshIntent(context))
    }

    private fun render(
        context: Context,
        layoutId: Int,
        title: String,
        day: Day,
        next: Moment,
        showDate: Boolean,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, layoutId)
        views.setTextViewText(R.id.notice_title, title)
        if (showDate) views.setTextViewText(R.id.notice_date, day.date)
        day.prayers.take(columnIds.size).forEachIndexed { i, moment ->
            val isNext = moment.at == next.at
            val time = compact(moment.label)
            views.setInt(
                columnIds[i],
                "setBackgroundResource",
                if (isNext) R.drawable.notice_next_bg else 0,
            )
            views.setTextViewText(nameIds[i], if (isNext) bold(moment.name) else moment.name)
            views.setTextViewText(timeIds[i], if (isNext) bold(time) else time)
        }
        return views
    }

    private fun compact(label: String): String = label.substringBefore(' ')

    private fun bold(text: String): CharSequence =
        SpannableString(text).apply {
            setSpan(StyleSpan(Typeface.BOLD), 0, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }

    private fun channel(context: Context): NotificationManager {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                context.getString(R.string.notice_channel),
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = context.getString(R.string.notice_channel_about)
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            },
        )
        return manager
    }

    private fun scheduleRefresh(context: Context, at: Long) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val pending = refreshIntent(context)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
        }
    }

    private fun refreshIntent(context: Context): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, PrayerWidget::class.java).setAction(REFRESH),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun repostIntent(context: Context): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, PrayerWidget::class.java).setAction(REPOST),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
}
