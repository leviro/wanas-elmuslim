package com.wanas.wanasmuslim

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import com.wanas.wanasmuslim.adhan.Recordings
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/** The voices of the guided dhikr session: the phone's Arabic one, or the reciter. */
class Speaker(context: Context) : TextToSpeech.OnInitListener {
    private val app = context.applicationContext
    private var reciting: MediaPlayer? = null
    private var ready: Boolean? = null
    private val waiting = mutableListOf<MethodChannel.Result>()
    private val engine = TextToSpeech(context.applicationContext, this)

    override fun onInit(status: Int) {
        val found = status == TextToSpeech.SUCCESS &&
            engine.setLanguage(Locale("ar")) >= TextToSpeech.LANG_AVAILABLE
        ready = found
        waiting.forEach { it.success(found) }
        waiting.clear()
    }

    /** Answers once the engine has started. */
    fun voice(result: MethodChannel.Result) {
        val known = ready
        if (known == null) waiting.add(result) else result.success(known)
    }

    /** The Arabic voices installed, best first; asked after [voice]. */
    fun voices(): List<Map<String, Any>> {
        if (ready != true) return emptyList()
        return engine.voices.orEmpty()
            .filter {
                it.locale.language == "ar" &&
                    TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features
            }
            .sortedWith(compareByDescending<Voice> { it.quality }.thenBy { it.name })
            .map { mapOf("name" to it.name, "online" to it.isNetworkConnectionRequired) }
    }

    fun speak(text: String, voice: String?, rate: Float) {
        if (ready != true) return
        val chosen = engine.voices?.firstOrNull { it.name == voice }
        if (chosen != null) engine.voice = chosen else engine.language = Locale("ar")
        engine.setSpeechRate(rate)
        engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "dhikr")
    }

    /** Seconds the reciter takes for each of the first [count] popup phrases. */
    fun recorded(count: Int): Map<Int, Double> = buildMap {
        for (index in 0 until count) {
            val player = load(index) ?: continue
            put(index, player.duration / 1000.0)
            player.release()
        }
    }

    /** The reciter saying popup phrase [index], on the media volume. */
    fun recite(index: Int) {
        stop()
        reciting = load(index)?.apply { start() }
    }

    private fun load(index: Int): MediaPlayer? {
        val recording = Recordings.open(app, Recordings.phrase(index)) ?: return null
        val player = MediaPlayer()
        return try {
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            player.setDataSource(recording)
            player.prepare()
            player
        } catch (_: Exception) {
            player.release()
            null
        }
    }

    fun stop() {
        if (ready == true) engine.stop()
        reciting?.release()
        reciting = null
    }

    fun shutdown() = engine.shutdown()
}
