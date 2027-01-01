package com.acomol.dryfire

import android.graphics.Bitmap
import android.graphics.Matrix
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import java.nio.ByteBuffer
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Достаёт кадры из видеофайла подряд: так быстрее, чем искать каждый по времени. */
object VideoFrames {
    /** Время каждого кадра в миллисекундах, в порядке показа. */
    fun times(path: String): LongArray {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(path)
            val track = (0 until extractor.trackCount).firstOrNull {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)
                    ?.startsWith("video/") == true
            } ?: throw IllegalArgumentException("В файле нет видео")
            extractor.selectTrack(track)
            val times = ArrayList<Long>()
            while (extractor.sampleTime >= 0) {
                times.add(extractor.sampleTime)
                if (!extractor.advance()) break
            }
            times.sort()
            val first = times.firstOrNull() ?: 0L
            return LongArray(times.size) { (times[it] - first) / 1000 }
        } finally {
            extractor.release()
        }
    }

    /** Кадры [start], [start]+[step]... в RGBA, длинная сторона не больше [maxSide]. */
    fun frames(path: String, start: Int, count: Int, step: Int, maxSide: Int): List<Map<String, Any>> {
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(path)
            fun meta(key: Int) = retriever.extractMetadata(key)?.toIntOrNull()
            val w = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH) ?: 1920
            val h = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT) ?: 1080
            val rotation = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION) ?: 0
            val total = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_FRAME_COUNT)
                ?: throw IllegalArgumentException("Число кадров неизвестно")
            // Полные кадры занимают много памяти, поэтому берём их небольшими порциями.
            val batch = max(1, min(12, 60_000_000 / (w * h * 4)))
            val out = ArrayList<Map<String, Any>>()
            val last = min(total, start + count * step)
            var index = start
            while (index < last) {
                val n = min(batch, last - index)
                retriever.getFramesAtIndex(index, n).forEachIndexed { i, bitmap ->
                    if ((index + i - start) % step == 0) {
                        out.add(pack(bitmap, index + i, w, h, rotation, maxSide))
                    }
                    bitmap.recycle()
                }
                index += n
            }
            return out
        } finally {
            retriever.release()
        }
    }

    private fun pack(
        source: Bitmap, index: Int, w: Int, h: Int, rotation: Int, maxSide: Int,
    ): Map<String, Any> {
        val scale = min(1f, maxSide.toFloat() / max(source.width, source.height))
        val matrix = Matrix().apply { postScale(scale, scale) }
        // Если система не повернула кадр сама, поворачиваем здесь.
        val sideways = rotation % 180 != 0
        if (sideways && w != h && (source.width > source.height) == (w > h)) {
            matrix.postRotate(rotation.toFloat())
        }
        val scaled = Bitmap.createBitmap(source, 0, 0, source.width, source.height, matrix, true)
        val rgba = if (scaled.config == Bitmap.Config.ARGB_8888) scaled
        else scaled.copy(Bitmap.Config.ARGB_8888, false)
        val bytes = ByteArray(rgba.width * rgba.height * 4)
        // Строки в памяти Bitmap могут быть длиннее ширины кадра.
        if (rgba.rowBytes == rgba.width * 4) {
            rgba.copyPixelsToBuffer(ByteBuffer.wrap(bytes))
        } else {
            val padded = ByteArray(rgba.rowBytes * rgba.height)
            rgba.copyPixelsToBuffer(ByteBuffer.wrap(padded))
            for (y in 0 until rgba.height) {
                System.arraycopy(padded, y * rgba.rowBytes, bytes, y * rgba.width * 4, rgba.width * 4)
            }
        }
        val map = mapOf("index" to index, "width" to rgba.width, "height" to rgba.height, "rgba" to bytes)
        if (rgba !== scaled) rgba.recycle()
        if (scaled !== source) scaled.recycle()
        return map
    }
}
