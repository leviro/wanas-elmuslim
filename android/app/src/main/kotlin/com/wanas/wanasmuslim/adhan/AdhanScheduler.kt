package com.wanas.wanasmuslim.adhan

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.wanas.wanasmuslim.Links
import org.json.JSONArray

/**
 * Keeps the coming prayer alerts and sets one alarm for the next of them. When
 * it fires, the receiver plays it and asks for the one after.
 */
object AdhanScheduler {
    const val FIRE = "com.wanas.wanasmuslim.ADHAN"
    const val EXTRA_ITEM = "item"
    private const val PREFS = "wanas_adhan"
    private const val ITEMS = "items"
    private const val LAST = "last"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun replace(context: Context, items: List<AdhanItem>) {
        val json = JSONArray()
        items.sortedBy { it.at }.forEach { json.put(it.toJson()) }
        prefs(context).edit().putString(ITEMS, json.toString()).apply()
        setNext(context)
    }

    private fun items(context: Context): List<AdhanItem> {
        val json = JSONArray(prefs(context).getString(ITEMS, "[]"))
        return (0 until json.length()).map { AdhanItem.parse(json.getString(it)) }
    }

    /** Everything due at [at]: one alarm stands for all of them. */
    fun at(context: Context, at: Long): List<AdhanItem> = items(context).filter { it.at == at }

    /** Marks everything up to [at] as played, so it is not set again. */
    fun played(context: Context, at: Long) {
        prefs(context).edit().putLong(LAST, at).apply()
    }

    fun setNext(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val last = prefs(context).getLong(LAST, 0)
        // A minute of grace: an alarm due just now still fires.
        val from = maxOf(last + 1, System.currentTimeMillis() - 60_000)
        val next = items(context).firstOrNull { it.at >= from }
        val pending = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, AdhanReceiver::class.java)
                .setAction(FIRE)
                .putExtra(EXTRA_ITEM, next?.toJson()),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (next == null) {
            alarms.cancel(pending)
            return
        }
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        when {
            exact && next.alarmClock -> alarms.setAlarmClock(
                AlarmManager.AlarmClockInfo(next.at, Links.pending(context, "prayer")),
                pending,
            )
            exact -> alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.at, pending)
            else -> alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.at, pending)
        }
    }
}
