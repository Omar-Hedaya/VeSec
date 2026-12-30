package org.localsend.localsend_app

import android.accessibilityservice.AccessibilityService
import android.graphics.Bitmap
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Display
import android.view.accessibility.AccessibilityEvent
import java.io.File
import java.io.FileOutputStream

/**
 * Optional AccessibilityService that enables instant screenshots on Android 11+ (API 30+)
 * via [takeScreenshot] without showing repeated MediaProjection consent prompts.
 */
class VeSecScreenshotAccessibilityService : AccessibilityService() {
    companion object {
        private const val TAG = "VeSecA11yScreenshot"

        @Volatile
        var instance: VeSecScreenshotAccessibilityService? = null
            private set

        fun isEnabled(): Boolean = instance != null
    }

    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        Log.i(TAG, "VeSecScreenshotAccessibilityService connected")
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Not used; this service only supports user-triggered screenshots.
    }

    override fun onInterrupt() {
        // Not used.
    }

    override fun onDestroy() {
        if (instance === this) {
            instance = null
        }
        super.onDestroy()
    }

    fun takeInstantScreenshot(onResult: (path: String?, error: String?) -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            mainHandler.post { onResult(null, "Requires Android 11 or newer") }
            return
        }
        try {
            takeScreenshot(
                Display.DEFAULT_DISPLAY,
                mainExecutor,
                object : TakeScreenshotCallback {
                    override fun onSuccess(screenshot: ScreenshotResult) {
                        val hardwareBuffer = screenshot.hardwareBuffer
                        val colorSpace = screenshot.colorSpace
                        var wrapped: Bitmap? = null
                        var softBitmap: Bitmap? = null
                        try {
                            wrapped = Bitmap.wrapHardwareBuffer(hardwareBuffer, colorSpace)
                            if (wrapped == null) {
                                mainHandler.post { onResult(null, "Failed to decode screenshot buffer") }
                                return
                            }
                            softBitmap = wrapped.copy(Bitmap.Config.ARGB_8888, false)
                            if (softBitmap == null) {
                                mainHandler.post { onResult(null, "Failed to copy screenshot bitmap") }
                                return
                            }
                            val outFile = File(cacheDir, "vesec_cap_${System.currentTimeMillis()}.png")
                            FileOutputStream(outFile).use { fos ->
                                softBitmap.compress(Bitmap.CompressFormat.PNG, 100, fos)
                                fos.flush()
                            }
                            val path = outFile.absolutePath
                            mainHandler.post { onResult(path, null) }
                        } catch (e: Exception) {
                            Log.e(TAG, "Failed saving accessibility screenshot", e)
                            mainHandler.post { onResult(null, "${e.javaClass.simpleName}: ${e.message ?: "unknown"}") }
                        } finally {
                            softBitmap?.recycle()
                            wrapped?.recycle()
                            try {
                                hardwareBuffer.close()
                            } catch (_: Exception) {
                            }
                        }
                    }

                    override fun onFailure(errorCode: Int) {
                        Log.e(TAG, "takeScreenshot failed with errorCode=$errorCode")
                        mainHandler.post { onResult(null, "errorCode=$errorCode") }
                    }
                },
            )
        } catch (e: Exception) {
            Log.e(TAG, "takeScreenshot threw exception", e)
            mainHandler.post { onResult(null, "${e.javaClass.simpleName}: ${e.message ?: "unknown"}") }
        }
    }
}
