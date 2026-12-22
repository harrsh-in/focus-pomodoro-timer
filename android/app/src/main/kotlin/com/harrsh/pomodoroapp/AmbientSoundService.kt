package com.harrsh.pomodoroapp

import android.app.Notification
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.util.Log

/**
 * Loops one ambient sound during a focus interval, also with the screen off
 * or the app swiped away. It stops itself at the interval's end time, so it
 * never outlives the timer, and on permanent audio focus loss or headphone
 * unplug. Its foreground notification is the progress notification, so the
 * shade shows one entry.
 *
 * Android 12+ refuses to start a foreground service while the app is in the
 * background. Dart syncs whenever the timer state or visibility changes, so
 * the sound starts the next time the app is visible; until then it stays
 * silent.
 */
class AmbientSoundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val endTask = Runnable {
        Log.i(TAG, "Stopped: interval ended")
        shutdown(removeNotification = true)
    }
    private var player: MediaPlayer? = null
    private var soundId = ""
    private var volume = 50
    private var endsAtEpochMs = 0L
    private var title = ""
    private var focusRequest: AudioFocusRequest? = null
    private var ducked = false
    private var pausedByFocus = false
    private var receiverRegistered = false

    private val noisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            // Headphones unplugged: do not jump to the speaker, and do not
            // come back on it when Dart syncs again.
            Log.i(TAG, "Stopped: audio became noisy (headphones or Bluetooth off)")
            shutdown(suppress = true)
        }
    }

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            // Another app took audio for good (YouTube Music). Stop; Dart asks
            // again when the user returns to this app, and the sound restarts
            // only if nothing else is playing then.
            AudioManager.AUDIOFOCUS_LOSS -> {
                Log.i(TAG, "Stopped: another app took audio")
                focusLostEndsAt = endsAtEpochMs
                shutdown()
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                player?.pause()
                pausedByFocus = true
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                ducked = true
                applyVolume()
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                ducked = false
                applyVolume()
                if (pausedByFocus) {
                    player?.start()
                    pausedByFocus = false
                }
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        instance = this
        startPending = false
        if (intent == null) {
            // Not sticky, so this should not happen; never leave a bare
            // foreground service behind.
            stopSelf()
            return START_NOT_STICKY
        }
        title = intent.getStringExtra(EXTRA_TITLE) ?: ""
        endsAtEpochMs = intent.getLongExtra(EXTRA_ENDS_AT, 0L)
        // startForegroundService promises a startForeground call, so the
        // notification must exist even if the end time has just passed; the
        // end task then removes it at once.
        val shownEndsAt = maxOf(endsAtEpochMs, System.currentTimeMillis() + 1000)
        val notification = ProgressNotification.build(this, title, shownEndsAt, null)
        if (notification == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        startForegroundCompat(notification)
        if (stopAfterStart) {
            // Paused or stopped while this start was on its way. Its
            // notification replaced the one Dart showed, so show that again.
            stopAfterStart = false
            shutdown(removeNotification = true)
            ProgressNotification.repost(this)
            return START_NOT_STICKY
        }
        applySettings(
            intent.getStringExtra(EXTRA_SOUND) ?: "",
            intent.getIntExtra(EXTRA_VOLUME, 50),
            endsAtEpochMs,
        )
        return START_NOT_STICKY
    }

    private fun startForegroundCompat(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                ProgressNotification.NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
            )
        } else {
            startForeground(ProgressNotification.NOTIFICATION_ID, notification)
        }
    }

    /** Applies a new sound, volume or end time to the running service. */
    private fun applySettings(sound: String, newVolume: Int, endsAt: Long) {
        volume = newVolume
        applyVolume()
        endsAtEpochMs = endsAt
        handler.removeCallbacks(endTask)
        handler.postDelayed(endTask, (endsAtEpochMs - System.currentTimeMillis()).coerceAtLeast(0))
        if (sound != soundId || player == null) {
            soundId = sound
            startPlayer()
        }
    }

    private fun startPlayer() {
        stopPlayer()
        // Sounds are res/raw files named ambient_<id>. A missing file ends
        // the service quietly instead of crashing.
        val resId = resources.getIdentifier("ambient_$soundId", "raw", packageName)
        if (resId == 0 || !requestFocus()) {
            Log.w(TAG, "Not started: sound $soundId missing or audio focus refused")
            shutdown()
            return
        }
        try {
            val newPlayer = MediaPlayer()
            player = newPlayer
            newPlayer.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
            )
            // Keeps the CPU awake while playing with the screen off.
            newPlayer.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
            resources.openRawResourceFd(resId).use {
                newPlayer.setDataSource(it.fileDescriptor, it.startOffset, it.length)
            }
            newPlayer.isLooping = true
            // Prepared off the main thread; a newer player may have replaced
            // this one by then.
            newPlayer.setOnPreparedListener {
                if (player === it) {
                    applyVolume()
                    it.start()
                }
            }
            newPlayer.setOnErrorListener { failed, what, extra ->
                Log.w(TAG, "Player error $what/$extra")
                if (player === failed) shutdown()
                true
            }
            newPlayer.prepareAsync()
            if (!receiverRegistered) {
                registerReceiver(noisyReceiver, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
                receiverRegistered = true
            }
        } catch (e: Exception) {
            Log.w(TAG, "Player failed", e)
            shutdown()
        }
    }

    private fun requestFocus(): Boolean {
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build(),
                )
                .setOnAudioFocusChangeListener(focusListener)
                .build()
                .also { focusRequest = it }
            audio.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(
                focusListener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN,
            ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
    }

    private fun abandonFocus() {
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { audio.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(focusListener)
        }
    }

    private fun applyVolume() {
        // Ducked for another app's short sound, such as the chime.
        val level = volume / 100f * if (ducked) 0.3f else 1f
        player?.setVolume(level, level)
    }

    private fun stopPlayer() {
        player?.release()
        player = null
        pausedByFocus = false
    }

    /**
     * Stops sound and service. The notification stays (it is the paused or
     * running progress notification) unless the interval is over. Runs on the
     * main thread, so a Dart cancel of the notification right after is
     * handled after this.
     */
    fun shutdown(removeNotification: Boolean = false, suppress: Boolean = false) {
        // Headphones unplugged: stay stopped for this interval instead of
        // restarting on the next sync.
        if (suppress) suppressedEndsAt = endsAtEpochMs
        if (instance === this) instance = null
        handler.removeCallbacks(endTask)
        stopPlayer()
        abandonFocus()
        if (receiverRegistered) {
            unregisterReceiver(noisyReceiver)
            receiverRegistered = false
        }
        if (removeNotification) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            stopForeground(STOP_FOREGROUND_DETACH)
            // A detached notification keeps no timeout, so post it again as a
            // normal one that Android removes at the interval's end.
            ProgressNotification.build(this, title, endsAtEpochMs, null)?.let {
                (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .notify(ProgressNotification.NOTIFICATION_ID, it)
            }
        }
        stopSelf()
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        handler.removeCallbacks(endTask)
        stopPlayer()
        abandonFocus()
        if (receiverRegistered) {
            unregisterReceiver(noisyReceiver)
            receiverRegistered = false
        }
        super.onDestroy()
    }

    companion object {
        private const val TAG = "PomodoroAmbient"
        private const val EXTRA_SOUND = "sound"
        private const val EXTRA_VOLUME = "volume"
        private const val EXTRA_ENDS_AT = "endsAt"
        private const val EXTRA_TITLE = "title"

        private var instance: AmbientSoundService? = null

        // End time of an interval whose sound was stopped by a headphone
        // unplug; syncs for it are ignored, so it never jumps to the speaker.
        // Reset when Dart stops the sound (pause, end, reset).
        private var suppressedEndsAt = 0L

        // Interval whose sound stopped because another app took audio; it
        // restarts only when nothing else plays.
        private var focusLostEndsAt = 0L

        // A start intent is on its way to onStartCommand, and a stop came in
        // meanwhile: the new service must end at once instead of playing.
        private var startPending = false
        private var stopAfterStart = false

        val isRunning: Boolean get() = instance != null

        /**
         * Plays [sound] until [endsAtEpochMs], or stops when either is null.
         * Safe to call with the same values again.
         */
        fun sync(context: Context, sound: String?, volume: Int, endsAtEpochMs: Long?, title: String) {
            val running = instance
            if (sound == null || endsAtEpochMs == null || endsAtEpochMs <= System.currentTimeMillis()) {
                suppressedEndsAt = 0L
                focusLostEndsAt = 0L
                if (running == null && startPending) stopAfterStart = true
                running?.shutdown()
                return
            }
            if (endsAtEpochMs == suppressedEndsAt) return
            if (running == null && endsAtEpochMs == focusLostEndsAt &&
                (context.getSystemService(Context.AUDIO_SERVICE) as AudioManager).isMusicActive
            ) {
                return
            }
            if (running != null) {
                running.title = title
                running.applySettings(sound, volume, endsAtEpochMs)
                return
            }
            val intent = Intent(context, AmbientSoundService::class.java)
                .putExtra(EXTRA_SOUND, sound)
                .putExtra(EXTRA_VOLUME, volume)
                .putExtra(EXTRA_ENDS_AT, endsAtEpochMs)
                .putExtra(EXTRA_TITLE, title)
            stopAfterStart = false
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                startPending = true
            } catch (e: IllegalStateException) {
                // Android 12+: not allowed while the app is in the background.
                Log.i(TAG, "Not started: app in background")
            } catch (e: SecurityException) {
                // Foreground service permission missing: stay silent.
                Log.w(TAG, "Not started", e)
            }
        }
    }
}
