package com.wanas.wanasmuslim.popup

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Shows the reminder when its time comes, and sets the next one. */
class DhikrPopupReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == DhikrPopup.FIRE) DhikrPopup.show(context)
        DhikrPopup.schedule(context)
    }
}
