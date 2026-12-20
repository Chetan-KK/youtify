package com.chetankk.youtify

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.view.View
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class PersistentWebView(context: Context) : WebView(context) {
    override fun onWindowVisibilityChanged(visibility: Int) {
        super.onWindowVisibilityChanged(View.VISIBLE)
    }
}

class MediaKeepAliveService : Service() {
    companion object {
        const val CHANNEL_ID = "youtify_bg_playback"
        const val NOTIFICATION_ID = 4041
        const val ACTION_LOAD = "youtify.ACTION_LOAD"
        const val ACTION_STOP = "youtify.ACTION_STOP"
        const val ACTION_PLAY_PAUSE = "youtify.ACTION_PLAY_PAUSE"
        const val ACTION_NEXT = "youtify.ACTION_NEXT"
        const val ACTION_PREV = "youtify.ACTION_PREV"
        const val ACTION_LIKE = "youtify.ACTION_LIKE"

        const val EXTRA_URL = "url"
        const val EXTRA_TITLE = "title"
        const val EXTRA_ARTIST = "artist"
        const val EXTRA_ARTWORK = "artwork"

        @Volatile
        private var instance: MediaKeepAliveService? = null

        @Volatile
        var mediaActionHandler: ((String, Long?) -> Unit)? = null

        private val mainHandler = Handler(Looper.getMainLooper())
        private val artExecutor = Executors.newSingleThreadExecutor()

        fun evalJs(script: String, callback: ((String?) -> Unit)? = null) {
            mainHandler.post {
                val wv = instance?.webView
                if (wv == null) {
                    callback?.invoke(null)
                    return@post
                }
                wv.evaluateJavascript(script) { value ->
                    callback?.invoke(value)
                }
            }
        }

        fun getActiveState(callback: (Map<String, Any?>) -> Unit) {
            mainHandler.post {
                val svc = instance
                val wv = svc?.webView
                val url = wv?.url
                if (svc == null || wv == null || url.isNullOrBlank()) {
                    callback(mapOf("active" to false))
                    return@post
                }
                callback(
                    mapOf(
                        "active" to true,
                        "url" to url,
                        "isPlaying" to svc.currentIsPlaying,
                    ),
                )
            }
        }

        fun getDebugSnapshot(callback: (Map<String, Any?>) -> Unit) {
            mainHandler.post {
                val wv = instance?.webView
                if (wv == null) {
                    callback(mapOf("url" to null, "title" to null, "png" to null))
                    return@post
                }
                var pngBytes: ByteArray? = null
                try {
                    val w = if (wv.width > 0) wv.width else 1280
                    val h = if (wv.height > 0) wv.height else 720
                    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                    val canvas = Canvas(bmp)
                    wv.draw(canvas)
                    val scaled = Bitmap.createScaledBitmap(bmp, 640, 360, true)
                    val out = ByteArrayOutputStream()
                    scaled.compress(Bitmap.CompressFormat.PNG, 80, out)
                    pngBytes = out.toByteArray()
                    if (scaled !== bmp) scaled.recycle()
                    bmp.recycle()
                } catch (_: Exception) {}
                val currentUrl = wv.url
                val pageTitle = wv.title
                wv.evaluateJavascript(
                    """
                    (function() {
                      var p = document.getElementById('movie_player');
                      var v = document.querySelector('video');
                      return JSON.stringify({
                        state: p && p.getPlayerState ? p.getPlayerState() : -99,
                        adShowing: !!(p && (p.classList.contains('ad-showing') || p.classList.contains('ad-interrupting'))),
                        t: v && isFinite(v.currentTime) ? v.currentTime : 0,
                        d: v && isFinite(v.duration) ? v.duration : 0,
                        paused: v ? !!v.paused : true,
                        readyState: v ? v.readyState : 0
                      });
                    })();
                    """.trimIndent(),
                ) { jsInfo ->
                    callback(
                        mapOf(
                            "url" to currentUrl,
                            "title" to pageTitle,
                            "info" to jsInfo,
                            "png" to pngBytes,
                        ),
                    )
                }
            }
        }

        fun updatePlayback(
            title: String,
            artist: String,
            artworkUrl: String?,
            isPlaying: Boolean,
            positionMs: Long,
            durationMs: Long,
            isLiked: Boolean,
        ) {
            mainHandler.post {
                instance?.applyPlaybackUpdate(
                    title = title,
                    artist = artist,
                    artworkUrl = artworkUrl,
                    isPlaying = isPlaying,
                    positionMs = positionMs,
                    durationMs = durationMs,
                    isLiked = isLiked,
                )
            }
        }
    }

