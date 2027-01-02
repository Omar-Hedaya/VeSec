package org.localsend.localsend_app

import android.annotation.SuppressLint
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import android.webkit.JavascriptInterface
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.FlutterInjector
import org.json.JSONObject
import java.io.BufferedOutputStream
import java.io.BufferedReader
import java.io.File
import java.io.FileInputStream
import java.io.InputStreamReader
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.Executors

/**
 * Lightweight hidden Android WebView bridge for offline TinyASR (WASM) inference.
 *
 * Serves `assets/tinyasr/bridge.html`, `tinyasr.wasm`, the on-demand downloaded model files,
 * and the requested voice note strictly over an ephemeral `127.0.0.1` loopback socket so
 * zero audio or model data ever leaves the device.
 */
class TinyAsrBridge(
    private val context: Context,
    private val onProgress: (progress: Double, partial: String) -> Unit,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val serverExecutor = Executors.newCachedThreadPool()

    @Volatile
    private var serverSocket: ServerSocket? = null

    @Volatile
    private var serverPort: Int = 0

    @Volatile
    private var currentAudioFile: File? = null

    @Volatile
    private var currentModelDir: File? = null

    @Volatile
    private var currentLang: String = "ar"

    @Volatile
    private var webView: WebView? = null

    @Volatile
    private var pageReady = false

    @Volatile
    private var pendingCallback: ((Result<String>) -> Unit)? = null

    @Volatile
    private var pendingCancelled = false

    fun transcribe(
        audioPath: String,
        modelDir: String,
        lang: String = "ar",
        callback: (Result<String>) -> Unit,
    ) {
        val audioFile = File(audioPath)
        val modelFolder = File(modelDir)
        if (!audioFile.exists() || audioFile.length() == 0L) {
            callback(Result.failure(IllegalArgumentException("Audio file missing or empty")))
            return
        }
        val safeLang = when (lang.lowercase()) {
            "en" -> "en"
            "auto" -> "auto"
            else -> "ar"
        }
        val vadFile = File(modelFolder, "silero_vad.onnx.gz")
        val requiredModel = when (safeLang) {
            "en" -> File(modelFolder, "en-ru-uk.tzf.gz")
            "auto" -> File(modelFolder, "en-ru-uk.tzf.gz")
            else -> File(modelFolder, "ar.tzf.gz")
        }
        if (!vadFile.exists() || !requiredModel.exists()) {
            callback(Result.failure(IllegalStateException("MODEL_NOT_DOWNLOADED")))
            return
        }

        if (pendingCallback != null) {
            callback(Result.failure(IllegalStateException("BUSY")))
            return
        }

        currentAudioFile = audioFile
        currentModelDir = modelFolder
        currentLang = safeLang
        pendingCallback = callback
        pendingCancelled = false

        try {
            ensureServerStarted()
            mainHandler.post {
                try {
                    val wv = ensureWebView()
                    if (pageReady) {
                        triggerJsTranscribe(wv)
                    } else {
                        wv.loadUrl("http://127.0.0.1:$serverPort/index.html")
                    }
                } catch (t: Throwable) {
                    finishWith(Result.failure(t))
                }
            }
        } catch (t: Throwable) {
            finishWith(Result.failure(t))
        }
    }

    fun cancel() {
        pendingCancelled = true
        mainHandler.post {
            try {
                webView?.evaluateJavascript("window.__vesecCancel && window.__vesecCancel();", null)
            } catch (_: Throwable) {
            }
        }
        finishWith(Result.failure(IllegalStateException("CANCELLED")))
    }

    fun destroy() {
        cancel()
        mainHandler.post {
            try {
                webView?.stopLoading()
                webView?.destroy()
            } catch (_: Throwable) {
            }
            webView = null
            pageReady = false
        }
        try {
            serverSocket?.close()
        } catch (_: Throwable) {
        }
        serverSocket = null
        serverPort = 0
        try {
            serverExecutor.shutdownNow()
        } catch (_: Throwable) {
        }
    }

    private fun finishWith(result: Result<String>) {
        val cb = pendingCallback
        pendingCallback = null
        if (cb != null) {
            mainHandler.post { cb(result) }
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun ensureWebView(): WebView {
        webView?.let { return it }
        val wv = WebView(context.applicationContext).apply {
            visibility = View.GONE
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = false
            settings.allowFileAccess = false
            settings.allowContentAccess = false
            settings.blockNetworkLoads = false
            settings.cacheMode = WebSettings.LOAD_NO_CACHE
            settings.mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
            addJavascriptInterface(JsBridge(), "VeSecAsr")
            webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                    val host = request?.url?.host ?: return true
                    // Strictly restrict all requests to loopback so nothing ever leaves the device.
                    return host != "127.0.0.1" && host != "localhost"
                }
            }
        }
        webView = wv
        return wv
    }

    private fun triggerJsTranscribe(wv: WebView) {
        val stamp = System.currentTimeMillis()
        wv.evaluateJavascript("window.__vesecTranscribe && window.__vesecTranscribe('/audio/current?t=$stamp', '$currentLang');", null)
    }

    private inner class JsBridge {
        @JavascriptInterface
        fun postEvent(rawJson: String) {
            try {
                val obj = JSONObject(rawJson)
                when (obj.optString("type")) {
                    "ready" -> {
                        pageReady = true
                        if (pendingCallback != null && !pendingCancelled) {
                            mainHandler.post {
                                webView?.let { triggerJsTranscribe(it) }
                            }
                        }
                    }
                    "progress" -> {
                        val p = obj.optDouble("progress", 0.0).coerceIn(0.0, 1.0)
                        val partial = obj.optString("partial", "")
                        mainHandler.post { onProgress(p, partial) }
                    }
                    "done" -> {
                        finishWith(Result.success(obj.optString("text", "")))
                    }
                    "cancelled" -> {
                        finishWith(Result.failure(IllegalStateException("CANCELLED")))
                    }
                    "error" -> {
                        val msg = obj.optString("message", "Transcription failed")
                        finishWith(Result.failure(RuntimeException(msg)))
                    }
                }
            } catch (t: Throwable) {
                Log.w(TAG, "Failed handling TinyASR JS event", t)
            }
        }
    }

    private fun ensureServerStarted() {
        if (serverSocket != null && serverPort > 0) return
        val ss = ServerSocket(0, 16, InetAddress.getByName("127.0.0.1"))
        serverSocket = ss
        serverPort = ss.localPort
        serverExecutor.execute {
            while (!ss.isClosed) {
                try {
                    val client = ss.accept()
                    serverExecutor.execute { handleClient(client) }
                } catch (_: Throwable) {
                    if (ss.isClosed) break
                }
            }
        }
    }

    private fun handleClient(socket: Socket) {
        socket.use { s ->
            try {
                val reader = BufferedReader(InputStreamReader(s.getInputStream()))
                val reqLine = reader.readLine() ?: return
                val rawPath = reqLine.split(' ').getOrNull(1)?.substringBefore('?') ?: "/"
                // Drain remaining request headers.
                var line = reader.readLine()
                while (!line.isNullOrEmpty()) {
                    line = reader.readLine()
                }
                val out = BufferedOutputStream(s.getOutputStream())
                when (rawPath) {
                    "/", "/index.html" -> serveAsset(out, "assets/tinyasr/bridge.html", "text/html; charset=utf-8")
                    "/tinyasr.wasm" -> serveAsset(out, "assets/tinyasr/tinyasr.wasm", "application/wasm")
                    "/model/ar.tzf.gz" -> serveFile(out, currentModelDir?.let { File(it, "ar.tzf.gz") }, "application/octet-stream")
                    "/model/en-ru-uk.tzf.gz" -> serveFile(out, currentModelDir?.let { File(it, "en-ru-uk.tzf.gz") }, "application/octet-stream")
                    "/model/tinylid.bin.gz" -> serveFile(out, currentModelDir?.let { File(it, "tinylid.bin.gz") }, "application/octet-stream")
                    "/model/silero_vad.onnx.gz" -> serveFile(out, currentModelDir?.let { File(it, "silero_vad.onnx.gz") }, "application/octet-stream")
                    "/audio/current" -> serveFile(out, currentAudioFile, "application/octet-stream")
                    else -> writeStatus(out, "404 Not Found", "text/plain", ByteArray(0))
                }
            } catch (_: Throwable) {
            }
        }
    }

    private fun serveAsset(out: BufferedOutputStream, assetPath: String, contentType: String) {
        try {
            val lookupKey = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(assetPath)
            context.assets.open(lookupKey).use { input ->
                val bytes = input.readBytes()
                writeStatus(out, "200 OK", contentType, bytes)
            }
        } catch (t: Throwable) {
            Log.w(TAG, "Missing TinyASR asset: $assetPath", t)
            writeStatus(out, "404 Not Found", "text/plain", ByteArray(0))
        }
    }

    private fun serveFile(out: BufferedOutputStream, file: File?, contentType: String) {
        if (file == null || !file.exists()) {
            writeStatus(out, "404 Not Found", "text/plain", ByteArray(0))
            return
        }
        val length = file.length()
        val header = buildString {
            append("HTTP/1.1 200 OK\r\n")
            append("Content-Type: ").append(contentType).append("\r\n")
            append("Content-Length: ").append(length).append("\r\n")
            append("Cache-Control: no-store\r\n")
            append("Connection: close\r\n\r\n")
        }.toByteArray(Charsets.US_ASCII)
        out.write(header)
        FileInputStream(file).use { it.copyTo(out, 64 * 1024) }
        out.flush()
    }

    private fun writeStatus(out: BufferedOutputStream, status: String, contentType: String, body: ByteArray) {
        val header = buildString {
            append("HTTP/1.1 ").append(status).append("\r\n")
            append("Content-Type: ").append(contentType).append("\r\n")
            append("Content-Length: ").append(body.size).append("\r\n")
            append("Cache-Control: no-store\r\n")
            append("Connection: close\r\n\r\n")
        }.toByteArray(Charsets.US_ASCII)
        out.write(header)
        if (body.isNotEmpty()) out.write(body)
        out.flush()
    }

    companion object {
        private const val TAG = "TinyAsrBridge"
    }
}
