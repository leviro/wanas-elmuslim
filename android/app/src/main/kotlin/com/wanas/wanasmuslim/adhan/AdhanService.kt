package com.wanas.wanasmuslim.adhan

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import com.wanas.wanasmuslim.Links
import com.wanas.wanasmuslim.PREVIEW_VOLUME
import com.wanas.wanasmuslim.R
import com.wanas.wanasmuslim.setShare
import java.io.File

/**
 * Plays one prayer alert in the foreground, so it is heard in full with the app
 * closed. The notification (and the window) can stop it.
 */
class AdhanService : Service() {
    private var player: MediaPlayer? = null
    private var item: AdhanItem? = null
    private var restoreVolume: (() -> Unit)? = null
    private var focus: AudioFocusRequest? = null
    private var keys: MediaSession? = null
    private var modeWatch: AudioManager.OnModeChangedListener? = null
    private val handler = Handler(Looper.getMainLooper())
    private val giveUp = Runnable { finish() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val next = intent?.getStringExtra(AdhanScheduler.EXTRA_ITEM)?.let(AdhanItem::parse)
        if (intent?.action == STOP || next == null) {
            finish()
            return START_NOT_STICKY
        }
        // An alert without questions, such as the iqama, must not end an
        // unanswered challenge: it rings again later.
        if (next.questions == 0) {
            item?.takeIf { it.questions > 0 && !solved }?.let { AdhanScheduler.retry(this, it) }
        } else if (next.attempt == 0) {
            AdhanScheduler.cancelRetry(this)
        }
        solved = false
        // A newer alert takes over from the one still playing.
        release()
        item = next
        current = next
        // On a call the alert is a notification only: no window over the call
        // screen, no sound.
        val call = getSystemService(AudioManager::class.java).mode != AudioManager.MODE_NORMAL
        val notification = ongoing(next, call)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(PLAYING_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(PLAYING_ID, notification)
        }
        // Over other apps this needs the user's permission; without it the
        // full screen intent covers the lock screen and the rest is a banner.
        if (!call && (next.popup || next.questions > 0) && Settings.canDrawOverlays(this)) {
            startActivity(AdhanActivity.intent(this, next))
        }
        start(next)
        handler.removeCallbacks(giveUp)
        handler.postDelayed(giveUp, if (player == null) 60_000 else 8 * 60_000L)
        return START_NOT_STICKY
    }

    private fun start(next: AdhanItem) {
        val audio = getSystemService(AudioManager::class.java)
        if (!audible(audio, next)) return
        // The alarm stream sounds on a silent phone and under Do Not Disturb;
        // the notification stream follows the phone.
        val usage = if (next.loud) {
            AudioAttributes.USAGE_ALARM
        } else {
            AudioAttributes.USAGE_NOTIFICATION
        }
        val attributes = AudioAttributes.Builder()
            .setUsage(usage)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
        // A try is heard at one level whatever is set. The notification stream
        // keeps the phone's own volume.
        val stream =
            if (next.loud) AudioManager.STREAM_ALARM else AudioManager.STREAM_NOTIFICATION
        val percent =
            if (next.preview) PREVIEW_VOLUME else next.volume?.takeIf { next.loud }
        if (percent != null) restoreVolume = audio.setShare(stream, percent)
        focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(attributes)
            // A call that starts while it sounds takes the focus: stop for it.
            .setOnAudioFocusChangeListener({ if (inCall(audio)) finish() }, handler)
            .build()
            .also { audio.requestAudioFocus(it) }
        // Where the sound starts, and how long it takes to reach all of it.
        var climb: Pair<Float, Long>? = null
        player = try {
            MediaPlayer().apply {
                setAudioAttributes(attributes)
                setWakeMode(this@AdhanService, PowerManager.PARTIAL_WAKE_LOCK)
                load(this, next)
                setOnCompletionListener { finish() }
                setOnErrorListener { _, _, _ -> finish(); true }
                prepare()
                climb = when {
                    // Half a minute, gentler to wake to.
                    next.questions > 0 -> 0.3f to 30_000L
                    // A short tone, as a build without the recording has, is
                    // left as it is.
                    (next.event == "adhan" || next.event == "iqama") && duration > FADE_MS ->
                        0.1f to FADE_MS
                    else -> null
                }
                climb?.let { setVolume(it.first, it.first) }
                start()
            }
        } catch (_: Exception) {
            null
        }
        if (next.stopOnVolume && next.questions == 0 && player != null) listenForVolumeKeys()
        if (player != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            modeWatch = AudioManager.OnModeChangedListener { if (it != AudioManager.MODE_NORMAL) finish() }
                .also { audio.addOnModeChangedListener(mainExecutor, it) }
        }
        climb?.let { (from, over) -> player?.let { rise(it, from, over) } }
    }

    private fun inCall(audio: AudioManager) = audio.mode != AudioManager.MODE_NORMAL

    /**
     * Whether the sound may play: never on a call, and on a silent phone or
     * under Do Not Disturb only where the user allowed it for this alert.
     */
    private fun audible(audio: AudioManager, next: AdhanItem): Boolean = when {
        inCall(audio) -> false
        !next.ringInSilent && audio.ringerMode != AudioManager.RINGER_MODE_NORMAL -> false
        !next.ringInDnd && getSystemService(NotificationManager::class.java)
            .currentInterruptionFilter > NotificationManager.INTERRUPTION_FILTER_ALL -> false
        else -> true
    }

    /** Grows evenly from [from] of the sound to all of it over [over] ms. */
    private fun rise(playing: MediaPlayer, from: Float, over: Long, at: Long = 0) {
        if (player !== playing) return
        val level = from + (1 - from) * minOf(1f, at.toFloat() / over)
        playing.setVolume(level, level)
        if (at < over) handler.postDelayed({ rise(playing, from, over, at + over / 30) }, over / 30)
    }

