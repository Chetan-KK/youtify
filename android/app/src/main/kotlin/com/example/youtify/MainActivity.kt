package com.example.youtify

import android.content.Intent
import android.os.Build
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val channelName = "youtify/bg_service"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)

        MediaKeepAliveService.mediaActionHandler = { action, value ->
            channel.invokeMethod(
                "onMediaAction",
                mapOf("action" to action, "value" to value),
            )
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "loadUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    val title = call.argument<String>("title") ?: "Youtify"
                    val artist = call.argument<String>("artist") ?: "Playing in background"
                    val artwork = call.argument<String>("artwork")
                    val intent = Intent(this, MediaKeepAliveService::class.java).apply {
                        action = MediaKeepAliveService.ACTION_LOAD
                        putExtra(MediaKeepAliveService.EXTRA_URL, url)
                        putExtra(MediaKeepAliveService.EXTRA_TITLE, title)
                        putExtra(MediaKeepAliveService.EXTRA_ARTIST, artist)
                        if (artwork != null) {
                            putExtra(MediaKeepAliveService.EXTRA_ARTWORK, artwork)
                        }
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(null)
                }
                "updatePlayback" -> {
                    val title = call.argument<String>("title") ?: "Youtify"
                    val artist = call.argument<String>("artist") ?: ""
                    val artwork = call.argument<String>("artwork")
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    val positionMs = (call.argument<Number>("positionMs") ?: 0).toLong()
                    val durationMs = (call.argument<Number>("durationMs") ?: 0).toLong()
                    val isLiked = call.argument<Boolean>("isLiked") ?: false
                    MediaKeepAliveService.updatePlayback(
                        title = title,
                        artist = artist,
                        artworkUrl = artwork,
                        isPlaying = isPlaying,
                        positionMs = positionMs,
                        durationMs = durationMs,
                        isLiked = isLiked,
                    )
                    result.success(null)
                }
                "evalJs" -> {
                    val script = call.argument<String>("script") ?: ""
                    MediaKeepAliveService.evalJs(script) { value ->
                        result.success(value)
                    }
                }
                "getActiveState" -> {
                    MediaKeepAliveService.getActiveState { state ->
                        result.success(state)
                    }
                }
                "getDebugSnapshot" -> {
                    MediaKeepAliveService.getDebugSnapshot { snapshot ->
                        result.success(snapshot)
                    }
                }
                "stop" -> {
                    val intent = Intent(this, MediaKeepAliveService::class.java).apply {
                        action = MediaKeepAliveService.ACTION_STOP
                    }
                    startService(intent)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
