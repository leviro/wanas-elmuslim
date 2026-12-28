package com.wanas.wanasmuslim.adhan

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.wanas.wanasmuslim.widgets.Widgets

/**
 * Plays the alarm that just fired, and sets the next one again after anything
 * that drops alarms: a restart, an update or a change of the clock.
 */
class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == AdhanScheduler.RETRY) {
            intent.getStringExtra(AdhanScheduler.EXTRA_ITEM)?.let(AdhanItem::parse)
                ?.let { AdhanService.play(context, it) }
            return
        }
        if (intent.action == AdhanScheduler.FIRE) {
            val item = intent.getStringExtra(AdhanScheduler.EXTRA_ITEM)?.let(AdhanItem::parse)
            if (item != null) {
                AdhanScheduler.played(context, item)
                // Older than this, the moment has passed; say nothing.
                if (System.currentTimeMillis() - item.at < 10 * 60_000) {
                    val due = AdhanScheduler.dueWith(context, item).ifEmpty { listOf(item) }
                    for (each in due) {
                        if (each.event == "nudge") {
                            Nudge.show(context, each)
                        } else {
                            AdhanService.play(context, each)
                        }
                    }
                }
            }
        }
        AdhanScheduler.setNext(context)
        // A prayer alert, a restart or a clock change moves the widgets on too,
        // in case their own alarm was held back or lost.
        Widgets.updateAll(context)
    }
}