    /**
     * A session that claims the volume keys while the alert sounds, so a press
     * reaches the app even with the screen off.
     */
    private fun listenForVolumeKeys() {
        keys = MediaSession(this, "adhan").apply {
            setPlaybackState(
                PlaybackState.Builder()
                    .setState(PlaybackState.STATE_PLAYING, 0, 1f)
                    .build(),
            )
            setPlaybackToRemote(
                object : VolumeProvider(VOLUME_CONTROL_RELATIVE, 1, 0) {
                    override fun onAdjustVolume(direction: Int) {
                        if (direction != 0) finish()
                    }
                },
            )
            isActive = true
        }
    }

    /** The sound the user picked, else the app's sound for this moment. */
    private fun load(player: MediaPlayer, next: AdhanItem) {
        picked(next.sound)?.let {
            player.setDataSource(this, it)
            return
        }
        if (next.event == "adhan" || next.event == "iqama") {
            // The reciter's, in builds that carry it.
            val name = when {
                next.event == "iqama" -> Recordings.IQAMA
                next.prayer == "fajr" -> Recordings.FAJR
                else -> Recordings.ADHAN
            }
            Recordings.open(this, name)?.let {
                player.setDataSource(it)
                return
            }
        }
        val bundled = when (next.event) {
            "adhan" -> R.raw.adhan
            "iqama" -> resources.getIdentifier("iqama", "raw", packageName)
            else -> 0
        }
        val sound = if (bundled != 0) {
            own(bundled)
        } else {
            RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_NOTIFICATION)
        }
        player.setDataSource(this, sound!!)
    }

    private fun own(id: Int) = Uri.parse("android.resource://$packageName/$id")

    /** "raw:<name>" is a sound the app carries, anything else a file. */
    private fun picked(path: String?): Uri? {
        if (path == null) return null
        if (path.startsWith("raw:")) {
            val id = resources.getIdentifier(path.removePrefix("raw:"), "raw", packageName)
            return if (id != 0) own(id) else null
        }
        val file = File(path)
        return if (file.exists()) Uri.fromFile(file) else null
    }

    private fun channel(): NotificationManager {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL, getString(R.string.adhan_channel), NotificationManager.IMPORTANCE_HIGH)
                .apply {
                    description = getString(R.string.adhan_channel_about)
                    // The service plays the sound, on the right stream.
                    setSound(null, null)
                    enableVibration(false)
                },
        )
        return manager
    }

    private fun builder(next: AdhanItem): Notification.Builder {
        channel()
        return Notification.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_wanas)
            .setContentTitle(next.title)
            .setContentText(next.body)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
    }

    private fun ongoing(next: AdhanItem, call: Boolean): Notification {
        val stop = PendingIntent.getService(
            this,
            1,
            Intent(this, AdhanService::class.java).setAction(STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val window = PendingIntent.getActivity(
            this,
            2,
            AdhanActivity.intent(this, next),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = builder(next)
            .setOngoing(true)
            .setContentIntent(window)
        if (next.questions == 0) {
            builder.setDeleteIntent(stop)
                .addAction(Notification.Action.Builder(null, getString(R.string.adhan_stop), stop).build())
        }
        if (!call && (next.popup || next.questions > 0)) builder.setFullScreenIntent(window, true)
        return builder.build()
    }

    private fun release() {
        keys?.release()
        keys = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            modeWatch?.let { getSystemService(AudioManager::class.java).removeOnModeChangedListener(it) }
        }
        modeWatch = null
        player?.release()
        player = null
        val audio = getSystemService(AudioManager::class.java)
        focus?.let { audio.abandonAudioFocusRequest(it) }
        focus = null
        restoreVolume?.invoke()
        restoreVolume = null
    }

    private fun finish() {
        handler.removeCallbacks(giveUp)
        // Nobody answered: ring again later, further apart each time.
        item?.takeIf { it.questions > 0 && !solved }?.let { AdhanScheduler.retry(this, it) }
        release()
        stopForeground(STOP_FOREGROUND_REMOVE)
        // A quiet trace stays, so a missed prayer is seen.
        item?.let {
            channel().notify(
                PASSED_ID,
                builder(it).setAutoCancel(true)
                    .setContentIntent(Links.pending(this, "prayer"))
                    .build(),
            )
        }
        item = null
        current = null
        sendBroadcast(Intent(FINISHED).setPackage(packageName))
        stopSelf()
    }

    override fun onDestroy() {
        release()
        current = null
        super.onDestroy()
    }

    companion object {
        const val STOP = "com.wanas.wanasmuslim.ADHAN_STOP"
        const val FINISHED = "com.wanas.wanasmuslim.ADHAN_FINISHED"
        private const val CHANNEL = "wanas_adhan_player"
        private const val PLAYING_ID = 7001
        private const val PASSED_ID = 7002
        private const val FADE_MS = 3_000L

        /** Whether the questions of the alert now playing were answered. */
        private var solved = false

        /** Stops an alert whose questions were answered, and its retries. */
        fun solved(context: Context) {
            solved = true
            AdhanScheduler.cancelRetry(context)
            stop(context)
        }

        /** What is playing now; the window closes itself when it is nothing. */
        var current: AdhanItem? = null
            private set

        fun play(context: Context, item: AdhanItem) {
            context.startForegroundService(
                Intent(context, AdhanService::class.java)
                    .putExtra(AdhanScheduler.EXTRA_ITEM, item.toJson()),
            )
        }

        fun stop(context: Context) {
            if (current != null) {
                context.startService(Intent(context, AdhanService::class.java).setAction(STOP))
            }
        }
    }
}
