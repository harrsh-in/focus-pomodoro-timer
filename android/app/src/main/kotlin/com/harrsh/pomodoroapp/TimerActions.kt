package com.harrsh.pomodoroapp

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/** Receives taps from the widget and the notification buttons, and the end alarm. */
class TimerActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.getStringExtra(TimerActions.EXTRA_ACTION) ?: return
        val pending = goAsync()
        TimerActions.run(context.applicationContext, action) { pending.finish() }
    }
}

/**
 * Applies `pause`, `resume`, `start` and `tick` (an interval ended) through
 * the Dart state machine, so there is one source of truth. With the app's
 * engine alive the action goes to it; otherwise a headless engine runs the
 * Dart entry point `timerAction`, applies it and shuts down.
 */
object TimerActions {
    const val EXTRA_ACTION = "action"
    private const val ENTRY_POINT = "timerAction"
    // goAsync() allows about 10 seconds.
    private const val TIMEOUT_MS = 9_000L

    /** Channel of the running activity's engine; null when there is no screen. */
    var live: MethodChannel? = null

    private var headless: FlutterEngine? = null
    private val handler = Handler(Looper.getMainLooper())

    fun pending(context: Context, action: String): PendingIntent = PendingIntent.getBroadcast(
        context,
        action.hashCode(),
        Intent(context, TimerActionReceiver::class.java).putExtra(EXTRA_ACTION, action),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    fun launch(context: Context): PendingIntent = PendingIntent.getActivity(
        context,
        0,
        launchIntent(context),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun launchIntent(context: Context) = Intent(context, MainActivity::class.java)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

    /** Runs [action]; [onFinished] is called once it is applied. */
    fun run(context: Context, action: String, onFinished: () -> Unit) {
        val channel = live
        // One headless run at a time; a tap during it is dropped.
        if (channel == null && headless != null) {
            onFinished()
            return
        }
        // Starting a cold engine takes a second or more, so the widget and the
        // notification show the result at once. Dart then sends the real state,
        // worked out from the same tap time, so the two agree to the second.
        val at = System.currentTimeMillis()
        TimerWidget.preview(context, action, at)
        if (channel != null) {
            channel.invokeMethod("action", mapOf("action" to action, "atMs" to at), object : MethodChannel.Result {
                override fun success(result: Any?) {
                    if (result == false) context.startActivity(launchIntent(context))
                    onFinished()
                }

                override fun error(code: String, message: String?, details: Any?) = onFinished()

                // Dart is not ready yet: the app is still starting.
                override fun notImplemented() = onFinished()
            })
            return
        }
        startHeadless(context, action, at, onFinished)
    }

    private fun startHeadless(context: Context, action: String, at: Long, onFinished: () -> Unit) {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context)
        loader.ensureInitializationComplete(context, null)

        val engine = FlutterEngine(context)
        headless = engine
        var finished = false
        fun finish(handled: Boolean) {
            if (finished) return
            finished = true
            handler.removeCallbacksAndMessages(null)
            engine.destroy()
            headless = null
            // Only the app can show the notification permission prompt.
            if (!handled) context.startActivity(launchIntent(context))
            onFinished()
        }

        val messenger = engine.dartExecutor.binaryMessenger
        ProgressNotification.register(context, messenger)
        AmbientSound.register(context, messenger)
        TimerWidget.register(context, messenger, ::finish)
        handler.postDelayed({ finish(true) }, TIMEOUT_MS)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), ENTRY_POINT),
            listOf(action, at.toString()),
        )
    }
}
