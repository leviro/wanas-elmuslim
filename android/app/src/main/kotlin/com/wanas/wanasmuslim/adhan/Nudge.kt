package com.wanas.wanasmuslim.adhan

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import com.wanas.wanasmuslim.Links
import com.wanas.wanasmuslim.R
import com.wanas.wanasmuslim.UserDb

/**
 * A follow-up on something still open: "did you pray?", or adhkar not read yet.
 * Whether it is still open is decided when it is due, so a tick from the app or
 * the widget silences it.
 */
object Nudge {
    private const val CHANNEL = "wanas_nudge"

    fun show(context: Context, item: AdhanItem) {
        val task = item.unless ?: return
        if (task in UserDb.ticked(context, UserDb.day(context, item.at))) return
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                context.getString(R.string.nudge_channel),
                NotificationManager.IMPORTANCE_HIGH,
            ),
        )
        // One per task, so a repeat replaces the one before it.
        manager.notify(
            task.hashCode(),
            Notification.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_wanas)
                .setContentTitle(item.title)
                .setContentText(item.body)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .setContentIntent(Links.pending(context, item.link ?: "tasks"))
                .build(),
        )
    }
}
