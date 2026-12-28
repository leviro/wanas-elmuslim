package com.wanas.wanasmuslim.adhan

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.wanas.wanasmuslim.Links
import org.json.JSONArray

/**
 * Keeps the coming prayer alerts and follow-ups, and sets one alarm for the
 * next of each. When it fires, the receiver plays it and asks for the one after.
 */
object AdhanScheduler {
    const val FIRE = "com.wanas.wanasmuslim.ADHAN"
    const val RETRY = "com.wanas.wanasmuslim.ADHAN_RETRY"

    /**
     * Minutes before an unanswered challenge rings again, growing each time.
     * After the last one it gives up, so it never becomes a nuisance.
     */
    private val RETRY_MINUTES = intArrayOf(5, 10, 15)
    const val EXTRA_ITEM = "item"
    private const val PREFS = "wanas_adhan"
    private const val ITEMS = "items"
    private const val LAST = "last"
    private const val LAST_NUDGE = "last_nudge"

    private val AdhanItem.isNudge: Boolean get() = event == "nudge"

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

    /** Everything of [item]'s kind due with it: one alarm stands for all of them. */
    fun dueWith(context: Context, item: AdhanItem): List<AdhanItem> =
        items(context).filter { it.at == item.at && it.isNudge == item.isNudge }

    /** Marks its kind as played up to [item], so it is not set again. */
    fun played(context: Context, item: AdhanItem) {
        val key = if (item.isNudge) LAST_NUDGE else LAST
        prefs(context).edit().putLong(key, item.at).apply()
    }

    /** Rings [item] again later, unless it has rung enough. */
    fun retry(context: Context, item: AdhanItem) {
        val minutes = RETRY_MINUTES.getOrNull(item.attempt) ?: return
        val at = System.currentTimeMillis() + minutes * 60_000L
        val pending = retryIntent(context, item.copy(at = at, attempt = item.attempt + 1))
        val alarms = context.getSystemService(AlarmManager::class.java)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            alarms.setAlarmClock(AlarmManager.AlarmClockInfo(at, Links.pending(context, "prayer")), pending)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
        }
    }

    fun cancelRetry(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(retryIntent(context, null))
    }

    private fun retryIntent(context: Context, item: AdhanItem?): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            3,
            Intent(context, AdhanReceiver::class.java)
                .setAction(RETRY)
                .putExtra(EXTRA_ITEM, item?.toJson()),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    /**
     * Prayer alerts and follow-ups have an alarm each: some phones hold a
     * follow-up back past the next adhan, which must not wait for it.
     */
    fun setNext(context: Context) {
        setNext(context, nudge = false)
        setNext(context, nudge = true)
    }

    private fun setNext(context: Context, nudge: Boolean) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val last = prefs(context).getLong(if (nudge) LAST_NUDGE else LAST, 0)
        // A minute of grace: an alarm due just now still fires.
        val from = maxOf(last + 1, System.currentTimeMillis() - 60_000)
        val next = items(context).firstOrNull { it.isNudge == nudge && it.at >= from }
        val pending = PendingIntent.getBroadcast(
            context,
            if (nudge) 1 else 0,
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
