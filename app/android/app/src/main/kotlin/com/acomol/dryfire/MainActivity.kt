package com.acomol.dryfire

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dryfire/frames")
            .setMethodCallHandler { call, result ->
                worker.execute {
                    try {
                        val path = call.argument<String>("path")!!
                        val value = when (call.method) {
                            "times" -> VideoFrames.times(path)
                            "audio" -> VideoAudio.pcm(
                                path,
                                call.argument<Int>("fromMs")!!,
                                call.argument<Int>("lengthMs")!!,
                            )
                            "frames" -> VideoFrames.frames(
                                path,
                                call.argument<Int>("start")!!,
                                call.argument<Int>("count")!!,
                                call.argument<Int>("step")!!,
                                call.argument<Int>("maxSide")!!,
                            )
                            else -> null
                        }
                        runOnUiThread {
                            if (value == null) result.notImplemented() else result.success(value)
                        }
                    } catch (e: Throwable) {
                        // OutOfMemoryError тоже показываем пользователю, а не роняем приложение.
                        runOnUiThread { result.error("video", e.message ?: e.toString(), null) }
                    }
                }
            }
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }
}
