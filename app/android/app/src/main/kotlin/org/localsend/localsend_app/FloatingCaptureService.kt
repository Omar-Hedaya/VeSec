package org.localsend.localsend_app

import android.annotation.SuppressLint
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.MediaRecorder
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.util.DisplayMetrics
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import java.io.File
import java.io.FileOutputStream
import kotlin.math.abs

class FloatingCaptureService : Service() {
    companion object {
        const val ACTION_START_BUBBLE = "com.vesec.app.CAPTURE_START_BUBBLE"
        const val ACTION_STOP_SERVICE = "com.vesec.app.CAPTURE_STOP_SERVICE"
        const val ACTION_STOP_RECORDING = "com.vesec.app.CAPTURE_STOP_RECORDING"
        const val ACTION_SET_PROJECTION = "com.vesec.app.CAPTURE_SET_PROJECTION"
        const val EXTRA_RESULT_CODE = "result_code"
        const val EXTRA_PROJECTION_DATA = "projection_data"
        const val EXTRA_PENDING_ACTION = "pending_action"

        const val PENDING_NONE = ""
        const val PENDING_SCREENSHOT = "screenshot"
        const val PENDING_RECORD = "record"

        private const val TAG = "FloatingCaptureService"
        private const val CHANNEL_ID = "vesec_floating_capture"
        private const val NOTIFICATION_ID = 4205

        @Volatile
        var captureListener: ((path: String, type: String) -> Unit)? = null

        @Volatile
        var isRunning: Boolean = false
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var windowManager: WindowManager? = null
    private var bubbleView: TextView? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var menuView: LinearLayout? = null
    private var menuParams: WindowManager.LayoutParams? = null
    private var recordMenuButton: TextView? = null
    private var menuExpanded = false

    private var mediaProjection: MediaProjection? = null
    private var projectionCallback: MediaProjection.Callback? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private var mediaRecorder: MediaRecorder? = null
    private var recordingOutputPath: String? = null
    private var isRecording = false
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
                            PENDING_SCREENSHOT -> mainHandler.postDelayed({ captureScreenshot() }, 400L)
                            PENDING_RECORD -> mainHandler.postDelayed({ startScreenRecording() }, 400L)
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

        if (isRecording) {
            val stopRecIntent = Intent(this, FloatingCaptureService::class.java).apply {
                action = ACTION_STOP_RECORDING
            }
            val stopRecPending = PendingIntent.getService(this, 22, stopRecIntent, piFlags)
            builder.addAction(
                Notification.Action.Builder(null, "Stop Recording", stopRecPending).build(),
            )
        }
        builder.addAction(
            Notification.Action.Builder(null, "Close Bubble", closePending).build(),
        )
        return builder.build()
    }

