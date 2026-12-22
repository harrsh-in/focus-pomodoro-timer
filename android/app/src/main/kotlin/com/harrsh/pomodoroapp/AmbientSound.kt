package com.harrsh.pomodoroapp

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Method channel for the ambient focus sound: `sync` drives
 * [AmbientSoundService]; `preview` plays a few seconds in the settings sheet.
 */
object AmbientSound {
    private const val CHANNEL = "com.harrsh.pomodoroapp/ambient"
    private const val PREVIEW_MS = 5000L

    private val handler = Handler(Looper.getMainLooper())
    private var preview: MediaPlayer? = null
    private val stopPreview = Runnable { release() }

    fun register(context: Context, messenger: BinaryMessenger) {
        val appContext = context.applicationContext
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> {
                    AmbientSoundService.sync(
                        appContext,
                        sound = call.argument<String>("soundId"),
                        volume = call.argument<Int>("volume") ?: 50,
                        endsAtEpochMs = call.argument<Number>("endsAtEpochMs")?.toLong(),
                        title = call.argument<String>("title") ?: "",
                    )
                    result.success(null)
                }
                "preview" -> {
                    // While the service plays, a sound change is already
                    // audible there; a second player would double it.
                    if (!AmbientSoundService.isRunning) {
                        play(
                            appContext,
                            call.argument<String>("soundId") ?: "",
                            call.argument<Int>("volume") ?: 50,
                        )
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun play(context: Context, soundId: String, volume: Int) {
        release()
        val resId = context.resources.getIdentifier("ambient_$soundId", "raw", context.packageName)
        if (resId == 0) return
        try {
            val player = MediaPlayer()
            preview = player
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
            )
            context.resources.openRawResourceFd(resId).use {
                player.setDataSource(it.fileDescriptor, it.startOffset, it.length)
            }
            val level = volume / 100f
            player.setVolume(level, level)
            player.setOnPreparedListener { if (preview === it) it.start() }
            player.setOnErrorListener { failed, _, _ ->
                if (preview === failed) release()
                true
            }
            player.prepareAsync()
            handler.postDelayed(stopPreview, PREVIEW_MS)
        } catch (e: Exception) {
            release()
        }
    }

    private fun release() {
        handler.removeCallbacks(stopPreview)
        preview?.release()
        preview = null
    }
}
