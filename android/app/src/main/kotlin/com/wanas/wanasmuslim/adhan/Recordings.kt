package com.wanas.wanasmuslim.adhan

import android.content.Context
import android.media.MediaDataSource
import com.wanas.wanasmuslim.BuildConfig
import java.io.IOException
import javax.crypto.Cipher
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * The reciter's voice: the adhan, the iqama, and the phrases of the floating reminder. It
 * may only be played inside the app, so it ships encrypted (tools/audio/seal.py) and is kept out of the
 * repository; a build may not have it.
 */
object Recordings {
    const val ADHAN = "adhan"
    const val FAJR = "adhan_fajr"
    const val IQAMA = "iqama"

    /** The reciter saying the built-in reminder phrase at [index]. */
    fun phrase(index: Int) = "tasbih_${index + 1}"

    private fun path(name: String) = "sealed/$name.bin"

    private fun keyed() = BuildConfig.AUDIO_KEY.length == 64

    /** One of the dhikr recordings whose phrase is not set, at random. */
    fun anyPhrase(context: Context): String? =
        context.assets.list("sealed").orEmpty()
            .filter { it.startsWith("tasbih_any_") }
            .randomOrNull()
            ?.removeSuffix(".bin")

    fun has(context: Context, name: String): Boolean = try {
        context.assets.open(path(name)).close()
        true
    } catch (_: IOException) {
        false
    }

    fun present(context: Context): Boolean =
        keyed() && has(context, ADHAN) && has(context, FAJR)

    /** Whether this build can say at least one reminder phrase. */
    fun hasPhrases(context: Context): Boolean =
        keyed() && context.assets.list("sealed").orEmpty().any { it.startsWith("tasbih_") }

    /** [name] in memory only; the plain sound is never written to disk. */
    fun open(context: Context, name: String): MediaDataSource? {
        if (!keyed() || !has(context, name)) return null
        val sealed = context.assets.open(path(name)).use { it.readBytes() }
        val key = BuildConfig.AUDIO_KEY.chunked(2).map { it.toInt(16).toByte() }.toByteArray()
        val cipher = Cipher.getInstance("AES/CTR/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, SecretKeySpec(key, "AES"), IvParameterSpec(sealed, 0, 16))
        val sound = cipher.doFinal(sealed, 16, sealed.size - 16)
        return object : MediaDataSource() {
            override fun getSize(): Long = sound.size.toLong()

            override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
                if (position >= sound.size) return -1
                val count = minOf(size, sound.size - position.toInt())
                sound.copyInto(buffer, offset, position.toInt(), position.toInt() + count)
                return count
            }

            override fun close() {}
        }
    }
}
