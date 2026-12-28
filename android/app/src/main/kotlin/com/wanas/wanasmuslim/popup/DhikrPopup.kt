package com.wanas.wanasmuslim.popup

import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.LayoutInflater
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.widget.TextView
import com.wanas.wanasmuslim.PREVIEW_VOLUME
import com.wanas.wanasmuslim.R
import com.wanas.wanasmuslim.adhan.AdhanService
import com.wanas.wanasmuslim.adhan.Recordings
import com.wanas.wanasmuslim.setShare
import java.io.File
import kotlin.math.abs
import kotlin.math.min
import kotlin.random.Random
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * A dhikr now and then: a small window over whatever is on the screen for a
 * few seconds (a tap closes it, a drag moves it), its voice, or both. The
 * settings come from lib/data/dhikr_popup.dart.
 */
object DhikrPopup {
    const val FIRE = "com.wanas.wanasmuslim.DHIKR_POPUP"
    private const val PREFS = "wanas_popup"
    private val handler = Handler(Looper.getMainLooper())
    private var window: View? = null
    private var screenOff: BroadcastReceiver? = null
    private var player: MediaPlayer? = null
    private var onSilent: (() -> Unit)? = null
    private var restoreVolume: (() -> Unit)? = null

    /** A sound: the user's own file, or a sealed recording. */
    private data class Clip(val path: String? = null, val sealed: String? = null)

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun config(context: Context): JSONObject? = try {
        prefs(context).getString("config", null)?.let(::JSONObject)
    } catch (_: JSONException) {
        null
    }

    /** Keeps [json]; the coming time only moves when something changed. */
    fun configure(context: Context, json: String) {
        val changed = prefs(context).getString("config", null) != json
        val wasLeft = config(context)?.optBoolean("left")
        prefs(context).edit().putString("config", json).apply()
        // Picking a corner brings it back from wherever it was dragged.
        if (wasLeft != null && wasLeft != config(context)?.optBoolean("left")) {
            prefs(context).edit().remove("x").remove("y").apply()
        }
        val due = prefs(context).getLong("next", 0) - SystemClock.elapsedRealtime()
        // Not due within the longest interval also means the phone restarted.
        if (changed || due <= 0 || due > 61 * 60_000L) schedule(context)
    }

