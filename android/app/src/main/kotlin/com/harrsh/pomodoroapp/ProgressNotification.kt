package com.harrsh.pomodoroapp

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.os.SystemClock
import android.text.format.DateFormat
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Date

/**
 * The ongoing "interval in progress" notification. The standard template
 * only shows a chronometer as small header text, so this uses custom views
 * with a system-ticked Chronometer: the countdown stays large and live
 * without the app reposting every second, even after the app is killed.
 */
object ProgressNotification {
    private const val CHANNEL = "com.harrsh.pomodoroapp/progress_notification"
    // Id 2 is this class (progress). Ids 1 and 3 belong to
    // flutter_local_notifications (completion alarms); keep in step with
    // NotificationService. Not prefixed "timer_": NotificationService
    // deletes those channels.
    private const val CHANNEL_ID = "ongoing_timer"
    // Created at IMPORTANCE_LOW by an earlier build. Android never raises an
    // existing channel's importance, so it is replaced, not updated.
    private const val LEGACY_CHANNEL_ID = "progress"
    const val NOTIFICATION_ID = 2

    // Last state Dart showed, as (title, endsAtEpochMs, pausedRemainingMs);
    // null when none is shown.
    private var last: Triple<String, Long?, Long?>? = null

    fun register(context: Context, messenger: BinaryMessenger) {
        val appContext = context.applicationContext
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "show" -> {
                    show(
                        appContext,
                        title = call.argument<String>("title") ?: "",
                        endsAtEpochMs = call.argument<Number>("endsAtEpochMs")?.toLong(),
                        pausedRemainingMs = call.argument<Number>("remainingMs")?.toLong(),
                    )
                    result.success(null)
                }
                "cancel" -> {
                    last = null
                    manager(appContext).cancel(NOTIFICATION_ID)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * Shows again what Dart last showed. For the ambient sound service when
     * it ends right after starting, because its own notification replaced it.
     */
    fun repost(context: Context) {
        last?.let { (title, endsAt, remaining) -> show(context, title, endsAt, remaining) }
    }

    fun show(
        context: Context,
        title: String,
        endsAtEpochMs: Long?,
        pausedRemainingMs: Long?,
    ) {
        last = Triple(title, endsAtEpochMs, pausedRemainingMs)
        val notification = build(context, title, endsAtEpochMs, pausedRemainingMs)
        if (notification == null) {
            manager(context).cancel(NOTIFICATION_ID)
        } else {
            manager(context).notify(NOTIFICATION_ID, notification)
        }
    }

    /**
     * The notification itself, also used by the ambient sound service as its
     * foreground notification so the shade shows one entry. Running when
     * [endsAtEpochMs] is set, otherwise paused with [pausedRemainingMs] left.
     * Null when no time is left.
     */
    fun build(
        context: Context,
        title: String,
        endsAtEpochMs: Long?,
        pausedRemainingMs: Long?,
    ): Notification? {
        val running = endsAtEpochMs != null
        val remainingMs = endsAtEpochMs?.let { it - System.currentTimeMillis() }
            ?: pausedRemainingMs
            ?: 0L
        if (remainingMs <= 0) return null
        val status = if (running) {
            context.getString(
                R.string.progress_ends_at,
                DateFormat.getTimeFormat(context).format(Date(endsAtEpochMs!!)),
            )
        } else {
            context.getString(R.string.progress_paused)
        }
        val base = SystemClock.elapsedRealtime() + chronometerMs(remainingMs, running)

        fun views(layout: Int) = RemoteViews(context.packageName, layout).apply {
            setTextViewText(R.id.progress_title, title)
            setTextViewText(R.id.progress_status, status)
            setChronometer(R.id.progress_time, base, null, running)
            setChronometerCountDown(R.id.progress_time, true)
        }

        ensureChannel(context)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setPriority(Notification.PRIORITY_DEFAULT)
        }
        builder
            .setSmallIcon(R.drawable.ic_stat_timer)
            // Used by accessibility services and surfaces without custom views.
            .setContentTitle(title)
            .setContentText(status)
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomContentView(views(R.layout.notification_progress))
            .setCustomBigContentView(views(R.layout.notification_progress_expanded))
            .setContentIntent(launchIntent(context))
            .addAction(toggleAction(context, running))
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setShowWhen(false)
            .setOnlyAlertOnce(true)
            // Survives "Clear all"; Android 14+ still allows swiping it away.
            .setOngoing(true)
            .setAutoCancel(false)
        if (running && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Removed at the end even if the app is dead, so it never counts
            // into negative time; the completion alert takes over.
            builder.setTimeoutAfter(remainingMs)
        }
        return builder.build()
    }

    /**
     * How far past now a countdown Chronometer's base must be. It truncates to
     * whole seconds; +999 rounds up so it shows the same digits as the in-app
     * timer (25:00 at start, 00:00 at end). A stopped one is read by the
     * launcher a little later, so it gets whole seconds plus half a second of
     * room, and the digits cannot drop by one.
     */
    fun chronometerMs(remainingMs: Long, running: Boolean): Long =
        if (running) remainingMs + 999 else (remainingMs + 999) / 1000 * 1000 + 500

    /** Pause while running, Resume while paused. A broadcast, so no activity opens. */
    private fun toggleAction(context: Context, running: Boolean): Notification.Action {
        val (icon, label, action) = if (running) {
            Triple(R.drawable.ic_pause, R.string.action_pause, "pause")
        } else {
            Triple(R.drawable.ic_play, R.string.action_resume, "resume")
        }
        return Notification.Action.Builder(
            Icon.createWithResource(context, icon),
            context.getString(label),
            TimerActions.pending(context, action),
        ).build()
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        manager(context).deleteNotificationChannel(LEGACY_CHANNEL_ID)
        // DEFAULT, not LOW: LOW is filed under "Silent" in the shade. It still
        // never alerts: no sound or vibration, and setOnlyAlertOnce.
        val channel = NotificationChannel(
            CHANNEL_ID,
            context.getString(R.string.progress_channel_name),
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = context.getString(R.string.progress_channel_description)
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager(context).createNotificationChannel(channel)
    }

    private fun launchIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun manager(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
}
