package com.wanas.wanasmuslim

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.view.KeyEvent
import android.view.WindowManager
import com.wanas.wanasmuslim.adhan.AdhanChannel
import com.wanas.wanasmuslim.popup.DhikrPopup
import com.wanas.wanasmuslim.widgets.Schedule
import com.wanas.wanasmuslim.widgets.Widgets
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pool: SoundPool? = null
    private var tick = 0
    private var links: MethodChannel? = null
    private var volumeKeys: MethodChannel? = null
    private var interceptVolumeKeys = false
    private var openedWith: String? = null
    private var adhan: AdhanChannel? = null
    private var compass: Compass? = null
    private var speaker: Speaker? = null

    private fun speaker() = speaker ?: Speaker(this).also { speaker = it }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        openedWith = Links.take(intent)
        links = MethodChannel(messenger, "wanas/link").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "initial") {
                    result.success(openedWith)
                    openedWith = null
                } else {
                    result.notImplemented()
                }
            }
        }
        volumeKeys = MethodChannel(messenger, "wanas/volume_keys").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "setIntercept") {
                    interceptVolumeKeys = call.arguments == true
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        }
        MethodChannel(messenger, "wanas/widgets").setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    Schedule.save(this, call.arguments as String)
                    Widgets.updateAll(this)
                    result.success(null)
                }
                "canPin" -> result.success(Widgets.canPin(this))
                "pin" -> result.success(Widgets.pin(this, call.arguments as String))
                else -> result.notImplemented()
            }
        }
        Links.publishShortcuts(this)
        adhan = AdhanChannel(this, messenger)
        compass = Compass(this).also {
            EventChannel(messenger, "wanas/compass").setStreamHandler(it)
        }
        MethodChannel(messenger, "wanas/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "keepScreenOn" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                "popup" -> {
                    DhikrPopup.configure(this, call.arguments as String)
                    result.success(null)
                }
                "popupTest" -> {
                    DhikrPopup.fire(this, test = true)
                    result.success(null)
                }
                "placesAccess" -> result.success(Places.access(this))
                "appVersion" -> result.success(
                    packageManager.getPackageInfo(packageName, 0).versionName,
                )
                "voice" -> speaker().voice(result)
                "voices" -> result.success(speaker().voices())
                "speak" -> {
                    speaker().speak(
                        call.argument<String>("text")!!,
                        call.argument<String>("voice"),
                        call.argument<Double>("rate")!!.toFloat(),
                    )
                    result.success(null)
                }
                "recorded" -> result.success(speaker().recorded(call.arguments as Int))
                "recite" -> {
                    speaker().recite(call.arguments as Int)
                    result.success(null)
                }
                "stopSpeaking" -> {
                    speaker?.stop()
                    result.success(null)
                }
                "share" -> {
                    val send = Intent(Intent.ACTION_SEND)
                        .setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                    startActivity(Intent.createChooser(send, null))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        pool = SoundPool.Builder()
            .setMaxStreams(2)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .build()
            .also { tick = it.load(this, R.raw.tick, 1) }
        MethodChannel(messenger, "wanas/tick")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    if (audio.ringerMode == AudioManager.RINGER_MODE_NORMAL) {
                        pool?.play(tick, 0.7f, 0.7f, 1, 0, 1f)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    @Deprecated("FlutterActivity has no result registry to use instead.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (adhan?.onActivityResult(requestCode, resultCode, data) != true) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        Links.take(intent)?.let { links?.invokeMethod("open", it) }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (interceptVolumeKeys) {
            val direction = when (event.keyCode) {
                KeyEvent.KEYCODE_VOLUME_DOWN -> "down"
                KeyEvent.KEYCODE_VOLUME_UP -> "up"
                else -> null
            }
            if (direction != null) {
                if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                    volumeKeys?.invokeMethod("key", direction)
                }
                return true
            }
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onStop() {
        // Nothing is read aloud once the app is out of sight.
        speaker?.stop()
        super.onStop()
    }

    override fun onDestroy() {
        interceptVolumeKeys = false
        volumeKeys = null
        compass?.stop()
        speaker?.shutdown()
        pool?.release()
        pool = null
        super.onDestroy()
    }
}