    fun schedule(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val pending = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, DhikrPopupReceiver::class.java).setAction(FIRE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarms.cancel(pending)
        val config = config(context)
        if (config == null || !(windowOn(config) || voiceOn(config))) {
            dismiss(context)
            return
        }
        val every = config.optInt("every")
        val minutes = if (every > 0) every else Random.nextInt(1, 16)
        val at = SystemClock.elapsedRealtime() + minutes * 60_000L
        prefs(context).edit().putLong("next", at).apply()
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        // With the screen off there is nobody to show it to, so it waits for the
        // phone to wake; a voice asked for then has to wake it.
        if (voiceOn(config) && config.optString("soundWhen", "unlocked") != "unlocked") {
            if (exact) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, at, pending)
            } else {
                alarms.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, at, pending)
            }
        } else if (exact) {
            alarms.setExact(AlarmManager.ELAPSED_REALTIME, at, pending)
        } else {
            alarms.set(AlarmManager.ELAPSED_REALTIME, at, pending)
        }
    }

    /** Whether someone is looking at an unlocked phone with nothing urgent on. */
    private fun quiet(context: Context): Boolean =
        context.getSystemService(PowerManager::class.java).isInteractive &&
            !context.getSystemService(KeyguardManager::class.java).isKeyguardLocked &&
            context.getSystemService(AudioManager::class.java).mode == AudioManager.MODE_NORMAL &&
            AdhanService.current == null

    /**
     * One reminder: the window, the voice, or both, as the user chose. [done]
     * is called when nothing more will be heard.
     */
    fun fire(context: Context, test: Boolean = false, done: () -> Unit = {}) {
        val app = context.applicationContext
        val config = config(app)
        val phrases = config?.optJSONArray("phrases")
        if (config == null || phrases == null || phrases.length() == 0) return done()
        // The built-in phrases come first, so theirs is also the voice's number.
        val index = Random.nextInt(phrases.length())
        val phrase = phrases.getString(index)
        val shown = windowOn(config) && (test || quiet(app)) && show(app, config, phrase)
        // A try skips the lock choice; silence still holds.
        if (!voiceOn(config) || !audible(app) || !(test || heardNow(app, config))) return done()
        // With the window up, only a recording of its very words; on its own,
        // any dhikr.
        val clip = if (shown) {
            clipOf(app, config, index, phrase)
        } else {
            anyClip(app, config, phrases)
        }
        val media = config.optString("path") == "media"
        if (clip == null) done() else speak(app, clip, media, preview = test, done = done)
    }

    private fun windowOn(config: JSONObject) =
        config.optBoolean("screen", config.optBoolean("on"))

    // Settings saved before the two switches kept the voice under the window's.
    private fun voiceOn(config: JSONObject) =
        config.optBoolean("voice") && (config.has("screen") || config.optBoolean("on"))

    /** Silent, vibrate, Do Not Disturb, a call and the adhan all mute it. */
    private fun audible(context: Context): Boolean {
        val audio = context.getSystemService(AudioManager::class.java)
        val filter = context.getSystemService(NotificationManager::class.java)
            .currentInterruptionFilter
        return audio.ringerMode == AudioManager.RINGER_MODE_NORMAL &&
            filter <= NotificationManager.INTERRUPTION_FILTER_ALL &&
            audio.mode == AudioManager.MODE_NORMAL && AdhanService.current == null
    }

    /** Whether the phone is locked or not, as the user chose. */
    private fun heardNow(context: Context, config: JSONObject): Boolean {
        val open = context.getSystemService(PowerManager::class.java).isInteractive &&
            !context.getSystemService(KeyguardManager::class.java).isKeyguardLocked
        return when (config.optString("soundWhen", "unlocked")) {
            "both" -> true
            "locked" -> !open
            else -> open
        }
    }

    /** The user's file for [phrase], else the reciter saying it. */
    private fun clipOf(context: Context, config: JSONObject, index: Int, phrase: String): Clip? {
        val own = config.optJSONObject("sounds")?.optString(phrase).orEmpty()
        if (own.isNotEmpty() && File(own).exists()) return Clip(path = own)
        val name = Recordings.phrase(index)
        return if (Recordings.has(context, name)) Clip(sealed = name) else null
    }

    private fun anyClip(context: Context, config: JSONObject, phrases: JSONArray): Clip? =
        (0 until phrases.length())
            .mapNotNull { clipOf(context, config, it, phrases.getString(it)) }
            .randomOrNull()

    /** The floating window with [phrase]; false when it cannot be drawn now. */
    private fun show(app: Context, config: JSONObject, phrase: String): Boolean {
        if (!Settings.canDrawOverlays(app) || window != null) return false
        val manager = app.getSystemService(WindowManager::class.java)
        val metrics = app.resources.displayMetrics
        fun px(dp: Int) = (dp * metrics.density).toInt()
        val view = LayoutInflater.from(app).inflate(R.layout.popup_dhikr, null)
        val card = view.findViewById<View>(R.id.popup_card)
        val label = view.findViewById<TextView>(R.id.popup_text)
        label.typeface = font(app)
        label.text = phrase
        // The card stays within 300dp; 48dp of it is padding and the glyph.
        label.maxWidth = min((metrics.widthPixels * 0.9f).toInt(), px(300)) - px(48)
        fun measure() = view.measure(
            View.MeasureSpec.makeMeasureSpec(metrics.widthPixels, View.MeasureSpec.AT_MOST),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
        )
        measure()
        if (label.lineCount >= 3) label.setLineSpacing(0f, 1.25f)
        measure()
        // A long one gets smaller letters, down to 13dp. It is never cut: these
        // are words of worship, and the user's own.
        var size = label.textSize
        while (view.measuredHeight > metrics.heightPixels * 0.55f && size > px(13)) {
            size -= metrics.density
            label.setTextSize(TypedValue.COMPLEX_UNIT_PX, size)
            measure()
        }
        label.gravity = if (label.lineCount > 1) Gravity.START else Gravity.CENTER
        measure()

        // The window is wider than the card by the shadow's room on each side.
        val gutter = px(10)
        val margin = px(12) - gutter
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            // Never takes the keyboard or the touches around it. Shadows need
            // hardware drawing.
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        )
        params.gravity = Gravity.TOP or Gravity.LEFT
        val side = config.optBoolean("left")
        val saved = prefs(app)
        // A spot it was dragged to holds until a corner is picked again.
        val moved = saved.contains("x")
        val maxX = (metrics.widthPixels - view.measuredWidth).coerceAtLeast(0)
        val maxY = (metrics.heightPixels - view.measuredHeight).coerceAtLeast(0)
        params.x = if (moved) {
            (saved.getFloat("x", 0f) * maxX).toInt()
        } else {
            if (side) margin else maxX - margin
        }.coerceIn(0, maxX)
        params.y = if (moved) {
            (saved.getFloat("y", 0f) * maxY).toInt()
        } else {
            // Under an app's top bar.
            px(64) - gutter
        }.coerceIn(0, maxY)

        val slop = ViewConfiguration.get(app).scaledTouchSlop
        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var dragged = false
        view.setOnTouchListener { v, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX
                    downY = event.rawY
                    startX = params.x
                    startY = params.y
                    dragged = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downX
                    val dy = event.rawY - downY
                    dragged = dragged || abs(dx) > slop || abs(dy) > slop
                    if (dragged && window != null) {
                        card.alpha = 0.92f
                        params.x = (startX + dx.toInt()).coerceIn(0, maxX)
                        params.y = (startY + dy.toInt()).coerceIn(0, maxY)
                        manager.updateViewLayout(v, params)
                    }
                }
                MotionEvent.ACTION_UP -> if (dragged) {
                    card.alpha = 1f
                    // Kept as a share of the screen, so a rotation keeps it inside.
                    saved.edit()
                        .putFloat("x", if (maxX == 0) 0f else params.x.toFloat() / maxX)
                        .putFloat("y", if (maxY == 0) 0f else params.y.toFloat() / maxY)
                        .apply()
                } else {
                    v.performClick()
                }
            }
            true
        }
        view.setOnClickListener { dismiss(app, fade = true, tapped = true) }

        try {
            manager.addView(view, params)
        } catch (_: RuntimeException) {
            // The permission went away between the check and now.
            return false
        }
        window = view
        // Slides in a little from the nearer side. These animations follow the
        // phone's animation setting.
        card.alpha = 0f
        card.scaleX = 0.96f
        card.scaleY = 0.96f
        card.translationX =
            px(12).toFloat() * if (params.x > maxX / 2) 1 else -1
        card.animate().alpha(1f).scaleX(1f).scaleY(1f).translationX(0f).setDuration(240)
        screenOff = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent) = dismiss(app)
        }.also { app.registerReceiver(it, IntentFilter(Intent.ACTION_SCREEN_OFF)) }
        val seconds = config.optInt("seconds", 30).coerceIn(5, 30)
        handler.postDelayed({ dismiss(app, fade = true) }, seconds * 1000L)
        return true
    }

    fun dismiss(context: Context, fade: Boolean = false, tapped: Boolean = false) {
        val app = context.applicationContext
        handler.removeCallbacksAndMessages(null)
        screenOff?.let { app.unregisterReceiver(it) }
        screenOff = null
        silence()
        val view = window ?: return
        window = null
        val remove = { app.getSystemService(WindowManager::class.java).removeView(view) }
        if (fade) {
            leave(view.findViewById(R.id.popup_card), tapped, remove)
        } else {
            remove()
        }
    }

    /**
     * A tap presses the card in, then it rises and fades; on its own it only
     * fades. The card moves, inside the window's room for its shadow.
     */
    private fun leave(card: View, tapped: Boolean, remove: () -> Unit) {
        card.animate().cancel()
        if (!tapped) {
            card.animate().alpha(0f).scaleX(0.96f).scaleY(0.96f).setDuration(400)
                .withEndAction(remove)
            return
        }
        val rise = -8 * card.resources.displayMetrics.density
        card.animate().scaleX(0.93f).scaleY(0.93f).setDuration(90)
            .setInterpolator(DecelerateInterpolator())
            .withEndAction {
                card.animate().alpha(0f).scaleX(1.02f).scaleY(1.02f).translationY(rise)
                    .setInterpolator(DecelerateInterpolator()).setDuration(320)
                    .withEndAction(remove)
            }
    }

    /**
     * Says it on the notification volume, or the media one if [media]. Nothing
     * is said over music or a video. A [preview] is heard at [PREVIEW_VOLUME]
     * of that volume's top. [done] follows, however it ends.
     */
    private fun speak(
        context: Context,
        clip: Clip,
        media: Boolean,
        preview: Boolean,
        done: () -> Unit,
    ) {
        silence()
        val audio = context.getSystemService(AudioManager::class.java)
        if (audio.isMusicActive) return done()
        val next = MediaPlayer()
        player = next
        onSilent = done
        try {
            next.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(
                        if (media) AudioAttributes.USAGE_MEDIA
                        else AudioAttributes.USAGE_NOTIFICATION,
                    )
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            // The phone may be locked and going back to sleep.
            next.setWakeMode(context, PowerManager.PARTIAL_WAKE_LOCK)
            if (clip.path != null) {
                next.setDataSource(clip.path)
            } else {
                next.setDataSource(Recordings.open(context, clip.sealed!!) ?: return silence())
            }
            next.setOnCompletionListener { silence() }
            next.prepare()
            if (preview) {
                val stream =
                    if (media) AudioManager.STREAM_MUSIC else AudioManager.STREAM_NOTIFICATION
                restoreVolume = audio.setShare(stream, PREVIEW_VOLUME)
            }
            next.start()
        } catch (_: Exception) {
            // A file that was removed or cannot be played.
            silence()
        }
    }

    private fun silence() {
        player?.release()
        player = null
        restoreVolume?.invoke()
        restoreVolume = null
        onSilent?.also { onSilent = null }?.invoke()
    }

    private fun font(context: Context): Typeface = try {
        // The app's own interface font, from the Flutter assets.
        Typeface.createFromAsset(
            context.assets,
            "flutter_assets/assets/fonts/IBMPlexSansArabic-Medium.ttf",
        )
    } catch (_: RuntimeException) {
        Typeface.DEFAULT
    }
}
