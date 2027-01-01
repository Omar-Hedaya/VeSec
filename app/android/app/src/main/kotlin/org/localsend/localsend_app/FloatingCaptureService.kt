package org.localsend.localsend_app

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.MediaRecorder
import android.media.MediaScannerConnection
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.Settings
import android.util.DisplayMetrics
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import java.io.File
import java.io.FileOutputStream
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

class FloatingCaptureService : Service() {
    companion object {
        const val ACTION_START_BUBBLE = "com.vesec.app.CAPTURE_START_BUBBLE"
        const val ACTION_STOP_SERVICE = "com.vesec.app.CAPTURE_STOP_SERVICE"
        const val ACTION_STOP_RECORDING = "com.vesec.app.CAPTURE_STOP_RECORDING"
        const val ACTION_TOGGLE_PAUSE_RECORDING = "com.vesec.app.CAPTURE_TOGGLE_PAUSE_RECORDING"
        const val ACTION_SET_PROJECTION = "com.vesec.app.CAPTURE_SET_PROJECTION"
        const val EXTRA_RESULT_CODE = "result_code"
        const val EXTRA_PROJECTION_DATA = "projection_data"
        const val EXTRA_PENDING_ACTION = "pending_action"

        const val PENDING_NONE = ""
        const val PENDING_SCREENSHOT = "screenshot"
        const val PENDING_PARTIAL_SCREENSHOT = "partial_screenshot"
        const val PENDING_RECORD = "record"

        private const val TAG = "FloatingCaptureService"
        private const val CHANNEL_ID = "vesec_floating_capture"
        private const val NOTIFICATION_ID = 4205
        private const val PREFS_NAME = "vesec_capture_prefs"
        private const val PREF_AUDIO_SOURCE = "audio_source" // none | mic | internal | both
        private const val PREF_RESOLUTION = "resolution" // 720p | 1080p | 2k | native
        private const val PREF_ORIENTATION = "orientation" // auto | portrait | landscape
        private const val PREF_FPS = "fps" // 30 | 60
        private const val PREF_BITRATE_QUALITY = "bitrate_quality" // normal | high
        private const val PREF_COUNTDOWN = "countdown_3s" // boolean
        private const val PREF_STEALTH = "stealth_controls" // off | secure | notification (default: notification)
        const val EXTRA_REQUEST_AUDIO_PERMISSION = "com.vesec.app.REQUEST_AUDIO_PERMISSION"

        @Volatile
        var captureListener: ((path: String, type: String) -> Unit)? = null

        @Volatile
        var isRunning: Boolean = false
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val prefs by lazy { getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE) }

    private var windowManager: WindowManager? = null
    private var bubbleView: TextView? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var menuView: LinearLayout? = null
    private var menuParams: WindowManager.LayoutParams? = null
    private var recordMenuButton: TextView? = null
    private var menuExpanded = false

    // Floating recording indicator pill with Pause/Resume and Stop buttons
    private var recordingBarView: LinearLayout? = null
    private var recordingBarParams: WindowManager.LayoutParams? = null
    private var recordingStatusLabel: TextView? = null
    private var recordingTimerLabel: TextView? = null
    private var recordingPauseButton: TextView? = null
    private var isRecordingBarCollapsed = false
    private var recordingElapsedSeconds = 0
    private val recordingTimerRunnable = object : Runnable {
        override fun run() {
            if (!isRecording) return
            if (!isRecordingPaused) {
                recordingElapsedSeconds++
                updateRecordingTimerUI()
            }
            mainHandler.postDelayed(this, 1000L)
        }
    }

    // Settings dialog overlay & countdown overlay & crop overlay & drag-to-dismiss zone
    private var settingsOverlayView: View? = null
    private var countdownOverlayView: TextView? = null
    private var cropOverlayView: View? = null
    private var cropBitmap: Bitmap? = null
    private var isCountingDown = false
    private var dismissZoneView: TextView? = null
    private var isOverDismissZone = false

    // Cached MediaProjection session reused for the entire bubble lifetime
    private var mediaProjection: MediaProjection? = null
    private var projectionCallback: MediaProjection.Callback? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private var mediaRecorder: MediaRecorder? = null
    private var screenMuxer: ScreenRecordMuxer? = null
    private var recordingOutputPath: String? = null
    private var recordingMediaStoreUri: Uri? = null
    private var recordingPfd: ParcelFileDescriptor? = null
    private var recordingIsTempCache: Boolean = false
    private var isRecording = false
    private var isRecordingPaused = false
    private var isCapturingScreenshot = false
    private var isForegroundPromoted = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        ensureNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP_SERVICE -> {
                stopSelf()
                return START_NOT_STICKY
            }

            ACTION_STOP_RECORDING -> {
                if (isRecording) {
                    stopScreenRecording(emitResult = true)
                }
                return START_NOT_STICKY
            }

            ACTION_TOGGLE_PAUSE_RECORDING -> {
                togglePauseScreenRecording()
                return START_NOT_STICKY
            }

