package com.wanas.wanasmuslim.adhan

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Plays the alarm that just fired, and sets the next one again after anything
 * that drops alarms: a restart, an update or a change of the clock.
 */
class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == AdhanScheduler.FIRE) {
            val item = intent.getStringExtra(AdhanScheduler.EXTRA_ITEM)?.let(AdhanItem::parse)
            if (item != null) {
                AdhanScheduler.played(context, item.at)
                // Older than this, the moment has passed; say nothing.
                if (System.currentTimeMillis() - item.at < 10 * 60_000) {
                    val due = AdhanScheduler.at(context, item.at).ifEmpty { listOf(item) }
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
    }
}
