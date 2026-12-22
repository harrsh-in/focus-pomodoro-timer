package com.harrsh.pomodoroapp

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The home screen widget. Dart sends the timer state over a channel (see
 * TimerWidgetService); it is kept here and drawn with a system-ticked
 * Chronometer, so the widget counts down with the app closed. Buttons send
 * actions to [TimerActions]. The end alarm set here wakes Dart at the end of
 * a running interval, so auto-start works with no screen.
 */
class TimerWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        render(context, manager, ids)

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            // The clock base of a Chronometer and the alarm are lost at reboot,
            // and a changed clock moves the end time.
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED -> resync(context, runIfEnded = true)
        }
    }

    private class Palette(
        val background: Int,
        val outlineButton: Int,
        val fillButton: Int,
        val textPrimary: Int,
        val textSecondary: Int,
        val onFill: Int,
        val accentBreak: Int,
    )

    companion object {
        private const val CHANNEL = "com.harrsh.pomodoroapp/timer_widget"
        private const val PREFS = "timer_widget"

        // docs/ui-design.md colour tokens.
        private val DARK = Palette(
            R.drawable.widget_bg_dark,
            R.drawable.widget_button_outline_dark,
            R.drawable.widget_button_fill_dark,
            0xFFFAFAFA.toInt(),
            0xFFA1A1AA.toInt(),
            0xFF09090B.toInt(),
            0xFF38BDF8.toInt(),
        )
        private val LIGHT = Palette(
            R.drawable.widget_bg_light,
            R.drawable.widget_button_outline_light,
            R.drawable.widget_button_fill_light,
            0xFF18181B.toInt(),
            0xFF52525B.toInt(),
            0xFFFAFAFA.toInt(),
            0xFF0369A1.toInt(),
        )

        /**
         * Registers the channel on [messenger]. [onDone] is for the headless
         * engine: Dart calls it when the action is applied.
         */
        fun register(
            context: Context,
            messenger: BinaryMessenger,
            onDone: ((handled: Boolean) -> Unit)? = null,
        ): MethodChannel {
            val app = context.applicationContext
            return MethodChannel(messenger, CHANNEL).also { channel ->
                channel.setMethodCallHandler { call, result ->
                    when (call.method) {
                        "update" -> {
                            prefs(app).edit()
                                .putString("status", call.argument<String>("status"))
                                .putString("title", call.argument<String>("title"))
                                .putLong("endsAt", call.argument<Number>("endsAtEpochMs")?.toLong() ?: -1L)
                                .putLong("remaining", call.argument<Number>("remainingMs")?.toLong() ?: -1L)
                                .putBoolean("isBreak", call.argument<Boolean>("isBreak") ?: false)
                                .apply()
                            resync(app)
                            result.success(null)
                        }
                        "theme" -> {
                            prefs(app).edit().putString("theme", call.arguments as String).apply()
                            render(app)
                            result.success(null)
                        }
                        "done" -> {
                            result.success(null)
                            onDone?.invoke(call.arguments as Boolean)
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        }

        /**
         * Shows the result of `pause` or `resume` before Dart has applied it,
         * on the widget and the notification. Dart is the source of truth and
         * sends the real state a moment later.
         */
        fun preview(context: Context, action: String, now: Long) {
            val p = prefs(context)
            val status = p.getString("status", null)
            val edit = p.edit()
            val endsAt: Long?
            val remaining: Long?
            if (action == "pause" && status == "running") {
                remaining = maxOf(0L, p.getLong("endsAt", now) - now)
                endsAt = null
                edit.putString("status", "paused").putLong("endsAt", -1L).putLong("remaining", remaining)
            } else if (action == "resume" && status == "paused") {
                // At least one second, like the state machine.
                remaining = null
                endsAt = now + maxOf(1000L, p.getLong("remaining", 0L))
                edit.putString("status", "running").putLong("endsAt", endsAt).putLong("remaining", -1L)
            } else {
                return
            }
            edit.apply()
            resync(context)
            ProgressNotification.show(context, p.getString("title", "") ?: "", endsAt, remaining)
        }

        private fun prefs(context: Context): SharedPreferences =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        private fun resync(context: Context, runIfEnded: Boolean = false) {
            scheduleEnd(context, runIfEnded)
            render(context)
        }

        /**
         * Wakes Dart at the end of the running interval (action `tick`). With
         * [runIfEnded] an end that has passed (a reboot) runs at once; a state
         * Dart sends itself never does, because Dart is busy with it.
         */
        private fun scheduleEnd(context: Context, runIfEnded: Boolean) {
            val p = prefs(context)
            val endsAt = p.getLong("endsAt", -1L)
            val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val tick = TimerActions.pending(context, "tick")
            if (p.getString("status", null) != "running" || endsAt <= 0) {
                alarms.cancel(tick)
                return
            }
            if (endsAt <= System.currentTimeMillis()) {
                alarms.cancel(tick)
                if (runIfEnded) TimerActions.run(context, "tick") {}
                return
            }
            // A little after the end, so Dart never sees the interval as unfinished.
            val at = endsAt + 500
            val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
            if (exact) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, tick)
            } else {
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, tick)
            }
        }

        private fun render(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TimerWidget::class.java))
            render(context, manager, ids)
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val p = prefs(context)
            val status = p.getString("status", null)
            val running = status == "running"
            val dark = when (p.getString("theme", "system")) {
                "dark" -> true
                "light" -> false
                else -> context.resources.configuration.uiMode and
                    Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
            }
            val colors = if (dark) DARK else LIGHT
            val views = RemoteViews(context.packageName, R.layout.timer_widget)

            views.setInt(android.R.id.background, "setBackgroundResource", colors.background)
            views.setTextColor(R.id.widget_title, colors.textSecondary)
            views.setOnClickPendingIntent(R.id.widget_info, TimerActions.launch(context))

            if (status == null) {
                // Nothing sent yet: a fresh install.
                views.setTextViewText(R.id.widget_title, context.getString(R.string.widget_open_app))
                views.setViewVisibility(R.id.widget_time, View.GONE)
                button(context, views, colors, fill = true, play = true, R.string.widget_open_cd, TimerActions.launch(context))
                manager.updateAppWidget(ids, views)
                return
            }

            val title = p.getString("title", "") ?: ""
            val label = when (status) {
                "paused" -> context.getString(R.string.progress_paused)
                "idle" -> context.getString(R.string.widget_ready)
                "completed" -> context.getString(R.string.widget_up_next)
                else -> null
            }
            views.setTextViewText(
                R.id.widget_title,
                if (label == null) title else context.getString(R.string.widget_title_with_state, label, title),
            )

            val endsAt = p.getLong("endsAt", -1L)
            val remainingMs = if (running) {
                maxOf(0L, endsAt - System.currentTimeMillis())
            } else {
                maxOf(0L, p.getLong("remaining", 0L))
            }
            val base = SystemClock.elapsedRealtime() + ProgressNotification.chronometerMs(remainingMs, running)
            views.setViewVisibility(R.id.widget_time, View.VISIBLE)
            views.setChronometer(R.id.widget_time, base, null, running && remainingMs > 0)
            views.setChronometerCountDown(R.id.widget_time, true)
            views.setTextColor(
                R.id.widget_time,
                if (p.getBoolean("isBreak", false)) colors.accentBreak else colors.textPrimary,
            )

            when (status) {
                "running" -> button(context, views, colors, fill = false, play = false, R.string.widget_pause_cd, TimerActions.pending(context, "pause"))
                "paused" -> button(context, views, colors, fill = true, play = true, R.string.widget_resume_cd, TimerActions.pending(context, "resume"))
                else -> button(context, views, colors, fill = true, play = true, R.string.widget_start_cd, TimerActions.pending(context, "start"))
            }
            manager.updateAppWidget(ids, views)
        }

        private fun button(
            context: Context,
            views: RemoteViews,
            colors: Palette,
            fill: Boolean,
            play: Boolean,
            description: Int,
            tap: PendingIntent,
        ) {
            views.setInt(R.id.widget_button, "setBackgroundResource", if (fill) colors.fillButton else colors.outlineButton)
            views.setImageViewResource(R.id.widget_button, if (play) R.drawable.ic_play else R.drawable.ic_pause)
            views.setInt(R.id.widget_button, "setColorFilter", if (fill) colors.onFill else colors.textPrimary)
            views.setContentDescription(R.id.widget_button, context.getString(description))
            views.setOnClickPendingIntent(R.id.widget_button, tap)
        }
    }
}
