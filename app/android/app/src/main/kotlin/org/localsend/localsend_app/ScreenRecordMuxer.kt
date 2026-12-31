package org.localsend.localsend_app

import android.annotation.SuppressLint
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.AudioRecord
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.media.projection.MediaProjection
import android.os.Build
import android.util.Log
import android.view.Surface
import java.io.FileDescriptor
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Unified hardware screen + audio recorder using [MediaCodec] (H.264 + AAC),
 * [AudioRecord] (mic / [AudioPlaybackCaptureConfiguration] / mixed both), and [MediaMuxer].
 *
 * Supports:
 * - Audio modes: `"none"`, `"mic"`, `"internal"` (Android 10+), `"both"` (mixed internal + mic)
 * - Orientation-aware resolutions clamped safely to encoder capabilities (`720p`, `1080p`, `2k`, `native`)
 * - Frame rates: `30` or `60` fps (clamped to encoder capabilities)
 * - Bitrate presets: `"normal"` / `"high"`
 * - Pause / Resume with monotonic timestamp adjustment
 */
class ScreenRecordMuxer(
    private val mediaProjection: MediaProjection,
    private val outputPath: String,
    private val outputFd: FileDescriptor?,
    private val screenWidth: Int,
    private val screenHeight: Int,
    private val resolutionPref: String,
    private val fpsPref: Int,
    private val bitrateQuality: String,
    private val audioMode: String,
    private val hasRecordAudioPermission: Boolean,
    private val orientationPref: String = "auto",
    private val onWarning: (String) -> Unit,
) {
    companion object {
        private const val TAG = "ScreenRecordMuxer"
        private const val VIDEO_MIME = MediaFormat.MIMETYPE_VIDEO_AVC
        private const val AUDIO_MIME = MediaFormat.MIMETYPE_AUDIO_AAC
        private const val SAMPLE_RATE = 44_100
        private const val CHANNEL_COUNT = 1
        private const val AUDIO_BITRATE = 128_000
        private const val TIMEOUT_US = 10_000L
        private const val AUDIO_START_GRACE_MS = 5_000L
        private const val AUDIO_INIT_RETRY_COUNT = 2
        private const val AUDIO_INIT_RETRY_DELAY_MS = 150L
    }

    data class VideoConfig(
        val width: Int,
        val height: Int,
        val fps: Int,
        val bitrate: Int,
    )

    private val running = AtomicBoolean(false)
    private val paused = AtomicBoolean(false)
    private val muxerLock = Object()

    private var muxer: MediaMuxer? = null
    private var videoEncoder: MediaCodec? = null
    private var audioEncoder: MediaCodec? = null
    private var inputSurface: Surface? = null

    private var micRecord: AudioRecord? = null
    private var internalRecord: AudioRecord? = null

    private var videoTrackIndex = -1
    private var audioTrackIndex = -1
    private var muxerStarted = false
    private var expectAudioTrack = false
    private var audioTrackFailed = false

    private var startMonoUs = 0L
    private var pauseStartMonoUs = 0L
    private var totalPausedUs = 0L
    private var firstVideoPtsUs = -1L
    private var lastVideoPtsUs = 0L
    private var lastAudioPtsUs = 0L

    private var videoThread: Thread? = null
    private var audioThread: Thread? = null

    val resolvedConfig: VideoConfig = computeVideoConfig()

    fun getInputSurface(): Surface? = inputSurface

    private fun computeVideoConfig(): VideoConfig {
        val rawMin = minOf(screenWidth, screenHeight).coerceAtLeast(360)
        val rawMax = maxOf(screenWidth, screenHeight).coerceAtLeast(360)
        val rawW: Int
        val rawH: Int
        when (orientationPref) {
            "portrait" -> {
                rawW = rawMin
                rawH = rawMax
            }
            "landscape" -> {
                rawW = rawMax
                rawH = rawMin
            }
            else -> {
                rawW = screenWidth.coerceAtLeast(360)
                rawH = screenHeight.coerceAtLeast(360)
            }
        }
        val isLandscape = rawW > rawH

        val targetMaxSide = when (resolutionPref) {
            "native" -> maxOf(rawW, rawH)
            "2k", "1440p" -> 2560
            "1080p" -> 1920
            else -> 1280 // 720p
        }

        var w = rawW
        var h = rawH
        val maxSide = maxOf(w, h)
        if (resolutionPref != "native" && maxSide > targetMaxSide) {
            val scale = targetMaxSide.toDouble() / maxSide.toDouble()
            w = (w * scale).toInt()
            h = (h * scale).toInt()
        }

        // Align to even dimensions (safe for H.264 encoders).
        w = (w and 1.inv()).coerceAtLeast(360)
        h = (h and 1.inv()).coerceAtLeast(360)

        var fps = if (fpsPref >= 60) 60 else 30

        // Safely clamp to device H.264 encoder capabilities so recording never crashes.
        try {
            val caps = findAvcVideoCapabilities()
            if (caps != null) {
                val alignW = caps.widthAlignment.coerceAtLeast(2)
                val alignH = caps.heightAlignment.coerceAtLeast(2)
                w = (w / alignW) * alignW
                h = (h / alignH) * alignH

                if (!caps.isSizeSupported(w, h)) {
                    val maxEncW = caps.supportedWidths.upper
                    val maxEncH = caps.supportedHeights.upper
                    val ratioW = if (w > maxEncW) maxEncW.toDouble() / w.toDouble() else 1.0
                    val ratioH = if (h > maxEncH) maxEncH.toDouble() / h.toDouble() else 1.0
                    val clampScale = minOf(ratioW, ratioH, 1.0)
                    w = ((w * clampScale).toInt() / alignW) * alignW
                    h = ((h * clampScale).toInt() / alignH) * alignH

                    if (!caps.isSizeSupported(w, h)) {
                        // Safe orientation-aware 1080p or 720p fallback.
                        val fbLong = if (caps.isSizeSupported(1920, 1080) || caps.isSizeSupported(1080, 1920)) 1920 else 1280
                        val fbShort = if (fbLong == 1920) 1080 else 720
                        w = if (isLandscape) fbLong else fbShort
                        h = if (isLandscape) fbShort else fbLong
                        onWarning("تم ضبط الدقة تلقائياً إلى ${w}x$h لتناسب الجهاز")
                    } else {
                        onWarning("تم تقليل الدقة تلقائياً إلى ${w}x$h لدعم المشفّر")
                    }
                }

                try {
                    val supportedFps = caps.getSupportedFrameRatesFor(w, h)
                    if (fps == 60 && !supportedFps.contains(60.0)) {
                        fps = 30
                        onWarning("الجهاز لا يدعم 60fps بهذه الدقة — تم التبديل إلى 30fps")
                    }
                } catch (_: Exception) {
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Could not query encoder capabilities", e)
        }

        val longSide = maxOf(w, h)
        val isHighBitrate = bitrateQuality == "high"
        val bitrate = when {
            longSide >= 2400 -> if (isHighBitrate) (if (fps >= 60) 24_000_000 else 16_000_000) else (if (fps >= 60) 13_000_000 else 9_000_000)
            longSide >= 1800 -> if (isHighBitrate) (if (fps >= 60) 15_000_000 else 10_000_000) else (if (fps >= 60) 8_000_000 else 5_500_000)
            else -> if (isHighBitrate) (if (fps >= 60) 9_000_000 else 6_000_000) else (if (fps >= 60) 5_000_000 else 3_500_000)
        }

        return VideoConfig(width = w, height = h, fps = fps, bitrate = bitrate)
    }

    private fun findAvcVideoCapabilities(): MediaCodecInfo.VideoCapabilities? {
        val list = MediaCodecList(MediaCodecList.REGULAR_CODECS)
        for (info in list.codecInfos) {
            if (!info.isEncoder) continue
            if (info.supportedTypes.any { it.equals(VIDEO_MIME, ignoreCase = true) }) {
                return try {
                    info.getCapabilitiesForType(VIDEO_MIME).videoCapabilities
                } catch (_: Exception) {
                    null
                }
            }
        }
        return null
    }

    @SuppressLint("MissingPermission")
    private fun initInternalAudioRecord(bufferSize: Int): AudioRecord? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            onWarning("الصوت الداخلي يتطلب Android 10 أو أحدث")
            return null
        }
        for (attempt in 1..AUDIO_INIT_RETRY_COUNT) {
            var rec: AudioRecord? = null
            try {
                val captureConfig = AudioPlaybackCaptureConfiguration.Builder(mediaProjection)
                    .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
                    .addMatchingUsage(AudioAttributes.USAGE_GAME)
                    .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
                    .build()
                val format = AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(SAMPLE_RATE)
                    .setChannelMask(AudioFormat.CHANNEL_IN_MONO)
                    .build()
                rec = AudioRecord.Builder()
                    .setAudioFormat(format)
                    .setBufferSizeInBytes(bufferSize)
                    .setAudioPlaybackCaptureConfig(captureConfig)
                    .build()
                if (rec.state == AudioRecord.STATE_INITIALIZED) {
                    return rec
                }
                Log.w(TAG, "Internal AudioRecord not initialized (attempt $attempt/$AUDIO_INIT_RETRY_COUNT, state=${rec.state})")
                rec.release()
                rec = null
            } catch (e: Exception) {
                Log.w(TAG, "Internal audio capture init failed (attempt $attempt/$AUDIO_INIT_RETRY_COUNT)", e)
                try {
                    rec?.release()
                } catch (_: Exception) {
                }
                rec = null
            }
            if (attempt < AUDIO_INIT_RETRY_COUNT) {
                try {
                    Thread.sleep(AUDIO_INIT_RETRY_DELAY_MS)
                } catch (_: InterruptedException) {
                    break
                }
            }
        }
        onWarning("تعذر تهيئة التقاط الصوت الداخلي — تأكد من عدم حظر الصوت في التطبيق الحالي")
        return null
    }

    @SuppressLint("MissingPermission")
    private fun initMicAudioRecord(bufferSize: Int): AudioRecord? {
        for (attempt in 1..AUDIO_INIT_RETRY_COUNT) {
            var rec: AudioRecord? = null
            try {
                rec = AudioRecord(
                    MediaRecorder.AudioSource.MIC,
                    SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    bufferSize,
                )
                if (rec.state == AudioRecord.STATE_INITIALIZED) {
                    return rec
                }
                Log.w(TAG, "Mic AudioRecord not initialized (attempt $attempt/$AUDIO_INIT_RETRY_COUNT, state=${rec.state})")
                rec.release()
                rec = null
            } catch (e: Exception) {
                Log.w(TAG, "Mic AudioRecord init failed (attempt $attempt/$AUDIO_INIT_RETRY_COUNT)", e)
                try {
                    rec?.release()
                } catch (_: Exception) {
                }
                rec = null
            }
            if (attempt < AUDIO_INIT_RETRY_COUNT) {
                try {
                    Thread.sleep(AUDIO_INIT_RETRY_DELAY_MS)
                } catch (_: InterruptedException) {
                    break
                }
            }
        }
        onWarning("تعذر تهيئة الميكروفون")
        return null
    }

    @SuppressLint("MissingPermission")
    fun prepare() {
        try {
            val cfg = resolvedConfig

            // 1. Configure Video Encoder (H.264)
            val videoFormat = MediaFormat.createVideoFormat(VIDEO_MIME, cfg.width, cfg.height).apply {
                setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
                setInteger(MediaFormat.KEY_BIT_RATE, cfg.bitrate)
                setInteger(MediaFormat.KEY_FRAME_RATE, cfg.fps)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
            }
            videoEncoder = MediaCodec.createEncoderByType(VIDEO_MIME).apply {
                configure(videoFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                inputSurface = createInputSurface()
            }

            // 2. Configure Audio Capture (if enabled and supported)
            val wantMic = audioMode == "mic" || audioMode == "both"
            val wantInternal = audioMode == "internal" || audioMode == "both"

            if (wantMic || wantInternal) {
                if (!hasRecordAudioPermission) {
                    onWarning("صلاحية الميكروفون مطلوبة لتسجيل الصوت — سيتم التسجيل بدون صوت")
                } else {
                    val minBuf = AudioRecord.getMinBufferSize(
                        SAMPLE_RATE,
                        AudioFormat.CHANNEL_IN_MONO,
                        AudioFormat.ENCODING_PCM_16BIT,
                    ).coerceAtLeast(4096)
                    val bufferSize = minBuf * 2

                    if (wantInternal) {
                        internalRecord = initInternalAudioRecord(bufferSize)
                    }
                    if (wantMic) {
                        micRecord = initMicAudioRecord(bufferSize)
                    }

                    if (micRecord != null || internalRecord != null) {
                        try {
                            val audioFormat = MediaFormat.createAudioFormat(AUDIO_MIME, SAMPLE_RATE, CHANNEL_COUNT).apply {
                                setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                                setInteger(MediaFormat.KEY_BIT_RATE, AUDIO_BITRATE)
                                setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, bufferSize)
                            }
                            audioEncoder = MediaCodec.createEncoderByType(AUDIO_MIME).apply {
                                configure(audioFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                            }
                            expectAudioTrack = true
                        } catch (e: Exception) {
                            Log.w(TAG, "AAC encoder init failed", e)
                            releaseAudioRecords()
                            onWarning("تعذر تشغيل مشفّر الصوت — سيتم التسجيل بدون صوت")
                        }
                    }
                }
            }

            // 3. Configure MediaMuxer
            muxer = if (outputFd != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                MediaMuxer(outputFd, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            } else {
                MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            }
        } catch (e: Exception) {
            cleanup()
            throw e
        }
    }

    fun start() {
        if (!running.compareAndSet(false, true)) return
        paused.set(false)
        startMonoUs = System.nanoTime() / 1000L
        totalPausedUs = 0L
        firstVideoPtsUs = -1L
        lastVideoPtsUs = 0L
        lastAudioPtsUs = 0L

        if (expectAudioTrack) {
            try {
                audioEncoder?.start()
                internalRecord?.let { rec ->
                    if (rec.state == AudioRecord.STATE_INITIALIZED) {
                        rec.startRecording()
                    }
                }
                micRecord?.let { rec ->
                    if (rec.state == AudioRecord.STATE_INITIALIZED) {
                        rec.startRecording()
                    }
                }
                val intActive = internalRecord?.recordingState == AudioRecord.RECORDSTATE_RECORDING
                val micActive = micRecord?.recordingState == AudioRecord.RECORDSTATE_RECORDING
                if (!intActive && !micActive) {
                    Log.w(TAG, "No AudioRecord entered RECORDSTATE_RECORDING; falling back to video-only")
                    synchronized(muxerLock) {
                        audioTrackFailed = true
                    }
                    releaseAudioRecords()
                    onWarning("تعذر بدء تسجيل الصوت — سيتم تسجيل الفيديو فقط")
                }
            } catch (e: Exception) {
                Log.w(TAG, "Failed starting audio pipeline; falling back to video-only", e)
                synchronized(muxerLock) {
                    audioTrackFailed = true
                }
                releaseAudioRecords()
                onWarning("تعذر بدء تسجيل الصوت — سيتم تسجيل الفيديو فقط")
            }
        }

        videoEncoder?.start()

        // Start audio thread first so the AAC track registers quickly with MediaMuxer.
        if (expectAudioTrack && !audioTrackFailed) {
            audioThread = Thread({ encodeAndDrainAudioLoop() }, "VeSec-AudioEncoder").apply { start() }
        }
        videoThread = Thread({ drainVideoLoop() }, "VeSec-VideoEncoder").apply { start() }
    }

    fun pause() {
        if (!running.get()) return
        if (paused.compareAndSet(false, true)) {
            pauseStartMonoUs = System.nanoTime() / 1000L
        }
    }

    fun resume() {
        if (!running.get()) return
        if (paused.compareAndSet(true, false)) {
            val delta = (System.nanoTime() / 1000L) - pauseStartMonoUs
            if (delta > 0L) {
                totalPausedUs += delta
            }
        }
    }

    fun stopAndRelease() {
        if (!running.compareAndSet(true, false)) {
            cleanup()
            return
        }
        if (paused.compareAndSet(true, false)) {
            val delta = (System.nanoTime() / 1000L) - pauseStartMonoUs
            if (delta > 0L) totalPausedUs += delta
        }

        try {
            videoEncoder?.signalEndOfInputStream()
        } catch (_: Exception) {
        }

        try {
            videoThread?.join(2500L)
        } catch (_: InterruptedException) {
        }
        try {
            audioThread?.join(2500L)
        } catch (_: InterruptedException) {
        }
        videoThread = null
        audioThread = null

        synchronized(muxerLock) {
            if (muxerStarted) {
                try {
                    muxer?.stop()
                } catch (e: Exception) {
                    Log.w(TAG, "Muxer stop warning", e)
                }
            }
            muxerStarted = false
        }

        cleanup()
    }

    private fun tryStartMuxerLocked() {
        if (muxerStarted) return
        val hasVideo = videoTrackIndex >= 0
        val hasAudio = audioTrackIndex >= 0
        val ready = hasVideo && (!expectAudioTrack || hasAudio || audioTrackFailed)
        if (ready) {
            muxer?.start()
            muxerStarted = true
            muxerLock.notifyAll()
        }
    }

    private fun waitForMuxerStart(timeoutMs: Long) {
        val deadline = System.currentTimeMillis() + timeoutMs
        synchronized(muxerLock) {
            while (!muxerStarted && running.get()) {
                val remaining = deadline - System.currentTimeMillis()
                if (remaining <= 0L) break
                try {
                    muxerLock.wait(remaining)
                } catch (_: InterruptedException) {
                    break
                }
            }
        }
    }

    private fun drainVideoLoop() {
        val encoder = videoEncoder ?: return
        val bufferInfo = MediaCodec.BufferInfo()

        while (true) {
            val outputIndex = try {
                encoder.dequeueOutputBuffer(bufferInfo, TIMEOUT_US)
            } catch (e: Exception) {
                Log.w(TAG, "Video dequeueOutputBuffer failed", e)
                break
            }

            when {
                outputIndex == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!running.get()) break
                }
                outputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    synchronized(muxerLock) {
                        if (videoTrackIndex < 0) {
                            videoTrackIndex = muxer?.addTrack(encoder.outputFormat) ?: -1
                            tryStartMuxerLocked()
                        }
                    }
                }
                outputIndex >= 0 -> {
                    val encodedData = encoder.getOutputBuffer(outputIndex)
                    val isConfig = (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0
                    val isEos = (bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0

                    if (!isConfig && encodedData != null && bufferInfo.size > 0 && !paused.get()) {
                        if (!muxerStarted) {
                            waitForMuxerStart(AUDIO_START_GRACE_MS)
                            synchronized(muxerLock) {
                                if (!muxerStarted && videoTrackIndex >= 0 && !audioTrackFailed) {
                                    Log.w(TAG, "Audio track did not register within ${AUDIO_START_GRACE_MS}ms; starting video-only")
                                    audioTrackFailed = true
                                    tryStartMuxerLocked()
                                    onWarning("لم يستجب مسار الصوت — سيتم تسجيل الفيديو فقط")
                                }
                            }
                        }

                        if (firstVideoPtsUs < 0L) {
                            firstVideoPtsUs = bufferInfo.presentationTimeUs
                        }
                        var adjPts = bufferInfo.presentationTimeUs - firstVideoPtsUs - totalPausedUs
                        if (adjPts <= lastVideoPtsUs && lastVideoPtsUs > 0L) {
                            adjPts = lastVideoPtsUs + 1_000L
                        }
                        lastVideoPtsUs = adjPts
                        bufferInfo.presentationTimeUs = adjPts

                        synchronized(muxerLock) {
                            if (muxerStarted && videoTrackIndex >= 0) {
                                encodedData.position(bufferInfo.offset)
                                encodedData.limit(bufferInfo.offset + bufferInfo.size)
                                muxer?.writeSampleData(videoTrackIndex, encodedData, bufferInfo)
                            }
                        }
                    }

                    encoder.releaseOutputBuffer(outputIndex, false)
                    if (isEos) break
                }
            }
        }
    }

    private fun encodeAndDrainAudioLoop() {
        val encoder = audioEncoder ?: return
        val bufferInfo = MediaCodec.BufferInfo()
        val chunkShorts = 1024
        val internalBuf = ShortArray(chunkShorts)
        val micBuf = ShortArray(chunkShorts)
        val mixBuf = ShortArray(chunkShorts)
        val byteBuf = ByteArray(chunkShorts * 2)
        val shortBuffer = ByteBuffer.wrap(byteBuf).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()

        try {
            while (running.get()) {
                if (paused.get()) {
                    try {
                        Thread.sleep(20L)
                    } catch (_: InterruptedException) {
                        break
                    }
                    continue
                }

                val intRead = if (micRecord != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    internalRecord?.read(internalBuf, 0, chunkShorts, AudioRecord.READ_NON_BLOCKING) ?: 0
                } else {
                    internalRecord?.read(internalBuf, 0, chunkShorts) ?: 0
                }
                val micRead = micRecord?.read(micBuf, 0, chunkShorts) ?: 0
                var sampleCount = maxOf(intRead.coerceAtLeast(0), micRead.coerceAtLeast(0))

                if (sampleCount > 0) {
                    for (i in 0 until sampleCount) {
                        val sInt = if (i < intRead) internalBuf[i].toInt() else 0
                        val sMic = if (i < micRead) micBuf[i].toInt() else 0
                        mixBuf[i] = (sInt + sMic).coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
                    }
                } else if (audioTrackIndex < 0) {
                    // Kick-start AAC MediaCodec with silence so INFO_OUTPUT_FORMAT_CHANGED fires
                    // immediately even when the foreground app is silent at recording start.
                    mixBuf.fill(0)
                    sampleCount = chunkShorts
                    try {
                        Thread.sleep(10L)
                    } catch (_: InterruptedException) {
                        break
                    }
                }

                if (sampleCount > 0) {
                    shortBuffer.clear()
                    shortBuffer.put(mixBuf, 0, sampleCount)
                    val bytesToFeed = sampleCount * 2

                    val inIndex = try {
                        encoder.dequeueInputBuffer(TIMEOUT_US)
                    } catch (_: Exception) {
                        break
                    }
                    if (inIndex >= 0) {
                        val inputBuffer = encoder.getInputBuffer(inIndex)
                        if (inputBuffer != null) {
                            inputBuffer.clear()
                            inputBuffer.put(byteBuf, 0, bytesToFeed)
                            var ptsUs = (System.nanoTime() / 1000L) - startMonoUs - totalPausedUs
                            if (ptsUs <= lastAudioPtsUs && lastAudioPtsUs > 0L) {
                                ptsUs = lastAudioPtsUs + 1_000L
                            }
                            lastAudioPtsUs = ptsUs
                            encoder.queueInputBuffer(inIndex, 0, bytesToFeed, ptsUs, 0)
                        }
                    }
                }

                drainAudioOutput(encoder, bufferInfo, endOfStream = false)
            }

            // Send EOS to audio encoder so final buffered AAC frames flush cleanly.
            try {
                val inIndex = encoder.dequeueInputBuffer(TIMEOUT_US)
                if (inIndex >= 0) {
                    encoder.queueInputBuffer(inIndex, 0, 0, lastAudioPtsUs + 1_000L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                }
                drainAudioOutput(encoder, bufferInfo, endOfStream = true)
            } catch (_: Exception) {
            }
        } finally {
            synchronized(muxerLock) {
                if (audioTrackIndex < 0 && !muxerStarted) {
                    audioTrackFailed = true
                    tryStartMuxerLocked()
                    muxerLock.notifyAll()
                }
            }
            releaseAudioRecords()
        }
    }

    private fun drainAudioOutput(encoder: MediaCodec, bufferInfo: MediaCodec.BufferInfo, endOfStream: Boolean) {
        var attempts = 0
        while (true) {
            val outIndex = try {
                encoder.dequeueOutputBuffer(bufferInfo, if (endOfStream) TIMEOUT_US else 0L)
            } catch (_: Exception) {
                break
            }
            when {
                outIndex == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!endOfStream || attempts++ > 15) break
                }
                outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    synchronized(muxerLock) {
                        if (audioTrackIndex < 0 && !audioTrackFailed) {
                            audioTrackIndex = muxer?.addTrack(encoder.outputFormat) ?: -1
                            tryStartMuxerLocked()
                        }
                    }
                }
                outIndex >= 0 -> {
                    val encodedData = encoder.getOutputBuffer(outIndex)
                    val isConfig = (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0
                    val isEos = (bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                    if (!isConfig && encodedData != null && bufferInfo.size > 0 && !paused.get()) {
                        synchronized(muxerLock) {
                            if (muxerStarted && audioTrackIndex >= 0) {
                                encodedData.position(bufferInfo.offset)
                                encodedData.limit(bufferInfo.offset + bufferInfo.size)
                                muxer?.writeSampleData(audioTrackIndex, encodedData, bufferInfo)
                            }
                        }
                    }
                    encoder.releaseOutputBuffer(outIndex, false)
                    if (isEos) break
                }
            }
        }
    }

    private fun releaseAudioRecords() {
        try {
            internalRecord?.stop()
        } catch (_: Exception) {
        }
        try {
            internalRecord?.release()
        } catch (_: Exception) {
        }
        internalRecord = null

        try {
            micRecord?.stop()
        } catch (_: Exception) {
        }
        try {
            micRecord?.release()
        } catch (_: Exception) {
        }
        micRecord = null
    }

    private fun cleanup() {
        releaseAudioRecords()
        try {
            videoEncoder?.flush()
        } catch (_: Exception) {
        }
        try {
            videoEncoder?.stop()
        } catch (_: Exception) {
        }
        try {
            videoEncoder?.release()
        } catch (_: Exception) {
        }
        videoEncoder = null

        try {
            audioEncoder?.flush()
        } catch (_: Exception) {
        }
        try {
            audioEncoder?.stop()
        } catch (_: Exception) {
        }
        try {
            audioEncoder?.release()
        } catch (_: Exception) {
        }
        audioEncoder = null

        try {
            inputSurface?.release()
        } catch (_: Exception) {
        }
        inputSurface = null

        try {
            muxer?.release()
        } catch (_: Exception) {
        }
        muxer = null
    }
}
