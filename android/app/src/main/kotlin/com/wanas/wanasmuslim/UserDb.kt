package com.wanas.wanasmuslim

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteException
import com.wanas.wanasmuslim.widgets.Schedule
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The app's own database (lib/data/user_store.dart), for what Android does while
 * the app is closed. A tick is one row of `checks(day, item)` there.
 */
object UserDb {
    fun day(at: Long = System.currentTimeMillis()): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(at))

    /** The user's logical day at [at] (starting at Fajr), falling back to the
     *  calendar date when no saved schedule covers [at]. */
    fun day(context: Context, at: Long = System.currentTimeMillis()): String =
        Schedule.load(context)?.logicalDay(at) ?: day(at)

    fun <T> use(context: Context, block: (SQLiteDatabase) -> T): T? {
        val file = context.getDatabasePath("user.db")
        if (!file.exists()) return null
        return try {
            SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use(block)
        } catch (_: SQLiteException) {
            null
        }
    }

    fun ticked(context: Context, day: String): Set<String> =
        use(context) { db ->
            db.rawQuery("SELECT item FROM checks WHERE day = ?", arrayOf(day)).use { rows ->
                buildSet { while (rows.moveToNext()) add(rows.getString(0)) }
            }
        } ?: emptySet()
}
