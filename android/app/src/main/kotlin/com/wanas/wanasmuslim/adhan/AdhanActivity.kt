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
import android.view.HapticFeedbackConstants
import android.view.View
import android.view.WindowManager
import android.widget.Button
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
            // The window stays while there are questions left to answer.
            if (AdhanService.current == null && answered >= needed) finishAndRemoveTask()
        }
    }

    private var stopOnVolume = false
    private var needed = 0
    private var answered = 0
    private var question: Question? = null

    // The window has the keys while it is in front, ahead of the service.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val volume = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        // Turning it down would be a way round the questions.
        if (volume && answered < needed) return true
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
        stopOnVolume = item.stopOnVolume && item.questions == 0
        needed = item.questions
        answered = 0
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

        showChallenge(ink)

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

    /** In place of the stop button: the sums, and a way out for emergencies. */
    private fun showChallenge(ink: Int) {
        val challenge = findViewById<View>(R.id.adhan_challenge)
        val buttons = findViewById<View>(R.id.adhan_buttons)
        val sound = if (needed == 0) View.VISIBLE else View.GONE
        findViewById<View>(R.id.adhan_volume_label).visibility = sound
        findViewById<View>(R.id.adhan_volume).visibility = sound
        if (needed == 0) {
            challenge.visibility = View.GONE
            buttons.visibility = View.VISIBLE
            return
        }
        challenge.visibility = View.VISIBLE
        buttons.visibility = View.GONE
        findViewById<TextView>(R.id.adhan_progress).setTextColor(ink)
        findViewById<TextView>(R.id.adhan_question).setTextColor(ink)
        findViewById<Button>(R.id.adhan_emergency).apply {
            setTextColor(ink)
            setOnLongClickListener {
                answered = needed
                AdhanService.solved(this@AdhanActivity)
                finishAndRemoveTask()
                true
            }
        }
        ask()
    }

    private fun ask() {
        val next = Question.next()
        question = next
        findViewById<TextView>(R.id.adhan_progress).text = getString(
            R.string.challenge_progress,
            Question.arabic(answered + 1),
            Question.arabic(needed),
        )
        findViewById<TextView>(R.id.adhan_question).text = next.text
        val answers = listOf(
            R.id.adhan_answer_1,
            R.id.adhan_answer_2,
            R.id.adhan_answer_3,
            R.id.adhan_answer_4,
        )
        for ((id, choice) in answers.zip(next.choices)) {
            findViewById<Button>(id).apply {
                text = Question.arabic(choice)
                setOnClickListener { pick(choice) }
            }
        }
    }

    private fun pick(choice: Int) {
        if (choice != question?.answer) {
            window.decorView.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
            ask()
            return
        }
        answered++
        if (answered < needed) {
            ask()
            return
        }
        AdhanService.solved(this)
        awake()
    }

    /** What to do next, in the order the Prophet taught: remember, wash, pray. */
    private fun awake() {
        findViewById<View>(R.id.adhan_challenge).visibility = View.GONE
        findViewById<TextView>(R.id.adhan_title).setText(R.string.challenge_awake)
        findViewById<TextView>(R.id.adhan_body).setText(R.string.challenge_next)
        findViewById<View>(R.id.adhan_buttons).visibility = View.VISIBLE
        findViewById<View>(R.id.adhan_stop).visibility = View.GONE
        findViewById<Button>(R.id.adhan_hide).setText(R.string.challenge_close)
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
