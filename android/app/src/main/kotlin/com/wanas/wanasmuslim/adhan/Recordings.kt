package com.wanas.wanasmuslim.adhan

import android.content.Context
import android.media.MediaDataSource
import com.wanas.wanasmuslim.BuildConfig
import java.io.IOException
import javax.crypto.Cipher
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * The adhan in the voice of the reciter. It may only be played inside the app,
 * so it ships encrypted (tools/audio/seal.py) and is kept out of the
 * repository; a build may not have it.
 */
object Recordings {
    const val ADHAN = "adhan"
    const val FAJR = "adhan_fajr"

    private fun path(name: String) = "sealed/$name.bin"

    private fun has(context: Context, name: String): Boolean = try {
        context.assets.open(path(name)).close()
        true
    } catch (_: IOException) {
        false
    }

    fun present(context: Context): Boolean =
        BuildConfig.AUDIO_KEY.length == 64 && has(context, ADHAN) && has(context, FAJR)

    /** [name] in memory only; the plain sound is never written to disk. */
    fun open(context: Context, name: String): MediaDataSource? {
        if (!present(context)) return null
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
