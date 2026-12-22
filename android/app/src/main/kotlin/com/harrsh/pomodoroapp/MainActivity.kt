package com.harrsh.pomodoroapp

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        ProgressNotification.register(this, messenger)
        AmbientSound.register(this, messenger)
        TimerActions.live = TimerWidget.register(this, messenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        TimerActions.live = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
