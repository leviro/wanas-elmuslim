package com.wanas.wanasmuslim

import android.media.AudioManager
import kotlin.math.roundToInt

/** A try from the settings is heard at this share of its stream's top. */
const val PREVIEW_VOLUME = 60

/** Sets [stream] to [percent] of its top; what it returns puts the level back. */
fun AudioManager.setShare(stream: Int, percent: Int): () -> Unit {
    val before = getStreamVolume(stream)
    val level = (getStreamMaxVolume(stream) * percent / 100f).roundToInt()
    // Do Not Disturb can refuse a change.
    runCatching { setStreamVolume(stream, level, 0) }
    return { runCatching { setStreamVolume(stream, before, 0) } }
}