    private var webView: PersistentWebView? = null
    private var mediaSession: MediaSession? = null
    private var desiredPlaying = true

    private var currentTitle = "Youtify"
    private var currentArtist = "Playing in background"
    private var currentArtworkUrl: String? = null
    private var currentBitmap: Bitmap? = null
    private var currentIsPlaying = true
    private var currentPositionMs = 0L
    private var currentDurationMs = 0L
    private var currentIsLiked = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        ensureMediaSession()
        ensureWebView()
    }

    private fun ensureMediaSession() {
        if (mediaSession != null) return
        val session = MediaSession(this, "YoutifyMediaSession")
        session.setCallback(
            object : MediaSession.Callback() {
                override fun onPlay() {
                    dispatchMediaAction("play", null)
                }

                override fun onPause() {
                    dispatchMediaAction("pause", null)
                }

                override fun onSkipToNext() {
                    dispatchMediaAction("next", null)
                }

                override fun onSkipToPrevious() {
                    dispatchMediaAction("previous", null)
                }

                override fun onSeekTo(pos: Long) {
                    dispatchMediaAction("seek", pos)
                }
            },
        )
        session.isActive = true
        mediaSession = session
    }

    private fun dispatchMediaAction(action: String, value: Long?) {
        mainHandler.post {
            mediaActionHandler?.invoke(action, value)
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun ensureWebView() {
        if (webView != null) return
        val wv = PersistentWebView(applicationContext)
        wv.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            mediaPlaybackRequiresUserGesture = false
            useWideViewPort = true
            loadWithOverviewMode = true
            mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            wv.setRendererPriorityPolicy(WebView.RENDERER_PRIORITY_IMPORTANT, false)
        }
        wv.measure(
            View.MeasureSpec.makeMeasureSpec(412, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(732, View.MeasureSpec.EXACTLY),
        )
        wv.layout(0, 0, 412, 732)
        wv.webChromeClient = WebChromeClient()
        wv.webViewClient = object : WebViewClient() {
            override fun shouldInterceptRequest(
                view: WebView?,
                request: WebResourceRequest?,
            ): WebResourceResponse? {
                val url = request?.url?.toString()?.lowercase() ?: return null
                if (isAdRequest(url)) {
                    return WebResourceResponse(
                        "text/plain",
                        "utf-8",
                        ByteArrayInputStream(ByteArray(0)),
                    )
                }
                return super.shouldInterceptRequest(view, request)
            }

            override fun onPageStarted(
                view: WebView?,
                url: String?,
                favicon: Bitmap?,
            ) {
                super.onPageStarted(view, url, favicon)
                injectAdBlockScript()
            }

            override fun onPageFinished(view: WebView?, url: String?) {
                super.onPageFinished(view, url)
                injectAdBlockScript()
                injectBackgroundPatch()
            }
        }
        webView = wv
    }

    private fun isAdRequest(url: String): Boolean {
        return url.contains("doubleclick.net") ||
            url.contains("googlesyndication.com") ||
            url.contains("googleadservices.com") ||
            url.contains("adservice.google.") ||
            url.contains("/pagead/") ||
            url.contains("/api/stats/ads") ||
            url.contains("/ptracking") ||
            url.contains("/get_midroll_info")
    }

    private fun injectAdBlockScript() {
        webView?.evaluateJavascript(
            """
            (function() {
              if (window.__youtifyAdBlockV3) return;
              window.__youtifyAdBlockV3 = true;

              function pruneAds(obj) {
                if (!obj || typeof obj !== 'object') return obj;
                try {
                  delete obj.adPlacements;
                  delete obj.playerAds;
                  delete obj.adSlots;
                  delete obj.adBreakHeartbeatParams;
                } catch (e) {}
                return obj;
              }

              try {
                if (window.ytInitialPlayerResponse) {
                  pruneAds(window.ytInitialPlayerResponse);
                }
                var _ytResp = window.ytInitialPlayerResponse;
                Object.defineProperty(window, 'ytInitialPlayerResponse', {
                  configurable: true,
                  get: function() { return _ytResp; },
                  set: function(val) { _ytResp = pruneAds(val); }
                });
              } catch (e) {}

              setInterval(function() {
                try {
                  var player = document.getElementById('movie_player');
                  var video = document.querySelector('video');
                  var adShowing = (player && (player.classList.contains('ad-showing') || player.classList.contains('ad-interrupting'))) ||
                    !!document.querySelector('.ad-showing, .ad-interrupting');
                  if (adShowing && video) {
                    video.muted = true;
                    video.playbackRate = 16;
                    if (isFinite(video.duration) && video.duration > 0) {
                      video.currentTime = Math.max(0, video.duration - 0.05);
                    }
                    var skip = document.querySelector('.ytp-skip-ad-button, .ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button__text');
                    if (skip) skip.click();
                  } else if (video) {
                    if (video.muted) video.muted = false;
                    if (video.playbackRate > 2) video.playbackRate = 1;
                  }
                } catch (e) {}
              }, 300);
            })();
            """.trimIndent(),
            null,
        )
    }

    private fun injectBackgroundPatch() {
        val playCall = if (desiredPlaying) "v.play().catch(function(){});" else ""
        webView?.evaluateJavascript(
            """
            (function() {
              try {
                Object.defineProperty(document, 'hidden', { get: function() { return false; }, configurable: true });
                Object.defineProperty(document, 'visibilityState', { get: function() { return 'visible'; }, configurable: true });
                window.addEventListener('visibilitychange', function(e) { e.stopImmediatePropagation(); }, true);
                document.addEventListener('visibilitychange', function(e) { e.stopImmediatePropagation(); }, true);
                window.addEventListener('pagehide', function(e) { e.stopImmediatePropagation(); }, true);
                window.addEventListener('blur', function(e) { e.stopImmediatePropagation(); }, true);
              } catch (_: Exception) {}
              var v = document.querySelector('video');
              if (v) {
                v.muted = false;
                $playCall
              }
            })();
            """.trimIndent(),
            null,
        )
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                desiredPlaying = false
                currentIsPlaying = false
                webView?.evaluateJavascript(
                    "var v=document.querySelector('video');if(v)v.pause();",
                    null,
                )
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_PLAY_PAUSE -> {
                dispatchMediaAction("toggle", null)
                return START_NOT_STICKY
            }
            ACTION_NEXT -> {
                dispatchMediaAction("next", null)
                return START_NOT_STICKY
            }
            ACTION_PREV -> {
                dispatchMediaAction("previous", null)
                return START_NOT_STICKY
            }
            ACTION_LIKE -> {
                dispatchMediaAction("like", null)
                return START_NOT_STICKY
            }
        }

        currentTitle = intent?.getStringExtra(EXTRA_TITLE) ?: currentTitle
        currentArtist = intent?.getStringExtra(EXTRA_ARTIST) ?: currentArtist
        val artwork = intent?.getStringExtra(EXTRA_ARTWORK)
        if (!artwork.isNullOrEmpty() && artwork != currentArtworkUrl) {
            currentArtworkUrl = artwork
            loadArtwork(artwork)
        }

        createChannel()
        ensureMediaSession()
        updateMediaSessionState()
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        val url = intent?.getStringExtra(EXTRA_URL)
        if (!url.isNullOrEmpty()) {
            desiredPlaying = true
            currentIsPlaying = true
            ensureWebView()
            webView?.loadUrl(url)
        }
        return START_NOT_STICKY
    }

    private fun applyPlaybackUpdate(
        title: String,
        artist: String,
        artworkUrl: String?,
        isPlaying: Boolean,
        positionMs: Long,
        durationMs: Long,
        isLiked: Boolean,
    ) {
        currentTitle = title
        currentArtist = artist
        currentIsPlaying = isPlaying
        desiredPlaying = isPlaying
        currentPositionMs = positionMs
        currentDurationMs = durationMs
        currentIsLiked = isLiked
        if (!artworkUrl.isNullOrEmpty() && artworkUrl != currentArtworkUrl) {
            currentArtworkUrl = artworkUrl
            loadArtwork(artworkUrl)
        }
        updateMediaSessionState()
        val manager = getSystemService(NotificationManager::class.java)
        manager.notify(NOTIFICATION_ID, buildNotification())
    }

    private fun loadArtwork(urlString: String) {
        artExecutor.execute {
            try {
                val conn = URL(urlString).openConnection() as HttpURLConnection
                conn.connectTimeout = 5000
                conn.readTimeout = 5000
                conn.inputStream.use { stream ->
                    val bmp = BitmapFactory.decodeStream(stream)
                    if (bmp != null) {
                        mainHandler.post {
                            if (currentArtworkUrl == urlString) {
                                currentBitmap = bmp
                                updateMediaSessionState()
                                val manager = getSystemService(NotificationManager::class.java)
                                manager.notify(NOTIFICATION_ID, buildNotification())
                            }
                        }
                    }
                }
            } catch (_: Exception) {}
        }
    }

    private fun updateMediaSessionState() {
        val session = mediaSession ?: return
        val actions = PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or
            PlaybackState.ACTION_SEEK_TO or
            PlaybackState.ACTION_SKIP_TO_PREVIOUS or
            PlaybackState.ACTION_SKIP_TO_NEXT

        val state = PlaybackState.Builder()
            .setActions(actions)
            .setState(
                if (currentIsPlaying) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                currentPositionMs,
                if (currentIsPlaying) 1.0f else 0.0f,
            )
            .build()
        session.setPlaybackState(state)

        val metaBuilder = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, currentTitle)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, currentArtist)
            .putLong(MediaMetadata.METADATA_KEY_DURATION, currentDurationMs)
        currentBitmap?.let {
            metaBuilder.putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, it)
        }
        session.setMetadata(metaBuilder.build())
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        desiredPlaying = false
        currentIsPlaying = false
        webView?.evaluateJavascript(
            "var v=document.querySelector('video');if(v)v.pause();",
            null,
        )
        dispatchMediaAction("pause", null)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        mediaSession?.release()
        mediaSession = null
        webView?.destroy()
        webView = null
        if (instance === this) {
            instance = null
        }
        super.onDestroy()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Youtify Background Playback",
                NotificationManager.IMPORTANCE_LOW,
            )
            manager.createNotificationChannel(channel)
        }
    }

    private fun serviceActionIntent(action: String, requestCode: Int): PendingIntent {
        val intent = Intent(this, MediaKeepAliveService::class.java).apply {
            this.action = action
        }
        return PendingIntent.getService(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun buildNotification(): Notification {
        val openIntent = packageManager.getLaunchIntentForPackage(packageName)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val prevAction = Notification.Action.Builder(
            android.R.drawable.ic_media_previous,
            "Previous",
            serviceActionIntent(ACTION_PREV, 101),
        ).build()

        val playPauseAction = Notification.Action.Builder(
            if (currentIsPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
            if (currentIsPlaying) "Pause" else "Play",
            serviceActionIntent(ACTION_PLAY_PAUSE, 102),
        ).build()

        val nextAction = Notification.Action.Builder(
            android.R.drawable.ic_media_next,
            "Next",
            serviceActionIntent(ACTION_NEXT, 103),
        ).build()

        val likeAction = Notification.Action.Builder(
            if (currentIsLiked) R.drawable.ic_heart_filled else R.drawable.ic_heart_outline,
            if (currentIsLiked) "Unlike" else "Like",
            serviceActionIntent(ACTION_LIKE, 104),
        ).build()

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val style = Notification.MediaStyle()
            .setShowActionsInCompactView(0, 1, 2)
        mediaSession?.sessionToken?.let { style.setMediaSession(it) }

        builder
            .setContentTitle(currentTitle)
            .setContentText(currentArtist)
            .setSmallIcon(R.drawable.ic_stat_youtify)
            .setContentIntent(pendingIntent)
            .setOngoing(currentIsPlaying)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(prevAction)
            .addAction(playPauseAction)
            .addAction(nextAction)
            .addAction(likeAction)
            .setStyle(style)

        currentBitmap?.let { builder.setLargeIcon(it) }
        return builder.build()
    }
}
