package com.wanas.wanasmuslim

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import java.security.MessageDigest

/** What a Google Places request needs to show it comes from this app, so the
 * key can be restricted to it. */
object Places {
    fun access(context: Context): Map<String, String>? {
        val manager = context.packageManager
        val key = manager
            .getApplicationInfo(context.packageName, PackageManager.GET_META_DATA)
            .metaData?.getString("com.wanas.MAPS_KEY").orEmpty()
        val signer = signer(context)
        if (key.isEmpty() || signer == null) return null
        val cert = MessageDigest.getInstance("SHA-1").digest(signer)
            .joinToString("") { "%02X".format(it) }
        return mapOf("key" to key, "package" to context.packageName, "cert" to cert)
    }

    @Suppress("DEPRECATION")
    private fun signer(context: Context): ByteArray? {
        val manager = context.packageManager
        val name = context.packageName
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            manager.getPackageInfo(name, PackageManager.GET_SIGNING_CERTIFICATES)
                .signingInfo?.apkContentsSigners
        } else {
            manager.getPackageInfo(name, PackageManager.GET_SIGNATURES).signatures
        }
        return signatures?.firstOrNull()?.toByteArray()
    }
}
