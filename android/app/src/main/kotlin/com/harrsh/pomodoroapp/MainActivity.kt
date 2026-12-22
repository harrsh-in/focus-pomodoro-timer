package com.harrsh.pomodoroapp

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ProgressNotification.register(this, flutterEngine.dartExecutor.binaryMessenger)
        AmbientSound.register(this, flutterEngine.dartExecutor.binaryMessenger)
    }
}
