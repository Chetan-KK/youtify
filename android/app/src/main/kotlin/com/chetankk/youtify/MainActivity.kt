package com.chetankk.youtify

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val channelName = "youtify/bg_service"
    private val shareChannelName = "youtify/share"
    private var shareChannel: MethodChannel? = null
    private var pendingSharedText: String? = null

    private fun extractSharedText(intent: Intent?): String? {
        if (intent == null) return null
        val action = intent.action
        if (action == Intent.ACTION_SEND) {
            val extraText = intent.getStringExtra(Intent.EXTRA_TEXT)
                ?: intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            if (!extraText.isNullOrBlank()) return extraText
            val clip = intent.clipData
            if (clip != null && clip.itemCount > 0) {
                val clipText = clip.getItemAt(0)?.coerceToText(this)?.toString()
                if (!clipText.isNullOrBlank()) return clipText
            }
        } else if (action == Intent.ACTION_VIEW) {
            val data = intent.dataString
            if (!data.isNullOrBlank()) return data
        }
        return null
    }

    private fun deliverSharedIntent(intent: Intent?) {
        val shared = extractSharedText(intent)?.trim()
        Log.d("YoutifyShare", "deliverSharedIntent action=${intent?.action} shared=$shared hasChannel=${shareChannel != null}")
        if (shared.isNullOrEmpty()) return
        if (shareChannel != null) {
            pendingSharedText = null
            shareChannel?.invokeMethod("onSharedText", shared)
        } else {
            pendingSharedText = shared
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                "youtify_invites",
                "Room Invites",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Notifications when friends invite you to a listening room"
            }
            manager?.createNotificationChannel(channel)
        }
        deliverSharedIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        deliverSharedIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (pendingSharedText.isNullOrEmpty()) {
            pendingSharedText = extractSharedText(intent)?.trim()
        }
        val sc = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannelName)
        shareChannel = sc
        sc.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedText" -> {
                    val value = pendingSharedText
                    pendingSharedText = null
                    result.success(value)
                }
                else -> result.notImplemented()
            }
        }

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
