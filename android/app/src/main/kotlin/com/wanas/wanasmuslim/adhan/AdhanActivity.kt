package com.wanas.wanasmuslim.adhan

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.SeekBar
import android.widget.TextView
import com.wanas.wanasmuslim.R
import java.text.DateFormat
import java.util.Date

/**
 * The window of a prayer alert, over the lock screen or other apps: stop the
 * sound, hide the window, or change the volume. Native, so it opens at once.
 */
class AdhanActivity : Activity() {
    private val closer = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (AdhanService.current == null) finishAndRemoveTask()
        }
    }

    private var stopOnVolume = false

    // The window has the keys while it is in front, ahead of the service.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val volume = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        if (!volume || !stopOnVolume) return super.dispatchKeyEvent(event)
        if (event.action == KeyEvent.ACTION_DOWN) {
            AdhanService.stop(this)
            finishAndRemoveTask()
        }
        return true
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        setContentView(R.layout.adhan_window)
        val filter = IntentFilter(AdhanService.FINISHED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(closer, filter, RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(closer, filter)
        }
        show(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        show(intent)
    }

    private fun show(intent: Intent) {
        val item = intent.getStringExtra(AdhanScheduler.EXTRA_ITEM)?.let(AdhanItem::parse)
            ?: return finishAndRemoveTask()
        stopOnVolume = item.stopOnVolume
        // The sky of that time of day, as on the prayer cards.
        findViewById<View>(R.id.adhan_root).setBackgroundResource(
            when (item.prayer) {
                "fajr" -> R.drawable.widget_sky_dawn
                "dhuhr" -> R.drawable.widget_sky_noon
                "asr" -> R.drawable.widget_sky_afternoon
                "maghrib" -> R.drawable.widget_sky_sunset
                else -> R.drawable.widget_sky_night
            },
        )
        val bright = item.prayer == "dhuhr" || item.prayer == "asr"
        val ink = (if (bright) 0xFF0E1D3A else 0xFFFFFFFF).toInt()
        for ((id, text) in listOf(
            R.id.adhan_title to item.title,
            R.id.adhan_body to item.body,
            R.id.adhan_time to DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(item.at)),
        )) {
            findViewById<TextView>(id).apply {
                this.text = text
                setTextColor(ink)
            }
        }
        findViewById<TextView>(R.id.adhan_volume_label).setTextColor(ink)
        findViewById<View>(R.id.adhan_stop).setOnClickListener {
            AdhanService.stop(this)
            finishAndRemoveTask()
        }
        findViewById<View>(R.id.adhan_hide).apply {
            // Hiding leaves the sound playing; the notification stays.
            setOnClickListener { finishAndRemoveTask() }
        }

        val stream = if (item.ringInSilent) AudioManager.STREAM_ALARM else AudioManager.STREAM_NOTIFICATION
        volumeControlStream = stream
        val audio = getSystemService(AudioManager::class.java)
        findViewById<SeekBar>(R.id.adhan_volume).apply {
            max = audio.getStreamMaxVolume(stream)
            progress = audio.getStreamVolume(stream)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(bar: SeekBar, value: Int, fromUser: Boolean) {
                    if (fromUser) {
                        // Silent mode can refuse a change to the notification stream.
                        runCatching { audio.setStreamVolume(stream, value, 0) }
                    }
                }

                override fun onStartTrackingTouch(bar: SeekBar) = Unit
                override fun onStopTrackingTouch(bar: SeekBar) = Unit
            })
        }
    }

    override fun onDestroy() {
        unregisterReceiver(closer)
        super.onDestroy()
    }

    companion object {
        fun intent(context: Context, item: AdhanItem): Intent =
            Intent(context, AdhanActivity::class.java)
                .putExtra(AdhanScheduler.EXTRA_ITEM, item.toJson())
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
    }
}
