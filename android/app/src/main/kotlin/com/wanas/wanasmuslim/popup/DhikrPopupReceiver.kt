package com.wanas.wanasmuslim.popup

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Shows the reminder when its time comes, and sets the next one. */
class DhikrPopupReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == DhikrPopup.FIRE) {
            // The voice is still playing when this returns.
            val pending = goAsync()
            DhikrPopup.fire(context) { pending.finish() }
        }
        DhikrPopup.schedule(context)
    }
}