    private fun updateNotification() {
        if (!isForegroundPromoted) return
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val text = if (isRecording) "Recording screen..." else "Screen capture active"
            nm.notify(NOTIFICATION_ID, buildNotification(text))
        } catch (e: Exception) {
            Log.w(TAG, "Failed to update capture notification", e)
        }
    }

    private fun promoteForegroundForMediaProjection(): Boolean {
        val notification = buildNotification(if (isRecording) "Recording screen..." else "Screen capture active")
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION,
                )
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
            typeface = android.graphics.Typeface.DEFAULT_BOLD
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
                    if (abs(dx) > 10 || abs(dy) > 10) {
                        moved = true
                    }
                    params.x = (initialX + dx).coerceAtLeast(0)
                    params.y = (initialY + dy).coerceAtLeast(0)
                    try {
                        wm.updateViewLayout(bubble, params)
                        if (menuExpanded) {
                            updateMenuPosition()
                        }
                    } catch (_: Exception) {
                    }
                    true
                }

                MotionEvent.ACTION_UP -> {
                    if (!moved) {
                        toggleMenu()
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
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            setPadding(dp(14), dp(10), dp(14), dp(10))
            setOnClickListener { onClick() }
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

        val shotBtn = makeMenuActionButton("Screenshot") {
            hideMenu()
            val a11y = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                VeSecScreenshotAccessibilityService.instance
            } else {
                null
            }
            if (a11y != null) {
                bubbleView?.visibility = View.INVISIBLE
                mainHandler.postDelayed({
                    a11y.takeInstantScreenshot { path, error ->
                        bubbleView?.visibility = View.VISIBLE
                        if (path != null) {
                            notifyCaptureResult(path, "image")
                            bringAppToFront()
                        } else {
                            Log.w(TAG, "Accessibility screenshot failed ($error), falling back to MediaProjection")
                            if (mediaProjection == null) {
                                MainActivity.requestMediaProjection(this, PENDING_SCREENSHOT)
                            } else {
                                captureScreenshot()
                            }
                        }
                    }
                }, 120L)
            } else if (mediaProjection == null) {
                MainActivity.requestMediaProjection(this, PENDING_SCREENSHOT)
            } else {
                captureScreenshot()
            }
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
                startScreenRecording()
            }
        }
        recordMenuButton = recBtn

        val openBtn = makeMenuActionButton("Open VeSec") {
            hideMenu()
            bringAppToFront()
        }
        val closeBtn = makeMenuActionButton("Close Bubble", Color.parseColor("#B0BEC5")) {
            stopSelf()
        }

        container.addView(shotBtn)
        container.addView(recBtn)
        container.addView(openBtn)
        container.addView(closeBtn)

        val bParams = bubbleParams
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayLayoutType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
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

    private fun captureScreenshot() {
        if (isCapturingScreenshot || isRecording) return
        val projection = mediaProjection ?: return
        isCapturingScreenshot = true
        bubbleView?.visibility = View.INVISIBLE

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
                    var outPath: String? = null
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
                            val cropped = Bitmap.createBitmap(paddedBitmap, 0, 0, width, height)
                            paddedBitmap.recycle()

                            val outFile = File(cacheDir, "vesec_cap_${System.currentTimeMillis()}.png")
                            FileOutputStream(outFile).use { fos ->
                                cropped.compress(Bitmap.CompressFormat.PNG, 100, fos)
                                fos.flush()
                            }
                            cropped.recycle()
                            outPath = outFile.absolutePath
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
                        outPath = null
                    } finally {
                        releaseCaptureObjects()
                        bubbleView?.visibility = View.VISIBLE
                        isCapturingScreenshot = false
                    }

                    if (outPath != null) {
                        notifyCaptureResult(outPath, "image")
                        bringAppToFront()
                    } else {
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
                bubbleView?.visibility = View.VISIBLE
                isCapturingScreenshot = false
                Toast.makeText(
                    this,
                    "Screenshot failed: ${e.javaClass.simpleName}: ${e.message ?: "unknown"}",
                    Toast.LENGTH_LONG,
                ).show()
            }
        }, 120L)
    }

    private fun startScreenRecording() {
        if (isRecording) return
        val projection = mediaProjection ?: return

        try {
            val dm = getScreenMetrics()
            var width = dm.widthPixels.coerceAtLeast(360)
            var height = dm.heightPixels.coerceAtLeast(640)
            val maxSide = maxOf(width, height)
            if (maxSide > 1280) {
                val scale = 1280.0 / maxSide.toDouble()
                width = (width * scale).toInt()
                height = (height * scale).toInt()
            }
            if (width % 2 != 0) width--
            if (height % 2 != 0) height--

            val outFile = File(cacheDir, "vesec_rec_${System.currentTimeMillis()}.mp4")
            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            recorder.apply {
                setVideoSource(MediaRecorder.VideoSource.SURFACE)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setVideoEncoder(MediaRecorder.VideoEncoder.H264)
                setVideoEncodingBitRate(4_000_000)
                setVideoFrameRate(30)
                setVideoSize(width, height)
                setOutputFile(outFile.absolutePath)
                prepare()
            }

            mediaRecorder = recorder
            recordingOutputPath = outFile.absolutePath
            virtualDisplay = projection.createVirtualDisplay(
                "VeSecScreenRecord",
                width,
                height,
                dm.densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                recorder.surface,
                null,
                mainHandler,
            )
            recorder.start()
            isRecording = true
            updateBubbleRecordingStyle(true)
            promoteForegroundForMediaProjection()
        } catch (e: Exception) {
            Log.e(TAG, "Could not start screen recording", e)
            isRecording = false
            recordingOutputPath = null
            if (e is SecurityException) {
                releaseProjection()
            } else {
                releaseCaptureObjects()
            }
            updateBubbleRecordingStyle(false)
            Toast.makeText(
                this,
                "Could not start recording: ${e.javaClass.simpleName}: ${e.message ?: "unknown"}",
                Toast.LENGTH_LONG,
            ).show()
        }
    }

    private fun stopScreenRecording(emitResult: Boolean) {
        if (!isRecording) return
        isRecording = false
        val outPath = recordingOutputPath
        recordingOutputPath = null
        try {
            mediaRecorder?.stop()
        } catch (_: Exception) {
        } finally {
            releaseCaptureObjects()
            updateBubbleRecordingStyle(false)
            updateNotification()
        }
        if (emitResult && outPath != null && File(outPath).exists() && File(outPath).length() > 0L) {
            notifyCaptureResult(outPath, "video")
            bringAppToFront()
        }
    }

    private fun updateBubbleRecordingStyle(recording: Boolean) {
        bubbleView?.let { bubble ->
            bubble.text = if (recording) "■" else "V"
            val strokeColor = if (recording) Color.parseColor("#FF5252") else Color.parseColor("#00E5FF")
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

    override fun onDestroy() {
        isRunning = false
        if (isRecording) {
            stopScreenRecording(emitResult = false)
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
