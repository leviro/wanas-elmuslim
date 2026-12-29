package com.wanas.wanasmuslim.adhan

import android.app.Activity
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.OpenableColumns
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/** The Flutter side of the prayer alerts: schedule, test, sounds, permissions. */
class AdhanChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private var picking: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, "wanas/adhan").setMethodCallHandler { call, result ->
            when (call.method) {
                "schedule" -> {
                    val items = (call.arguments as List<*>).map { AdhanItem.from(it as Map<*, *>) }
                    AdhanScheduler.replace(activity, items)
                    result.success(null)
                }
                "test" -> {
                    val item = AdhanItem.from(call.arguments as Map<*, *>)
                    AdhanService.play(activity, item.copy(preview = true))
                    result.success(null)
                }
                "stop" -> {
                    AdhanService.stop(activity)
                    result.success(null)
                }
                "pickSound" -> pick(result)
                "hasReciter" -> result.success(Recordings.present(activity))
                // Under Do Not Disturb its own switch decides, so no silent warning.
                "phoneSilent" -> result.success(
                    activity.getSystemService(AudioManager::class.java).ringerMode !=
                        AudioManager.RINGER_MODE_NORMAL &&
                        activity.getSystemService(NotificationManager::class.java)
                            .currentInterruptionFilter <=
                        NotificationManager.INTERRUPTION_FILTER_ALL,
                )
                "hasDhikrVoice" -> result.success(Recordings.hasPhrases(activity))
                "missing" -> result.success(missing())
                "request" -> {
                    request(call.arguments as String)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun missing(): List<String> = buildList {
        if (!Settings.canDrawOverlays(activity)) add("overlay")
        if (Build.VERSION.SDK_INT >= 34 &&
            !activity.getSystemService(NotificationManager::class.java).canUseFullScreenIntent()
        ) {
            add("fullScreen")
        }
        if (!activity.getSystemService(PowerManager::class.java)
                .isIgnoringBatteryOptimizations(activity.packageName)
        ) {
            add("battery")
        }
    }

    private fun request(permission: String) {
        val action = when (permission) {
            "overlay" -> Settings.ACTION_MANAGE_OVERLAY_PERMISSION
            "fullScreen" -> Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT
            "battery" -> Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
            else -> return
        }
        val own = Uri.fromParts("package", activity.packageName, null)
        try {
            activity.startActivity(Intent(action, own))
        } catch (_: ActivityNotFoundException) {
            activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, own))
        }
    }

    private fun pick(result: MethodChannel.Result) {
        picking?.success(null)
        picking = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("audio/*")
        try {
            activity.startActivityForResult(intent, PICK)
        } catch (_: ActivityNotFoundException) {
            picking = null
            result.success(null)
        }
    }

    /** Copies the chosen file into the app, so it outlives the original. */
    fun onActivityResult(request: Int, code: Int, data: Intent?): Boolean {
        if (request != PICK) return false
        val result = picking ?: return true
        picking = null
        val uri = data?.data
        if (code != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return true
        }
        thread {
            val copied = runCatching { copy(uri) }.getOrNull()
            activity.runOnUiThread { result.success(copied) }
        }
        return true
    }

    private fun copy(uri: Uri): Map<String, String>? {
        val name = activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }
            ?: "sound"
        val folder = File(activity.filesDir, "sounds").apply { mkdirs() }
        val target = File(folder, "${System.currentTimeMillis()}-${name.takeLast(60).replace('/', '_')}")
        var size = 0L
        activity.contentResolver.openInputStream(uri)?.use { input ->
            target.outputStream().use { output ->
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val read = input.read(buffer)
                    if (read < 0) break
                    size += read
                    if (size > MAX_BYTES) break
                    output.write(buffer, 0, read)
                }
            }
        } ?: return null
        if (size > MAX_BYTES) {
            target.delete()
            return null
        }
        return mapOf("uri" to target.path, "name" to name)
    }

    private companion object {
        const val PICK = 4101
        const val MAX_BYTES = 20L * 1024 * 1024
    }
}
