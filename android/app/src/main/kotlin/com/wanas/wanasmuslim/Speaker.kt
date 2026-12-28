package com.wanas.wanasmuslim

import android.content.Context
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/** The phone's own Arabic voice, for the guided dhikr session. */
class Speaker(context: Context) : TextToSpeech.OnInitListener {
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

    fun stop() {
        if (ready == true) engine.stop()
    }

    fun shutdown() = engine.shutdown()
}
