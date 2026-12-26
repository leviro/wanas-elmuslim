package com.wanas.wanasmuslim

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build

/**
 * Ways into one screen from outside the app: widgets and the icon's long-press
 * menu. The link strings are read by lib/app/notification_router.dart.
 */
object Links {
    private const val EXTRA = "route"

    // The activity is exported, so whatever arrives here is from a stranger.
    private const val MAX_ROUTE = 64
    private const val MAX_URL = 512
    private const val OPEN = "com.wanas.wanasmuslim.OPEN"

    private fun intent(context: Context, link: String) =
        Intent(context, MainActivity::class.java)
            .setAction(OPEN)
            .putExtra(EXTRA, link)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )

    fun pending(context: Context, link: String): PendingIntent =
        PendingIntent.getActivity(
            context,
            link.hashCode(),
            intent(context, link),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    /**
     * The link [intent] carries, once: one of our own, or the address of a web
     * page that opened the app. A relaunch from recents carries none.
     */
    fun take(intent: Intent?): String? {
        if (intent == null || intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) {
            return null
        }
        return try {
            val route = intent.getStringExtra(EXTRA)
            intent.removeExtra(EXTRA)
            if (route != null) {
                // Ours are short and are never addresses.
                route.takeIf { it.length <= MAX_ROUTE && "://" !in it }
            } else if (intent.action == Intent.ACTION_VIEW) {
                val url = intent.dataString
                intent.data = null
                url?.takeIf { it.length <= MAX_URL && it.startsWith("https://") }
            } else {
                null
            }
        } catch (_: RuntimeException) {
            // Extras that cannot be unpacked would otherwise crash the app.
            null
        }
    }

    fun publishShortcuts(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        val shortcuts = listOf(
            Triple("quran:resume", R.string.shortcut_quran, R.drawable.shortcut_quran),
            Triple("adhkar", R.string.shortcut_adhkar, R.drawable.shortcut_adhkar),
            Triple("tasbih", R.string.shortcut_tasbih, R.drawable.shortcut_tasbih),
            Triple("prayer", R.string.shortcut_prayer, R.drawable.shortcut_prayer),
        ).map { (link, label, icon) ->
            ShortcutInfo.Builder(context, link)
                .setShortLabel(context.getString(label))
                .setIcon(Icon.createWithResource(context, icon))
                .setIntent(intent(context, link))
                .build()
        }
        context.getSystemService(ShortcutManager::class.java).dynamicShortcuts = shortcuts
    }
}