            ACTION_SET_PROJECTION -> {
                val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, Activity.RESULT_CANCELED)
                val data = getIntentExtraCompat(intent, EXTRA_PROJECTION_DATA)
                val pending = intent.getStringExtra(EXTRA_PENDING_ACTION) ?: PENDING_NONE
                if (resultCode == Activity.RESULT_OK && data != null) {
                    if (!promoteForegroundForMediaProjection()) {
                        return START_NOT_STICKY
                    }
                    initMediaProjection(resultCode, data)
                    if (mediaProjection != null) {
                        when (pending) {
                            PENDING_SCREENSHOT -> mainHandler.postDelayed({ captureScreenshot(partial = false) }, 400L)
                            PENDING_PARTIAL_SCREENSHOT -> mainHandler.postDelayed({ captureScreenshot(partial = true) }, 400L)
                            PENDING_RECORD -> mainHandler.postDelayed({ startScreenRecordingWithOptionalCountdown() }, 400L)
                        }
                    }
                }
            }

            else -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                showBubbleOverlay()
            }
        }
        return START_NOT_STICKY
    }

    @Suppress("DEPRECATION")
    private fun getIntentExtraCompat(intent: Intent, key: String): Intent? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(key, Intent::class.java)
        } else {
            intent.getParcelableExtra(key)
        }
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "VeSec Screen Capture",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Active while VeSec screenshot or screen recording is running"
                enableVibration(false)
            }
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(text: String): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val openPending = PendingIntent.getActivity(this, 20, openIntent, piFlags)

        val closeIntent = Intent(this, FloatingCaptureService::class.java).apply {
            action = ACTION_STOP_SERVICE
        }
        val closePending = PendingIntent.getService(this, 21, closeIntent, piFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }
        builder
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle("VeSec Capture")
            .setContentText(text)
            .setOngoing(true)
            .setContentIntent(openPending)

        if (isRecording && !isRecordingPaused) {
            builder
                .setShowWhen(true)
                .setUsesChronometer(true)
                .setWhen(System.currentTimeMillis() - recordingElapsedSeconds * 1000L)
        }

        if (isRecording) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                val pauseIntent = Intent(this, FloatingCaptureService::class.java).apply {
                    action = ACTION_TOGGLE_PAUSE_RECORDING
                }
                val pausePending = PendingIntent.getService(this, 23, pauseIntent, piFlags)
                val pauseLabel = if (isRecordingPaused) "Resume" else "Pause"
                builder.addAction(
                    Notification.Action.Builder(null, pauseLabel, pausePending).build(),
                )
            }
            val stopRecIntent = Intent(this, FloatingCaptureService::class.java).apply {
                action = ACTION_STOP_RECORDING
            }
            val stopRecPending = PendingIntent.getService(this, 22, stopRecIntent, piFlags)
            builder.addAction(
                Notification.Action.Builder(null, "Stop", stopRecPending).build(),
            )
        }
        builder.addAction(
            Notification.Action.Builder(null, "Close Bubble", closePending).build(),
        )
        return builder.build()
    }

    private fun notificationStatusText(): String {
        return when {
            isRecording && isRecordingPaused -> "Recording paused"
            isRecording -> "Recording screen..."
            else -> "Screen capture active"
        }
    }

    private fun updateNotification() {
        if (!isForegroundPromoted) return
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIFICATION_ID, buildNotification(notificationStatusText()))
        } catch (e: Exception) {
            Log.w(TAG, "Failed to update capture notification", e)
        }
    }

    private fun promoteForegroundForMediaProjection(includeMicrophone: Boolean = false): Boolean {
        val notification = buildNotification(notificationStatusText())
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val baseType = ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
                val wantsMicType = includeMicrophone &&
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
                    hasRecordAudioPermission()
                val fgType = if (wantsMicType) {
                    baseType or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                } else {
                    baseType
                }
                try {
                    startForeground(NOTIFICATION_ID, notification, fgType)
                } catch (e: Exception) {
                    if (wantsMicType) {
                        Log.w(TAG, "Microphone FGS type rejected, falling back to mediaProjection only", e)
                        startForeground(NOTIFICATION_ID, notification, baseType)
                    } else {
                        throw e
                    }
                }
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            isForegroundPromoted = true
            true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to promote foreground service for mediaProjection", e)
            Toast.makeText(
                this,
                "Capture service failed: ${e.javaClass.simpleName}: ${e.message ?: "unknown"}",
                Toast.LENGTH_LONG,
            ).show()
            false
        }
    }

    private fun initMediaProjection(resultCode: Int, data: Intent) {
        releaseProjection()
        try {
            val mgr = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val projection = mgr.getMediaProjection(resultCode, data) ?: run {
                Log.e(TAG, "getMediaProjection returned null")
                Toast.makeText(this, "Screen capture permission denied", Toast.LENGTH_SHORT).show()
                return
            }
            val callback = object : MediaProjection.Callback() {
                override fun onStop() {
                    mainHandler.post {
                        if (isRecording) {
                            stopScreenRecording(emitResult = true)
                        }
                        releaseCaptureObjects()
                        mediaProjection = null
                    }
                }
            }
            projection.registerCallback(callback, mainHandler)
            projectionCallback = callback
            mediaProjection = projection
        } catch (e: Exception) {
            Log.e(TAG, "Failed to initialize MediaProjection", e)
            Toast.makeText(
                this,
                "Capture init failed: ${e.javaClass.simpleName}: ${e.message ?: "unknown"}",
                Toast.LENGTH_LONG,
            ).show()
            mediaProjection = null
        }
    }

    private fun dp(value: Int): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            resources.displayMetrics,
        ).toInt()
    }

    private fun overlayLayoutType(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
    }

    private fun stealthMode(): String = prefs.getString(PREF_STEALTH, "notification") ?: "notification"

    /** FLAG_SECURE only while recording in "secure" mode; never set permanently so normal screenshots keep working. */
    private fun secureFlag(): Int =
        if (isRecording && stealthMode() == "secure") WindowManager.LayoutParams.FLAG_SECURE else 0

    /**
     * Applies/removes FLAG_SECURE on the already-attached overlay windows. MediaProjection captures
     * (non-secure VirtualDisplay) omit or black-out secure layers, so controls stay visible on the
     * device but are not recorded. Always called with `false` when recording stops to restore normal flags.
     */
    private fun applyStealthFlags(recording: Boolean) {
        val wm = windowManager ?: return
        val secure = recording && stealthMode() == "secure"
        listOf(bubbleView to bubbleParams, menuView to menuParams, recordingBarView to recordingBarParams).forEach { (view, lp) ->
            if (view == null || lp == null) return@forEach
            val has = (lp.flags and WindowManager.LayoutParams.FLAG_SECURE) != 0
            if (has == secure) return@forEach
            lp.flags = if (secure) lp.flags or WindowManager.LayoutParams.FLAG_SECURE else lp.flags and WindowManager.LayoutParams.FLAG_SECURE.inv()
            try {
                wm.updateViewLayout(view, lp)
            } catch (_: Exception) {
            }
        }
    }

    /** "Notification-only" mode: no overlay at all while recording; timer + Pause/Stop live in the notification. */
    private fun isNotificationOnlyRecording(): Boolean = isRecording && stealthMode() == "notification"

    private fun beginNotificationOnlyRecordingUi() {
        recordingElapsedSeconds = 0
        mainHandler.removeCallbacks(recordingTimerRunnable)
        mainHandler.postDelayed(recordingTimerRunnable, 1000L)
        hideMenu()
        setFloatingControlsVisible(false)
    }

    private fun setFloatingControlsVisible(visible: Boolean) {
        if (visible && isNotificationOnlyRecording()) {
            bubbleView?.alpha = 0f
            bubbleView?.visibility = View.GONE
            recordingBarView?.visibility = View.GONE
            return
        }
        if (visible) {
            bubbleView?.alpha = if (isRecording && isRecordingBarCollapsed) 0.45f else 1.0f
            bubbleView?.visibility = View.VISIBLE
            recordingBarView?.visibility = if (isRecording && !isRecordingBarCollapsed) View.VISIBLE else View.GONE
        } else {
            bubbleView?.alpha = 0f
            bubbleView?.visibility = View.GONE
            recordingBarView?.visibility = View.GONE
        }
    }

    private fun showDismissZone() {
        val wm = windowManager ?: return
        if (dismissZoneView != null) return
        val size = dp(64)
        val target = TextView(this).apply {
            text = "✕"
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
            typeface = Typeface.DEFAULT_BOLD
            alpha = 0f
            scaleX = 0.7f
            scaleY = 0.7f
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#CC1A1D24"))
                setStroke(dp(2), Color.parseColor("#99FFFFFF"))
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                elevation = dp(10).toFloat()
            }
        }
        val params = WindowManager.LayoutParams(
            size,
            size,
            overlayLayoutType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            y = dp(42)
        }
        dismissZoneView = target
        isOverDismissZone = false
        try {
            wm.addView(target, params)
            target.animate().alpha(1f).scaleX(1f).scaleY(1f).setDuration(150L).start()
        } catch (_: Exception) {
            dismissZoneView = null
        }
    }

    private fun updateDismissZoneHighlight(rawX: Float, rawY: Float) {
        val dm = getScreenMetrics()
        val targetCenterX = dm.widthPixels / 2f
        val targetCenterY = dm.heightPixels - dp(42 + 32).toFloat()
        val dx = rawX - targetCenterX
        val dy = rawY - targetCenterY
        val hit = (dx * dx + dy * dy) <= (dp(76) * dp(76)).toFloat()
        if (hit != isOverDismissZone) {
            isOverDismissZone = hit
            dismissZoneView?.apply {
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(Color.parseColor(if (hit) "#E6D32F2F" else "#CC1A1D24"))
                    setStroke(dp(2), Color.parseColor(if (hit) "#FFFF8A80" else "#99FFFFFF"))
                }
                animate().scaleX(if (hit) 1.2f else 1f).scaleY(if (hit) 1.2f else 1f).setDuration(120L).start()
            }
        }
    }

    private fun hideDismissZone() {
        val wm = windowManager
        val view = dismissZoneView
        dismissZoneView = null
        isOverDismissZone = false
        if (wm != null && view != null) {
            try {
                wm.removeView(view)
            } catch (_: Exception) {
            }
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun showBubbleOverlay() {
        if (bubbleView != null) return
        val wm = windowManager ?: return

        val size = dp(48)
        val params = WindowManager.LayoutParams(
            size,
            size,
            overlayLayoutType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dp(16)
            y = dp(180)
        }

        val bubble = TextView(this).apply {
            text = "V"
            gravity = Gravity.CENTER
            setTextColor(Color.parseColor("#00E5FF"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 19f)
            typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#E60A0E14"))
                setStroke(dp(2), Color.parseColor("#00E5FF"))
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                elevation = dp(8).toFloat()
            }
        }

        var initialX = 0
        var initialY = 0
        var touchX = 0f
        var touchY = 0f
        var moved = false

        bubble.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialX = params.x
                    initialY = params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    moved = false
                    true
                }

                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - touchX).toInt()
                    val dy = (event.rawY - touchY).toInt()
                    if (!moved && (abs(dx) > 10 || abs(dy) > 10)) {
                        moved = true
                        showDismissZone()
                    }
                    params.x = (initialX + dx).coerceAtLeast(0)
                    params.y = (initialY + dy).coerceAtLeast(0)
                    try {
                        wm.updateViewLayout(bubble, params)
                        if (menuExpanded) {
                            updateMenuPosition()
                        }
                        if (recordingBarView != null) {
                            updateRecordingBarPosition()
                        }
                    } catch (_: Exception) {
                    }
                    if (moved) {
                        updateDismissZoneHighlight(event.rawX, event.rawY)
                    }
                    true
                }

                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    val shouldDismiss = moved && isOverDismissZone
                    hideDismissZone()
                    if (shouldDismiss) {
                        stopSelf()
                    } else if (!moved && event.action == MotionEvent.ACTION_UP) {
                        if (isRecording && isRecordingBarCollapsed) {
                            setRecordingBarCollapsed(false)
                        } else {
                            toggleMenu()
                        }
                    }
                    true
                }

                else -> false
            }
        }

        bubbleParams = params
        bubbleView = bubble
        try {
            wm.addView(bubble, params)
        } catch (_: Exception) {
            bubbleView = null
        }
    }

    private fun toggleMenu() {
        if (menuExpanded) {
            hideMenu()
        } else {
            showMenu()
        }
    }

    private fun makeMenuActionButton(label: String, textColor: Int = Color.WHITE, onClick: () -> Unit): TextView {
        return TextView(this).apply {
            text = label
            setTextColor(textColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
            setPadding(dp(16), dp(12), dp(16), dp(12))
            minWidth = dp(168)
            isClickable = true
            isFocusable = false
            var fired = false
            setOnClickListener {
                if (!fired) {
                    fired = true
                    onClick()
                }
            }
        }
    }

    private fun requestScreenshotAction(partial: Boolean) {
        val pendingAction = if (partial) PENDING_PARTIAL_SCREENSHOT else PENDING_SCREENSHOT
        val a11y = if (!partial && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            VeSecScreenshotAccessibilityService.instance
        } else {
            null
        }
        if (a11y != null) {
            setFloatingControlsVisible(false)
            mainHandler.postDelayed({
                a11y.takeInstantScreenshot { path, error ->
                    setFloatingControlsVisible(true)
                    if (path != null) {
                        notifyCaptureResult(path, "image")
                        bringAppToFront()
                    } else {
                        Log.w(TAG, "Accessibility screenshot failed ($error), falling back to MediaProjection")
                        if (mediaProjection == null) {
                            MainActivity.requestMediaProjection(this, pendingAction)
                        } else {
                            captureScreenshot(partial = partial)
                        }
                    }
                }
            }, 140L)
        } else if (mediaProjection == null) {
            // Prompt only once per bubble session; reuse cached MediaProjection afterwards.
            MainActivity.requestMediaProjection(this, pendingAction)
        } else {
            captureScreenshot(partial = partial)
        }
    }

    private fun showMenu() {
        val wm = windowManager ?: return
        if (menuView != null) hideMenu()

        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply {
                cornerRadius = dp(14).toFloat()
                setColor(Color.parseColor("#F010151E"))
                setStroke(dp(1), Color.parseColor("#44FFFFFF"))
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                elevation = dp(10).toFloat()
            }
        }

        val shotBtn = makeMenuActionButton("Full Screenshot") {
            hideMenu()
            requestScreenshotAction(partial = false)
        }
        val partialShotBtn = makeMenuActionButton("Partial Screenshot", Color.parseColor("#00E5FF")) {
            hideMenu()
            requestScreenshotAction(partial = true)
        }
        val recBtn = makeMenuActionButton(
            if (isRecording) "Stop Recording" else "Record Screen",
            if (isRecording) Color.parseColor("#FF5252") else Color.WHITE,
        ) {
            hideMenu()
            if (isRecording) {
                stopScreenRecording(emitResult = true)
            } else if (mediaProjection == null) {
                MainActivity.requestMediaProjection(this, PENDING_RECORD)
            } else {
                startScreenRecordingWithOptionalCountdown()
            }
        }
        recordMenuButton = recBtn

        val recSettingsBtn = makeMenuActionButton("Record Settings", Color.parseColor("#CFD8DC")) {
            hideMenu()
            showRecordingSettingsOverlay()
        }
        val openBtn = makeMenuActionButton("Open VeSec") {
            hideMenu()
            bringAppToFront()
        }
        val closeBtn = makeMenuActionButton("Close Bubble", Color.parseColor("#B0BEC5")) {
            stopSelf()
        }

        container.addView(shotBtn)
        container.addView(partialShotBtn)
        container.addView(recBtn)
        container.addView(recSettingsBtn)
        container.addView(openBtn)
        container.addView(closeBtn)

        val bParams = bubbleParams
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayLayoutType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or secureFlag(),
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = (bParams?.x ?: dp(16)) + dp(56)
            y = bParams?.y ?: dp(180)
        }

        menuView = container
        menuParams = params
        menuExpanded = true
        try {
            wm.addView(container, params)
        } catch (_: Exception) {
            menuView = null
            menuExpanded = false
        }
    }

    private fun updateMenuPosition() {
        val wm = windowManager ?: return
        val mView = menuView ?: return
        val mParams = menuParams ?: return
        val bParams = bubbleParams ?: return
        mParams.x = bParams.x + dp(56)
        mParams.y = bParams.y
        try {
            wm.updateViewLayout(mView, mParams)
        } catch (_: Exception) {
        }
    }

    private fun hideMenu() {
        val wm = windowManager
        val view = menuView
        if (wm != null && view != null) {
            try {
                wm.removeView(view)
            } catch (_: Exception) {
            }
        }
        menuView = null
        menuParams = null
        recordMenuButton = null
        menuExpanded = false
    }

    // -------------------------------------------------------------------------
    // Floating red recording indicator bar (Timer + Pause/Resume + Stop + Collapse)
    // -------------------------------------------------------------------------
    private fun formatElapsed(seconds: Int): String {
        val m = seconds / 60
        val s = seconds % 60
        return String.format("%02d:%02d", m, s)
    }

    private fun updateRecordingTimerUI() {
        recordingTimerLabel?.text = formatElapsed(recordingElapsedSeconds)
    }

    private fun setRecordingBarCollapsed(collapsed: Boolean) {
        isRecordingBarCollapsed = collapsed
        val bar = recordingBarView
        val bubble = bubbleView
        if (collapsed) {
            bubble?.animate()?.alpha(0.45f)?.setDuration(180L)?.start()
            if (bar != null) {
                bar.animate()
                    .alpha(0f)
                    .translationX(-dp(16).toFloat())
                    .setDuration(180L)
                    .withEndAction {
                        if (isRecordingBarCollapsed) {
                            bar.visibility = View.GONE
                        }
                    }
                    .start()
            }
        } else {
            bubble?.animate()?.alpha(1.0f)?.setDuration(180L)?.start()
            if (bar != null) {
                bar.visibility = View.VISIBLE
                bar.alpha = 0f
                bar.translationX = -dp(16).toFloat()
                bar.animate()
                    .alpha(1f)
                    .translationX(0f)
                    .setDuration(180L)
                    .start()
            }
        }
    }

    private fun showRecordingBar() {
        val wm = windowManager ?: return
        if (recordingBarView != null) {
            setRecordingBarCollapsed(false)
            updateRecordingBarUI()
            return
        }

        isRecordingBarCollapsed = false
        recordingElapsedSeconds = 0
        mainHandler.removeCallbacks(recordingTimerRunnable)
        mainHandler.postDelayed(recordingTimerRunnable, 1000L)

        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(6), dp(6), dp(6))
            background = GradientDrawable().apply {
                cornerRadius = dp(20).toFloat()
                setColor(Color.parseColor("#E61A0E12"))
                setStroke(dp(1), Color.parseColor("#FF5252"))
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                elevation = dp(9).toFloat()
            }
        }

        val status = TextView(this).apply {
            text = "● REC"
            setTextColor(Color.parseColor("#FF5252"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(0, 0, dp(6), 0)
        }
        recordingStatusLabel = status
        bar.addView(status)

        val timerTv = TextView(this).apply {
            text = formatElapsed(0)
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            typeface = Typeface.MONOSPACE
            setPadding(0, 0, dp(8), 0)
        }
        recordingTimerLabel = timerTv
        bar.addView(timerTv)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            val pauseBtn = TextView(this).apply {
                text = "Pause"
                setTextColor(Color.WHITE)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
                typeface = Typeface.DEFAULT_BOLD
                isClickable = true
                isFocusable = false
                setPadding(dp(10), dp(4), dp(10), dp(4))
                background = GradientDrawable().apply {
                    cornerRadius = dp(12).toFloat()
                    setColor(Color.parseColor("#33FFFFFF"))
                }
                setOnClickListener { togglePauseScreenRecording() }
            }
            recordingPauseButton = pauseBtn
            bar.addView(pauseBtn)
        }

        val spacer = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(6), 1)
        }
        bar.addView(spacer)

        val stopBtn = TextView(this).apply {
            text = "Stop"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
            typeface = Typeface.DEFAULT_BOLD
            isClickable = true
            isFocusable = false
            setPadding(dp(10), dp(4), dp(10), dp(4))
            background = GradientDrawable().apply {
                cornerRadius = dp(12).toFloat()
                setColor(Color.parseColor("#D32F2F"))
            }
            setOnClickListener { stopScreenRecording(emitResult = true) }
        }
        bar.addView(stopBtn)

        val collapseBtn = TextView(this).apply {
            text = "<"
            setTextColor(Color.parseColor("#CFD8DC"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = Typeface.DEFAULT_BOLD
            isClickable = true
            isFocusable = false
            setPadding(dp(9), dp(3), dp(7), dp(3))
            setOnClickListener { setRecordingBarCollapsed(true) }
        }
        bar.addView(collapseBtn)

        val bParams = bubbleParams
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayLayoutType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or secureFlag(),
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = (bParams?.x ?: dp(16)) + dp(56)
            y = bParams?.y ?: dp(180)
        }

        recordingBarView = bar
        recordingBarParams = params
        bubbleView?.alpha = 1.0f
        try {
            wm.addView(bar, params)
        } catch (_: Exception) {
            recordingBarView = null
            recordingBarParams = null
        }
    }

    private fun updateRecordingBarPosition() {
        val wm = windowManager ?: return
        val bar = recordingBarView ?: return
        val barParams = recordingBarParams ?: return
        val bParams = bubbleParams ?: return
        barParams.x = bParams.x + dp(56)
        barParams.y = bParams.y
        try {
            wm.updateViewLayout(bar, barParams)
        } catch (_: Exception) {
        }
    }

    private fun updateRecordingBarUI() {
        recordingStatusLabel?.apply {
            text = if (isRecordingPaused) "❚❚ PAUSED" else "● REC"
            setTextColor(if (isRecordingPaused) Color.parseColor("#FFD54F") else Color.parseColor("#FF5252"))
        }
        recordingPauseButton?.text = if (isRecordingPaused) "Resume" else "Pause"
        updateRecordingTimerUI()
    }

    private fun hideRecordingBar() {
        mainHandler.removeCallbacks(recordingTimerRunnable)
        isRecordingBarCollapsed = false
        recordingElapsedSeconds = 0
        bubbleView?.alpha = 1.0f
        val wm = windowManager
        val bar = recordingBarView
        if (wm != null && bar != null) {
            try {
                wm.removeView(bar)
            } catch (_: Exception) {
            }
        }
        recordingBarView = null
        recordingBarParams = null
        recordingStatusLabel = null
        recordingTimerLabel = null
        recordingPauseButton = null
    }

    // -------------------------------------------------------------------------
    // Quick Recording Settings Overlay (Audio / Resolution / 3s Countdown)
    // -------------------------------------------------------------------------
    private fun showRecordingSettingsOverlay() {
        val wm = windowManager ?: return
        hideRecordingSettingsOverlay()

        var audio = prefs.getString(PREF_AUDIO_SOURCE, "none") ?: "none"
        var resolution = prefs.getString(PREF_RESOLUTION, "1080p") ?: "1080p"
        var recordingOrientation = prefs.getString(PREF_ORIENTATION, "auto") ?: "auto"
        var fps = prefs.getInt(PREF_FPS, 30)
        var bitrateQuality = prefs.getString(PREF_BITRATE_QUALITY, "normal") ?: "normal"
        var countdown = prefs.getBoolean(PREF_COUNTDOWN, true)
        var stealth = prefs.getString(PREF_STEALTH, "notification") ?: "notification"

        val backdrop = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#99000000"))
            setOnClickListener { hideRecordingSettingsOverlay() }
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(16), dp(18), dp(14))
            background = GradientDrawable().apply {
                cornerRadius = dp(18).toFloat()
                setColor(Color.parseColor("#F510151E"))
                setStroke(dp(1), Color.parseColor("#4400E5FF"))
            }
            setOnClickListener {} // Consume taps inside card
        }

        val title = TextView(this).apply {
            text = "إعدادات التسجيل"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(0, 0, 0, dp(12))
        }
        card.addView(title)

        fun makeOptionPill(label: String, selected: Boolean, onTap: () -> Unit): TextView {
            return TextView(this).apply {
                text = label
                setTextColor(if (selected) Color.BLACK else Color.WHITE)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                typeface = if (selected) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                setPadding(dp(12), dp(7), dp(12), dp(7))
                background = GradientDrawable().apply {
                    cornerRadius = dp(12).toFloat()
                    setColor(if (selected) Color.parseColor("#00E5FF") else Color.parseColor("#22FFFFFF"))
                }
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { rightMargin = dp(8) }
                setOnClickListener { onTap() }
            }
        }

        fun makeSectionLabel(textStr: String): TextView = TextView(this).apply {
            text = textStr
            setTextColor(Color.parseColor("#B0BEC5"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            setPadding(0, 0, 0, dp(6))
        }

        fun makeScrollRow(build: (LinearLayout) -> Unit): HorizontalScrollView {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
            }
            build(row)
            return HorizontalScrollView(this).apply {
                isHorizontalScrollBarEnabled = false
                setPadding(0, 0, 0, dp(12))
                addView(row)
            }
        }

        val contentHolder = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val scrollWrapper = ScrollView(this).apply {
            addView(contentHolder)
        }
        card.addView(
            scrollWrapper,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
                1f,
            ),
        )

        lateinit var rebuildOptions: () -> Unit
        rebuildOptions = {
            contentHolder.removeAllViews()

            contentHolder.addView(makeSectionLabel("مصدر الصوت"))
            contentHolder.addView(
                makeScrollRow { row ->
                    row.addView(makeOptionPill("بدون صوت", audio == "none") { audio = "none"; rebuildOptions() })
                    row.addView(makeOptionPill("مايك", audio == "mic") { audio = "mic"; rebuildOptions() })
                    row.addView(makeOptionPill("صوت داخلي", audio == "internal") { audio = "internal"; rebuildOptions() })
                    row.addView(makeOptionPill("صوت داخلي + مايك", audio == "both") { audio = "both"; rebuildOptions() })
                },
            )

            contentHolder.addView(makeSectionLabel("الدقة"))
            contentHolder.addView(
                makeScrollRow { row ->
                    row.addView(makeOptionPill("720p", resolution == "720p") { resolution = "720p"; rebuildOptions() })
                    row.addView(makeOptionPill("1080p", resolution == "1080p") { resolution = "1080p"; rebuildOptions() })
                    row.addView(makeOptionPill("2K (1440p)", resolution == "2k") { resolution = "2k"; rebuildOptions() })
                    row.addView(makeOptionPill("أصلي", resolution == "native") { resolution = "native"; rebuildOptions() })
                },
            )

            contentHolder.addView(makeSectionLabel("اتجاه التسجيل"))
            contentHolder.addView(
                makeScrollRow { row ->
                    row.addView(makeOptionPill("تلقائي", recordingOrientation == "auto") { recordingOrientation = "auto"; rebuildOptions() })
                    row.addView(makeOptionPill("بالطول", recordingOrientation == "portrait") { recordingOrientation = "portrait"; rebuildOptions() })
                    row.addView(makeOptionPill("بالعرض", recordingOrientation == "landscape") { recordingOrientation = "landscape"; rebuildOptions() })
                },
            )

            contentHolder.addView(makeSectionLabel("معدل الإطارات (FPS)"))
            contentHolder.addView(
                makeScrollRow { row ->
                    row.addView(makeOptionPill("30 fps", fps == 30) { fps = 30; rebuildOptions() })
                    row.addView(makeOptionPill("60 fps", fps == 60) { fps = 60; rebuildOptions() })
                },
            )

            contentHolder.addView(makeSectionLabel("جودة الفيديو (Bitrate)"))
            contentHolder.addView(
                makeScrollRow { row ->
                    row.addView(makeOptionPill("عادي", bitrateQuality == "normal") { bitrateQuality = "normal"; rebuildOptions() })
                    row.addView(makeOptionPill("عالي", bitrateQuality == "high") { bitrateQuality = "high"; rebuildOptions() })
                },
            )

            contentHolder.addView(makeSectionLabel("إخفاء أزرار التحكم من الفيديو"))
            contentHolder.addView(
                makeScrollRow { row ->
                    row.addView(makeOptionPill("ظاهرة", stealth == "off") { stealth = "off"; rebuildOptions() })
                    row.addView(makeOptionPill("مخفية (FLAG_SECURE)", stealth == "secure") { stealth = "secure"; rebuildOptions() })
                    row.addView(makeOptionPill("الإشعار فقط", stealth == "notification") { stealth = "notification"; rebuildOptions() })
                },
            )

            contentHolder.addView(makeSectionLabel("العد التنازلي قبل التسجيل"))
            contentHolder.addView(
                makeScrollRow { row ->
                    row.addView(makeOptionPill("3 ثوانٍ", countdown) { countdown = true; rebuildOptions() })
                    row.addView(makeOptionPill("بدون", !countdown) { countdown = false; rebuildOptions() })
                },
            )

            val ignoringBattery = isIgnoringBatteryOptimizations()
            val batteryBtn = TextView(this).apply {
                text = if (ignoringBattery) "✓ مستثنى من توفير البطارية" else "استثناء من توفير البطارية"
                setTextColor(if (ignoringBattery) Color.parseColor("#81C784") else Color.parseColor("#FFD54F"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                setPadding(dp(12), dp(8), dp(12), dp(8))
                gravity = Gravity.CENTER
                background = GradientDrawable().apply {
                    cornerRadius = dp(10).toFloat()
                    setColor(Color.parseColor("#18FFFFFF"))
                    setStroke(
                        dp(1),
                        if (ignoringBattery) Color.parseColor("#4481C784") else Color.parseColor("#44FFD54F"),
                    )
                }
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { bottomMargin = dp(8) }
                setOnClickListener {
                    openBatteryOptimizationSettings()
                }
            }
            contentHolder.addView(batteryBtn)
        }
        rebuildOptions()

        val actionsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
            setPadding(0, dp(4), 0, 0)
        }
        val cancelBtn = TextView(this).apply {
            text = "إلغاء"
            setTextColor(Color.parseColor("#B0BEC5"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            setPadding(dp(12), dp(8), dp(12), dp(8))
            setOnClickListener { hideRecordingSettingsOverlay() }
        }
        val saveBtn = TextView(this).apply {
            text = "حفظ"
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(16), dp(8), dp(16), dp(8))
            background = GradientDrawable().apply {
                cornerRadius = dp(12).toFloat()
                setColor(Color.parseColor("#00E5FF"))
            }
            setOnClickListener {
                prefs.edit()
                    .putString(PREF_AUDIO_SOURCE, audio)
                    .putString(PREF_RESOLUTION, resolution)
                    .putString(PREF_ORIENTATION, recordingOrientation)
                    .putInt(PREF_FPS, fps)
                    .putString(PREF_BITRATE_QUALITY, bitrateQuality)
                    .putBoolean(PREF_COUNTDOWN, countdown)
                    .putString(PREF_STEALTH, stealth)
                    .apply()
                hideRecordingSettingsOverlay()
                val needsAudioPerm = audio == "mic" || audio == "internal" || audio == "both"
                if (needsAudioPerm && !hasRecordAudioPermission()) {
                    Toast.makeText(
                        this@FloatingCaptureService,
                        "تم الحفظ — يرجى منح صلاحية الميكروفون لتفعيل تسجيل الصوت",
                        Toast.LENGTH_LONG,
                    ).show()
                    requestAudioPermissionViaMainActivity()
                } else {
                    Toast.makeText(this@FloatingCaptureService, "تم حفظ إعدادات التسجيل", Toast.LENGTH_SHORT).show()
                }
            }
        }
        actionsRow.addView(cancelBtn)
        actionsRow.addView(saveBtn)
        card.addView(actionsRow)

        val cardParams = FrameLayout.LayoutParams(
            dp(320),
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.CENTER,
        )
        backdrop.addView(card, cardParams)

        val overlayParams = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            overlayLayoutType(),
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        )

        settingsOverlayView = backdrop
        try {
            wm.addView(backdrop, overlayParams)
        } catch (_: Exception) {
            settingsOverlayView = null
        }
    }

    private fun hideRecordingSettingsOverlay() {
        val wm = windowManager
        val view = settingsOverlayView
        if (wm != null && view != null) {
            try {
                wm.removeView(view)
            } catch (_: Exception) {
            }
        }
        settingsOverlayView = null
    }

    // -------------------------------------------------------------------------
    // Screen metrics & screenshot capture (Full + Partial crop overlay)
    // -------------------------------------------------------------------------
    private fun getScreenMetrics(): DisplayMetrics {
        val dm = DisplayMetrics()
        val wm = windowManager ?: return resources.displayMetrics
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = wm.currentWindowMetrics.bounds
            dm.widthPixels = bounds.width()
            dm.heightPixels = bounds.height()
            dm.densityDpi = resources.displayMetrics.densityDpi
        } else {
            @Suppress("DEPRECATION")
            wm.defaultDisplay.getRealMetrics(dm)
        }
        return dm
    }

    private fun captureScreenshot(partial: Boolean = false) {
        if (isCapturingScreenshot || isRecording) return
        val projection = mediaProjection ?: return
        isCapturingScreenshot = true
        setFloatingControlsVisible(false)

        mainHandler.postDelayed({
            try {
                val dm = getScreenMetrics()
                val width = dm.widthPixels.coerceAtLeast(1)
                val height = dm.heightPixels.coerceAtLeast(1)
                val reader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
                imageReader = reader
                virtualDisplay = projection.createVirtualDisplay(
                    "VeSecScreenshot",
                    width,
                    height,
                    dm.densityDpi,
                    DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                    reader.surface,
                    null,
                    mainHandler,
                )

                mainHandler.postDelayed({
                    var capturedBitmap: Bitmap? = null
                    var errorDetail: String? = null
                    try {
                        val image = reader.acquireLatestImage()
                        if (image != null) {
                            val plane = image.planes[0]
                            val buffer = plane.buffer
                            val pixelStride = plane.pixelStride
                            val rowStride = plane.rowStride
                            val rowPadding = rowStride - pixelStride * width
                            val paddedBitmap = Bitmap.createBitmap(
                                width + rowPadding / pixelStride,
                                height,
                                Bitmap.Config.ARGB_8888,
                            )
                            paddedBitmap.copyPixelsFromBuffer(buffer)
                            image.close()
                            capturedBitmap = Bitmap.createBitmap(paddedBitmap, 0, 0, width, height)
                            paddedBitmap.recycle()
                        } else {
                            Log.w(TAG, "Screenshot failed: acquireLatestImage() returned null")
                            errorDetail = "no frame available"
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "Screenshot failed during image capture/save", e)
                        errorDetail = "${e.javaClass.simpleName}: ${e.message ?: "unknown"}"
                        if (e is SecurityException) {
                            releaseProjection()
                        }
                        capturedBitmap?.recycle()
                        capturedBitmap = null
                    } finally {
                        // Release display & reader while keeping cached MediaProjection alive for reuse.
                        releaseCaptureObjects()
                        isCapturingScreenshot = false
                    }

                    val bmp = capturedBitmap
                    if (bmp != null) {
                        if (partial) {
                            showCropOverlay(bmp)
                        } else {
                            setFloatingControlsVisible(true)
                            val outPath = saveBitmapToCache(bmp)
                            bmp.recycle()
                            if (outPath != null) {
                                notifyCaptureResult(outPath, "image")
                                bringAppToFront()
                            } else {
                                Toast.makeText(this, "Screenshot failed: could not save file", Toast.LENGTH_LONG).show()
                            }
                        }
                    } else {
                        setFloatingControlsVisible(true)
                        val msg = if (errorDetail != null) "Screenshot failed: $errorDetail" else "Screenshot failed"
                        Toast.makeText(this, msg, Toast.LENGTH_LONG).show()
                    }
                }, 260L)
            } catch (e: Exception) {
                Log.e(TAG, "Screenshot failed while creating virtual display", e)
                if (e is SecurityException) {
                    releaseProjection()
                }
                releaseCaptureObjects()
                setFloatingControlsVisible(true)
                isCapturingScreenshot = false
                Toast.makeText(
                    this,
                    "Screenshot failed: ${e.javaClass.simpleName}: ${e.message ?: "unknown"}",
                    Toast.LENGTH_LONG,
                ).show()
            }
        }, 180L)
    }

    private fun saveBitmapToCache(bitmap: Bitmap): String? {
        return try {
            val outFile = File(cacheDir, "vesec_cap_${System.currentTimeMillis()}.png")
            FileOutputStream(outFile).use { fos ->
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, fos)
                fos.flush()
            }
            outFile.absolutePath
        } catch (e: Exception) {
            Log.e(TAG, "Failed to save screenshot to cache", e)
            null
        }
    }

    private fun saveBitmapToGallery(bitmap: Bitmap): Boolean {
        return try {
            val fileName = "VeSec_${System.currentTimeMillis()}.png"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                    put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/VeSec")
                }
                val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values) ?: return false
                contentResolver.openOutputStream(uri)?.use { out ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                    out.flush()
                } ?: return false
                true
            } else {
                val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES), "VeSec")
                if (!dir.exists()) dir.mkdirs()
                val outFile = File(dir, fileName)
                FileOutputStream(outFile).use { fos ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, fos)
                    fos.flush()
                }
                true
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to save screenshot to gallery", e)
            false
        }
    }

    private fun showCropOverlay(bitmap: Bitmap) {
        val wm = windowManager ?: run {
            bitmap.recycle()
            setFloatingControlsVisible(true)
            return
        }
        hideCropOverlay()
        cropBitmap = bitmap

        val root = FrameLayout(this)
        val cropView = CropSelectionView(this, bitmap)
        root.addView(
            cropView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )

        val hint = TextView(this).apply {
            text = "Drag to select region"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            setPadding(dp(14), dp(7), dp(14), dp(7))
            background = GradientDrawable().apply {
                cornerRadius = dp(16).toFloat()
                setColor(Color.parseColor("#B30A0E14"))
            }
        }
        root.addView(
            hint,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.CENTER_HORIZONTAL,
            ).apply { topMargin = dp(40) },
        )

        val actionBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(dp(12), dp(10), dp(12), dp(10))
            background = GradientDrawable().apply {
                cornerRadius = dp(20).toFloat()
                setColor(Color.parseColor("#E610151E"))
                setStroke(dp(1), Color.parseColor("#33FFFFFF"))
            }
        }

        fun makeBarBtn(label: String, bgHex: String, textColor: Int, onClick: () -> Unit): TextView {
            return TextView(this).apply {
                text = label
                setTextColor(textColor)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                typeface = Typeface.DEFAULT_BOLD
                setPadding(dp(14), dp(9), dp(14), dp(9))
                background = GradientDrawable().apply {
                    cornerRadius = dp(14).toFloat()
                    setColor(Color.parseColor(bgHex))
                }
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply {
                    leftMargin = dp(4)
                    rightMargin = dp(4)
                }
                setOnClickListener { onClick() }
            }
        }

        val cancelBtn = makeBarBtn("Cancel", "#33FFFFFF", Color.WHITE) {
            hideCropOverlay()
            setFloatingControlsVisible(true)
        }
        val saveBtn = makeBarBtn("Save", "#263238", Color.WHITE) {
            val cropped = cropView.extractCroppedBitmap()
            hideCropOverlay()
            setFloatingControlsVisible(true)
            val ok = saveBitmapToGallery(cropped)
            cropped.recycle()
            Toast.makeText(
                this,
                if (ok) "Saved to Pictures/VeSec" else "Could not save screenshot",
                Toast.LENGTH_SHORT,
            ).show()
        }
        val sendBtn = makeBarBtn("Send via VeSec", "#00E5FF", Color.BLACK) {
            val cropped = cropView.extractCroppedBitmap()
            val outPath = saveBitmapToCache(cropped)
            cropped.recycle()
            hideCropOverlay()
            setFloatingControlsVisible(true)
            if (outPath != null) {
                notifyCaptureResult(outPath, "image")
                bringAppToFront()
            } else {
                Toast.makeText(this, "Screenshot failed: could not save file", Toast.LENGTH_LONG).show()
            }
        }

        actionBar.addView(cancelBtn)
        actionBar.addView(saveBtn)
        actionBar.addView(sendBtn)

        root.addView(
            actionBar,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL,
            ).apply { bottomMargin = dp(36) },
        )

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            overlayLayoutType(),
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_FULLSCREEN,
            PixelFormat.TRANSLUCENT,
        )

        cropOverlayView = root
        try {
            wm.addView(root, params)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to show crop overlay", e)
            hideCropOverlay()
            setFloatingControlsVisible(true)
        }
    }

    private fun hideCropOverlay() {
        val wm = windowManager
        val view = cropOverlayView
        if (wm != null && view != null) {
            try {
                wm.removeView(view)
            } catch (_: Exception) {
            }
        }
        cropOverlayView = null
        cropBitmap?.recycle()
        cropBitmap = null
    }

    private class CropSelectionView(
        context: Context,
        private val bitmap: Bitmap,
    ) : View(context) {
        private val scrimPaint = Paint().apply { color = Color.parseColor("#99000000") }
        private val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#00E5FF")
            style = Paint.Style.STROKE
            strokeWidth = 4f
        }
        private val handlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#00E5FF")
            style = Paint.Style.FILL
        }
        private val selection = RectF()
        private var startX = 0f
        private var startY = 0f
        private var hasSelection = false

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val dst = Rect(0, 0, width, height)
            canvas.drawBitmap(bitmap, null, dst, null)

            if (!hasSelection || selection.width() < 8f || selection.height() < 8f) {
                canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), scrimPaint)
                return
            }

            // Darken outside selection
            canvas.drawRect(0f, 0f, width.toFloat(), selection.top, scrimPaint)
            canvas.drawRect(0f, selection.bottom, width.toFloat(), height.toFloat(), scrimPaint)
            canvas.drawRect(0f, selection.top, selection.left, selection.bottom, scrimPaint)
            canvas.drawRect(selection.right, selection.top, width.toFloat(), selection.bottom, scrimPaint)

            // Border & corner handles
            canvas.drawRect(selection, borderPaint)
            val r = 10f
            canvas.drawCircle(selection.left, selection.top, r, handlePaint)
            canvas.drawCircle(selection.right, selection.top, r, handlePaint)
            canvas.drawCircle(selection.left, selection.bottom, r, handlePaint)
            canvas.drawCircle(selection.right, selection.bottom, r, handlePaint)
        }

        @SuppressLint("ClickableViewAccessibility")
        override fun onTouchEvent(event: MotionEvent): Boolean {
            val x = event.x.coerceIn(0f, width.toFloat())
            val y = event.y.coerceIn(0f, height.toFloat())
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    startX = x
                    startY = y
                    selection.set(x, y, x, y)
                    hasSelection = true
                    invalidate()
                    return true
                }

                MotionEvent.ACTION_MOVE, MotionEvent.ACTION_UP -> {
                    selection.set(
                        min(startX, x),
                        min(startY, y),
                        max(startX, x),
                        max(startY, y),
                    )
                    invalidate()
                    return true
                }
            }
            return super.onTouchEvent(event)
        }

        fun extractCroppedBitmap(): Bitmap {
            if (!hasSelection || selection.width() < 16f || selection.height() < 16f || width <= 0 || height <= 0) {
                return bitmap.copy(Bitmap.Config.ARGB_8888, false)
            }
            val scaleX = bitmap.width.toFloat() / width.toFloat()
            val scaleY = bitmap.height.toFloat() / height.toFloat()
            val left = (selection.left * scaleX).toInt().coerceIn(0, bitmap.width - 1)
            val top = (selection.top * scaleY).toInt().coerceIn(0, bitmap.height - 1)
            val cropW = (selection.width() * scaleX).toInt().coerceIn(1, bitmap.width - left)
            val cropH = (selection.height() * scaleY).toInt().coerceIn(1, bitmap.height - top)
            return Bitmap.createBitmap(bitmap, left, top, cropW, cropH)
        }
    }

    // -------------------------------------------------------------------------
    // Screen recording with optional 3s countdown, Pause/Resume, and settings
    // -------------------------------------------------------------------------
    private fun startScreenRecordingWithOptionalCountdown() {
        if (isRecording || isCountingDown) return
        val useCountdown = prefs.getBoolean(PREF_COUNTDOWN, true)
        if (!useCountdown) {
            startScreenRecording()
            return
        }
        val wm = windowManager ?: run {
            startScreenRecording()
            return
        }
        isCountingDown = true
        val tv = TextView(this).apply {
            text = "3"
            gravity = Gravity.CENTER
            setTextColor(Color.parseColor("#00E5FF"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 54f)
            typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#CC0A0E14"))
                setStroke(dp(3), Color.parseColor("#00E5FF"))
            }
        }
        val size = dp(110)
        val params = WindowManager.LayoutParams(
            size,
            size,
            overlayLayoutType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.CENTER
        }
        countdownOverlayView = tv
        try {
            wm.addView(tv, params)
        } catch (_: Exception) {
            countdownOverlayView = null
            isCountingDown = false
            startScreenRecording()
            return
        }

        fun step(remaining: Int) {
            if (!isRunning || !isCountingDown) {
                hideCountdownOverlay()
                return
            }
            if (remaining <= 0) {
                hideCountdownOverlay()
                startScreenRecording()
                return
            }
            tv.text = remaining.toString()
            mainHandler.postDelayed({ step(remaining - 1) }, 900L)
        }
        step(3)
    }

    private fun hideCountdownOverlay() {
        isCountingDown = false
        val wm = windowManager
        val view = countdownOverlayView
        if (wm != null && view != null) {
            try {
                wm.removeView(view)
            } catch (_: Exception) {
            }
        }
        countdownOverlayView = null
    }

    private fun hasRecordAudioPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
    }

    /**
     * Entry point for starting capture. In notification-only mode (default) the bubble/menu are hidden and given
     * a short moment to disappear from the compositor BEFORE MediaProjection starts, so not even the first frame
     * contains the overlay. Controls are restored immediately if recording fails to start.
     */
    private fun startScreenRecording() {
        if (isRecording) return
        if (stealthMode() != "notification") {
            startScreenRecordingInternal()
            return
        }
        hideMenu()
        setFloatingControlsVisible(false)
        mainHandler.postDelayed({
            if (!isRunning) return@postDelayed
            startScreenRecordingInternal()
            if (!isRecording) setFloatingControlsVisible(true)
        }, 300L)
    }

    private fun startScreenRecordingInternal() {
        if (isRecording) return
        val projection = mediaProjection ?: return

        try {
            val dm = getScreenMetrics()
            val resolution = prefs.getString(PREF_RESOLUTION, "1080p") ?: "1080p"
            val orientationPref = prefs.getString(PREF_ORIENTATION, "auto") ?: "auto"
            val audioPref = prefs.getString(PREF_AUDIO_SOURCE, "none") ?: "none"
            val fpsPref = prefs.getInt(PREF_FPS, 30)
            val bitrateQuality = prefs.getString(PREF_BITRATE_QUALITY, "normal") ?: "normal"
            val audioPermGranted = hasRecordAudioPermission()

            if ((audioPref == "mic" || audioPref == "internal" || audioPref == "both") && !audioPermGranted) {
                Toast.makeText(
                    this,
                    "صلاحية الميكروفون مفقودة — سيتم التسجيل بدون صوت",
                    Toast.LENGTH_LONG,
                ).show()
            }

            val fileName = "vesec_rec_${System.currentTimeMillis()}.mp4"
            val flutterPrefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val autoSort = flutterPrefs.getBoolean("flutter.ls_sort_files_by_type", true)
            val subFolder = if (autoSort) "VeSec/Videos" else "VeSec"
            val downloadsDir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                subFolder,
            )
            var pendingUri: Uri? = null
            var pfd: ParcelFileDescriptor? = null
            var resolvedPath: String
            var isTempCache = false

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                try {
                    val values = ContentValues().apply {
                        put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                        put(MediaStore.Downloads.MIME_TYPE, "video/mp4")
                        put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/$subFolder")
                        put(MediaStore.Downloads.IS_PENDING, 1)
                    }
                    val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    if (uri != null) {
                        val descriptor = contentResolver.openFileDescriptor(uri, "rw")
                        if (descriptor != null) {
                            pendingUri = uri
                            pfd = descriptor
                            resolvedPath = File(downloadsDir, fileName).absolutePath
                        } else {
                            try {
                                contentResolver.delete(uri, null, null)
                            } catch (_: Exception) {
                            }
                            resolvedPath = ""
                        }
                    } else {
                        resolvedPath = ""
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "MediaStore recording output unavailable, falling back", e)
                    pendingUri?.let { uri ->
                        try {
                            contentResolver.delete(uri, null, null)
                        } catch (_: Exception) {
                        }
                    }
                    pendingUri = null
                    pfd = null
                    resolvedPath = ""
                }
            } else {
                resolvedPath = ""
            }

            if (resolvedPath.isEmpty()) {
                try {
                    if (!downloadsDir.exists()) {
                        downloadsDir.mkdirs()
                    }
                    if (downloadsDir.exists() && downloadsDir.canWrite()) {
                        resolvedPath = File(downloadsDir, fileName).absolutePath
                    }
                } catch (_: Exception) {
                }
            }

            if (resolvedPath.isEmpty()) {
                resolvedPath = File(cacheDir, fileName).absolutePath
                isTempCache = true
            }

            val recordMuxer = ScreenRecordMuxer(
                mediaProjection = projection,
                outputPath = resolvedPath,
                outputFd = pfd?.fileDescriptor,
                screenWidth = dm.widthPixels,
                screenHeight = dm.heightPixels,
                resolutionPref = resolution,
                fpsPref = fpsPref,
                bitrateQuality = bitrateQuality,
                audioMode = audioPref,
                hasRecordAudioPermission = audioPermGranted,
                orientationPref = orientationPref,
                onWarning = { msg ->
                    mainHandler.post {
                        Toast.makeText(this@FloatingCaptureService, msg, Toast.LENGTH_LONG).show()
                    }
                },
            )
            recordMuxer.prepare()
            val cfg = recordMuxer.resolvedConfig

            screenMuxer = recordMuxer
            recordingOutputPath = resolvedPath
            recordingMediaStoreUri = pendingUri
            recordingPfd = pfd
            recordingIsTempCache = isTempCache
            virtualDisplay = projection.createVirtualDisplay(
                "VeSecScreenRecord",
                cfg.width,
                cfg.height,
                dm.densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                recordMuxer.getInputSurface(),
                null,
                mainHandler,
            )
            recordMuxer.start()
            isRecording = true
            isRecordingPaused = false
            updateBubbleRecordingStyle(true)
            if (stealthMode() == "notification") {
                beginNotificationOnlyRecordingUi()
            } else {
                showRecordingBar()
                applyStealthFlags(true)
            }
            promoteForegroundForMediaProjection(includeMicrophone = audioPref == "mic" || audioPref == "both")
        } catch (e: Exception) {
            Log.e(TAG, "Could not start screen recording", e)
            isRecording = false
            isRecordingPaused = false
            cleanupRecordingTarget(deletePendingUri = true)
            if (e is SecurityException) {
                releaseProjection()
            } else {
                releaseCaptureObjects()
            }
            hideRecordingBar()
            applyStealthFlags(false)
            setFloatingControlsVisible(true)
            updateBubbleRecordingStyle(false)
            Toast.makeText(
                this,
                "Could not start recording: ${e.javaClass.simpleName}: ${e.message ?: "unknown"}",
                Toast.LENGTH_LONG,
            ).show()
        }
    }

    private fun cleanupRecordingTarget(deletePendingUri: Boolean) {
        try {
            recordingPfd?.close()
        } catch (_: Exception) {
        }
        recordingPfd = null
        val uri = recordingMediaStoreUri
        recordingMediaStoreUri = null
        if (deletePendingUri && uri != null) {
            try {
                contentResolver.delete(uri, null, null)
            } catch (_: Exception) {
            }
        }
        recordingOutputPath = null
        recordingIsTempCache = false
    }

    private fun moveTempCacheVideoToDownloads(tempFile: File): String? {
        if (!tempFile.exists() || tempFile.length() <= 0L) return null
        val fileName = tempFile.name
        val flutterPrefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val autoSort = flutterPrefs.getBoolean("flutter.ls_sort_files_by_type", true)
        val subFolder = if (autoSort) "VeSec/Videos" else "VeSec"
        val downloadsDir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            subFolder,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                    put(MediaStore.Downloads.MIME_TYPE, "video/mp4")
                    put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/$subFolder")
                    put(MediaStore.Downloads.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                if (uri != null) {
                    contentResolver.openOutputStream(uri)?.use { out ->
                        tempFile.inputStream().use { input -> input.copyTo(out) }
                    }
                    val finishValues = ContentValues().apply {
                        put(MediaStore.Downloads.IS_PENDING, 0)
                    }
                    contentResolver.update(uri, finishValues, null, null)
                    tempFile.delete()
                    val publicPath = File(downloadsDir, fileName).absolutePath
                    MediaScannerConnection.scanFile(this, arrayOf(publicPath), arrayOf("video/mp4"), null)
                    return if (File(publicPath).exists() && File(publicPath).length() > 0L) publicPath else uri.toString()
                }
            } catch (e: Exception) {
                Log.w(TAG, "Failed moving temp recording to MediaStore Downloads", e)
            }
        }
        return try {
            if (!downloadsDir.exists()) downloadsDir.mkdirs()
            val destFile = File(downloadsDir, fileName)
            tempFile.inputStream().use { input ->
                FileOutputStream(destFile).use { output -> input.copyTo(output) }
            }
            if (destFile.exists() && destFile.length() > 0L) {
                tempFile.delete()
                MediaScannerConnection.scanFile(this, arrayOf(destFile.absolutePath), arrayOf("video/mp4"), null)
                destFile.absolutePath
            } else {
                tempFile.absolutePath
            }
        } catch (e: Exception) {
            Log.w(TAG, "Failed moving temp recording to Downloads/VeSec", e)
            tempFile.absolutePath
        }
    }

    private fun togglePauseScreenRecording() {
        if (!isRecording) return
        val muxer = screenMuxer ?: return
        try {
            if (isRecordingPaused) {
                muxer.resume()
                isRecordingPaused = false
            } else {
                muxer.pause()
                isRecordingPaused = true
            }
            updateBubbleRecordingStyle(true)
            updateRecordingBarUI()
            updateNotification()
        } catch (e: Exception) {
            Log.e(TAG, "Failed to pause/resume screen recording", e)
            Toast.makeText(this, "Pause/resume failed: ${e.message ?: "error"}", Toast.LENGTH_SHORT).show()
        }
    }

    private fun stopScreenRecording(emitResult: Boolean, preservePartial: Boolean = false) {
        if (!isRecording) return
        isRecording = false
        isRecordingPaused = false
        val outPath = recordingOutputPath
        val pendingUri = recordingMediaStoreUri
        val pfd = recordingPfd
        val isTempCache = recordingIsTempCache
        val muxer = screenMuxer
        screenMuxer = null
        recordingOutputPath = null
        recordingMediaStoreUri = null
        recordingPfd = null
        recordingIsTempCache = false
        try {
            muxer?.stopAndRelease()
        } catch (_: Exception) {
        } finally {
            releaseCaptureObjects()
            try {
                pfd?.close()
            } catch (_: Exception) {
            }
            hideRecordingBar()
            applyStealthFlags(false)
            setFloatingControlsVisible(true)
            updateBubbleRecordingStyle(false)
            updateNotification()
        }

        if (pendingUri != null) {
            val hasData = outPath != null && File(outPath).exists() && File(outPath).length() > 0L
            if ((emitResult || (preservePartial && hasData)) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                try {
                    val finishValues = ContentValues().apply {
                        put(MediaStore.Downloads.IS_PENDING, 0)
                    }
                    contentResolver.update(pendingUri, finishValues, null, null)
                } catch (_: Exception) {
                }
                val resolvedPath = if (hasData && outPath != null) {
                    MediaScannerConnection.scanFile(this, arrayOf(outPath), arrayOf("video/mp4"), null)
                    outPath
                } else {
                    pendingUri.toString()
                }
                if (emitResult) {
                    notifyCaptureResult(resolvedPath, "video")
                    bringAppToFront()
                }
            } else {
                try {
                    contentResolver.delete(pendingUri, null, null)
                } catch (_: Exception) {
                }
            }
            return
        }

        if ((emitResult || preservePartial) && outPath != null) {
            val finalPath = if (isTempCache) {
                moveTempCacheVideoToDownloads(File(outPath))
            } else {
                val f = File(outPath)
                if (f.exists() && f.length() > 0L) {
                    MediaScannerConnection.scanFile(this, arrayOf(f.absolutePath), arrayOf("video/mp4"), null)
                    f.absolutePath
                } else {
                    null
                }
            }
            if (finalPath != null && emitResult) {
                notifyCaptureResult(finalPath, "video")
                bringAppToFront()
            }
        }
    }

    private fun updateBubbleRecordingStyle(recording: Boolean) {
        bubbleView?.let { bubble ->
            bubble.text = when {
                recording && isRecordingPaused -> "❚❚"
                recording -> "■"
                else -> "V"
            }
            val strokeColor = when {
                recording && isRecordingPaused -> Color.parseColor("#FFD54F")
                recording -> Color.parseColor("#FF5252")
                else -> Color.parseColor("#00E5FF")
            }
            bubble.setTextColor(strokeColor)
            bubble.background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#E60A0E14"))
                setStroke(dp(2), strokeColor)
            }
        }
        recordMenuButton?.text = if (recording) "Stop Recording" else "Record Screen"
    }

    private fun notifyCaptureResult(path: String, type: String) {
        mainHandler.post {
            captureListener?.invoke(path, type)
        }
    }

    private fun bringAppToFront() {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        try {
            startActivity(intent)
        } catch (_: Exception) {
        }
    }

    private fun requestAudioPermissionViaMainActivity() {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_REQUEST_AUDIO_PERMISSION, true)
        }
        try {
            startActivity(intent)
        } catch (_: Exception) {
        }
    }

    private fun releaseCaptureObjects() {
        try {
            virtualDisplay?.release()
        } catch (_: Exception) {
        }
        virtualDisplay = null
        try {
            imageReader?.close()
        } catch (_: Exception) {
        }
        imageReader = null
        try {
            screenMuxer?.stopAndRelease()
        } catch (_: Exception) {
        }
        screenMuxer = null
        try {
            mediaRecorder?.reset()
            mediaRecorder?.release()
        } catch (_: Exception) {
        }
        mediaRecorder = null
    }

    private fun releaseProjection() {
        releaseCaptureObjects()
        val proj = mediaProjection
        val cb = projectionCallback
        if (proj != null && cb != null) {
            try {
                proj.unregisterCallback(cb)
            } catch (_: Exception) {
            }
        }
        try {
            proj?.stop()
        } catch (_: Exception) {
        }
        projectionCallback = null
        mediaProjection = null
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            pm.isIgnoringBatteryOptimizations(packageName)
        } catch (_: Exception) {
            false
        }
    }

    @SuppressLint("BatteryLife")
    private fun openBatteryOptimizationSettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val intent = if (!isIgnoringBatteryOptimizations()) {
            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
        } else {
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
        }
        try {
            startActivity(intent)
        } catch (_: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    },
                )
            } catch (_: Exception) {
                Toast.makeText(this, "تعذر فتح إعدادات البطارية", Toast.LENGTH_SHORT).show()
            }
        }
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Safely finalize any in-progress recording so swiping VeSec from Recents keeps the MP4 playable.
        if (isRecording) {
            stopScreenRecording(emitResult = false, preservePartial = true)
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        isRunning = false
        hideDismissZone()
        hideCountdownOverlay()
        hideRecordingSettingsOverlay()
        hideCropOverlay()
        hideRecordingBar()
        if (isRecording) {
            stopScreenRecording(emitResult = false, preservePartial = true)
        }
        hideMenu()
        val wm = windowManager
        val bubble = bubbleView
        if (wm != null && bubble != null) {
            try {
                wm.removeView(bubble)
            } catch (_: Exception) {
            }
        }
        bubbleView = null
        releaseProjection()
        super.onDestroy()
    }
}
