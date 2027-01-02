package com.wanas.wanasmuslim.widgets

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.view.View
import android.widget.RemoteViews
import com.wanas.wanasmuslim.Links
import com.wanas.wanasmuslim.R
import com.wanas.wanasmuslim.UserDb
import java.util.Calendar
import org.json.JSONException
import org.json.JSONObject

/** Today's tasks, each ticked from the home screen. */
class TasksWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        Tasks.update(context)

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Tasks.TOGGLE -> {
                intent.getStringExtra(Tasks.EXTRA_ID)?.let { Tasks.toggle(context, it) }
                Tasks.update(context)
            }
            Tasks.REFRESH -> Tasks.update(context)
            else -> super.onReceive(context, intent)
        }
    }
}

object Tasks {
    const val TOGGLE = "com.wanas.wanasmuslim.TASK_TOGGLE"
    const val REFRESH = "com.wanas.wanasmuslim.TASKS_REFRESH"
    const val EXTRA_ID = "task"
    private const val SHOWN = 6

    private data class Task(
        val id: String,
        val title: String,
        val done: Boolean,
        val availableAt: Long? = null,
        val availableTime: String? = null,
    ) {
        fun isAvailable(now: Long): Boolean = availableAt == null || now >= availableAt
    }

    fun toggle(context: Context, id: String) {
        val now = System.currentTimeMillis()
        val task = tasks(context, now)?.firstOrNull { it.id == id }
        if (task != null && !task.isAvailable(now)) return
        val day = UserDb.day(context, now)
        UserDb.use(context) { db ->
            val removed = db.delete("checks", "day = ? AND item = ?", arrayOf(day, id))
            if (removed == 0) {
                db.insertWithOnConflict(
                    "checks",
                    null,
                    ContentValues().apply {
                        put("day", day)
                        put("item", id)
                    },
                    SQLiteDatabase.CONFLICT_IGNORE,
                )
            }
        }
    }

    /** Today's list as the app sent it, marked with what has been ticked since. */
    private fun tasks(context: Context, now: Long): List<Task>? {
        val json = Schedule.raw(context) ?: return null
        val day = UserDb.day(context, now)
        val list = try {
            JSONObject(json).optJSONObject("tasks")?.optJSONArray(day)
        } catch (_: JSONException) {
            null
        } ?: return null
        val done = UserDb.ticked(context, day)
        return (0 until list.length()).map {
            val task = list.getJSONObject(it)
            val id = task.getString("id")
            val availableAt =
                if (task.has("availableAt") && !task.isNull("availableAt")) {
                    task.optLong("availableAt")
                } else {
                    null
                }
            val availableTime = task.optString("availableTime").ifEmpty { null }
            Task(
                id = id,
                title = task.getString("title"),
                done = id in done || task.optBoolean("done"),
                availableAt = availableAt,
                availableTime = availableTime,
            )
        }
    }

    private fun arabic(value: Int): String =
        value.toString().map { if (it.isDigit()) '٠' + (it - '0') else it }.joinToString("")

    fun update(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, TasksWidget::class.java))
        if (ids.isEmpty()) return
        val now = System.currentTimeMillis()
        val list = tasks(context, now)
        manager.updateAppWidget(ids, render(context, list, now))
        scheduleRefresh(context, list, now)
    }

    private fun render(context: Context, tasks: List<Task>?, now: Long): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_tasks)
        views.setOnClickPendingIntent(R.id.header, Links.pending(context, "tasks"))
        views.removeAllViews(R.id.rows)
        val done = tasks?.count { it.done } ?: 0
        val total = tasks?.size ?: 0
        views.setTextViewText(R.id.count, if (total == 0) "" else "${arabic(done)} من ${arabic(total)}")
        views.setProgressBar(R.id.progress, maxOf(total, 1), done, false)
        val message = when {
            tasks == null -> R.string.widget_tasks_empty
            total > 0 && done == total -> R.string.widget_tasks_done
            else -> null
        }
        if (message != null) {
            views.setTextViewText(R.id.message, context.getString(message))
            views.setViewVisibility(R.id.message, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.message, View.GONE)
        }
        // What is left comes first; a ticked row stays when there is room.
        for (task in tasks.orEmpty().sortedBy { it.done }.take(SHOWN)) {
            val locked = !task.done && !task.isAvailable(now)
            val row = RemoteViews(context.packageName, R.layout.widget_task_row)
            row.setImageViewResource(
                R.id.check,
                when {
                    task.done -> R.drawable.ic_task_done
                    locked -> R.drawable.ic_task_locked
                    else -> R.drawable.ic_task_open
                },
            )
            val label = if (locked && task.availableTime != null) {
                "${task.title} · ${task.availableTime}"
            } else {
                task.title
            }
            row.setTextViewText(R.id.task, label)
            row.setTextColor(
                R.id.task,
                when {
                    task.done -> 0xFF9FB0C4
                    locked -> 0xFF6E7F94
                    else -> 0xFFF5F2EA
                }.toInt(),
            )
            row.setContentDescription(R.id.row, label)
            row.setOnClickPendingIntent(
                R.id.row,
                PendingIntent.getBroadcast(
                    context,
                    task.id.hashCode(),
                    Intent(context, TasksWidget::class.java)
                        .setAction(TOGGLE)
                        .putExtra(EXTRA_ID, task.id),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            views.addView(R.id.rows, row)
        }
        return views
    }

    private fun scheduleRefresh(context: Context, tasks: List<Task>?, now: Long) {
        val nextFajr = Schedule.load(context)?.nextFajr(now)
        val nextUnlock = tasks.orEmpty()
            .mapNotNull { it.availableAt }
            .filter { it > now }
            .minOrNull()
        val nextAt = listOfNotNull(nextFajr, nextUnlock).minOrNull()?.plus(5_000L)
            ?: Calendar.getInstance().apply {
                timeInMillis = now
                add(Calendar.DAY_OF_MONTH, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 5)
            }.timeInMillis
        context.getSystemService(AlarmManager::class.java).set(
            AlarmManager.RTC,
            nextAt,
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, TasksWidget::class.java).setAction(REFRESH),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    }
}
