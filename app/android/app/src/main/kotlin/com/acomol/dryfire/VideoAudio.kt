package com.acomol.dryfire

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.ByteArrayOutputStream
import java.nio.ByteOrder

/** Достаёт звук из видеофайла: один канал, 16 бит. */
object VideoAudio {
    private fun track(e: MediaExtractor, kind: String): Int? =
        (0 until e.trackCount).firstOrNull {
            e.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith(kind) == true
        }

    /** Время первого кадра: от него же считают время кадры в [VideoFrames]. */
    private fun videoStartUs(path: String): Long {
        val e = MediaExtractor()
        try {
            e.setDataSource(path)
            e.selectTrack(track(e, "video/") ?: return 0)
            var first = Long.MAX_VALUE
            // Кадры лежат не по порядку показа, поэтому смотрим несколько первых.
            for (i in 0 until 30) {
                if (e.sampleTime < 0) break
                first = minOf(first, e.sampleTime)
                if (!e.advance()) break
            }
            return if (first == Long.MAX_VALUE) 0 else first
        } finally {
            e.release()
        }
    }

    fun pcm(path: String, fromMs: Int, lengthMs: Int): Map<String, Any> {
        val empty = mapOf("pcm" to ByteArray(0), "sampleRate" to 44100, "startMs" to 0.0)
        val zeroUs = videoStartUs(path)
        val fromUs = zeroUs + fromMs * 1000L
        val toUs = fromUs + lengthMs * 1000L
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            extractor.setDataSource(path)
            val index = track(extractor, "audio/") ?: return empty
            extractor.selectTrack(index)
            extractor.seekTo(fromUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            val format = extractor.getTrackFormat(index)
            codec = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
            codec.configure(format, null, null, 0)
            codec.start()

            var rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            var channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            val out = ByteArrayOutputStream()
            val info = MediaCodec.BufferInfo()
            var startUs = -1L
            var inputDone = false
            var idle = 0
            while (idle < 500) {
                if (!inputDone) {
                    val i = codec.dequeueInputBuffer(10_000)
                    if (i >= 0) {
                        val size = extractor.readSampleData(codec.getInputBuffer(i)!!, 0)
                        if (size < 0 || extractor.sampleTime > toUs) {
                            codec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            codec.queueInputBuffer(i, 0, size, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
                val o = codec.dequeueOutputBuffer(info, 10_000)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    val f = codec.outputFormat
                    rate = f.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    channels = f.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    val encoding = if (f.containsKey(MediaFormat.KEY_PCM_ENCODING))
                        f.getInteger(MediaFormat.KEY_PCM_ENCODING) else AudioFormat.ENCODING_PCM_16BIT
                    check(encoding == AudioFormat.ENCODING_PCM_16BIT) { "Неизвестный вид звука" }
                } else if (o >= 0) {
                    idle = 0
                    if (info.size > 0) {
                        if (startUs < 0) startUs = info.presentationTimeUs
                        val samples = codec.getOutputBuffer(o)!!
                            .apply { position(info.offset); limit(info.offset + info.size) }
                            .slice().order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                        repeat(samples.remaining() / channels) {
                            var sum = 0
                            repeat(channels) { sum += samples.get() }
                            val v = sum / channels
                            out.write(v and 0xff)
                            out.write((v shr 8) and 0xff)
                        }
                    }
                    codec.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                } else {
                    idle++
                }
            }
            if (startUs < 0) return empty
            return mapOf(
                "pcm" to out.toByteArray(),
                "sampleRate" to rate,
                "startMs" to (startUs - zeroUs) / 1000.0,
            )
        } finally {
            codec?.release()
            extractor.release()
        }
    }
}
