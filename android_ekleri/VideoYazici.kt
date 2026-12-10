// Derleme sırasında tools/android_yamala.py bu dosyayı MainActivity.kt'nin yanına kopyalar.
package com.ornek.egitim_asistani

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * JPEG karelerinden H.264 MP4 (soru videosu: saniyede iki kare; deneme çekimi: saniyede sekiz kare). Windows'taki sk/video.py ve eski
 * iPhone'daki VideoRecorder ile aynı bit hızı formülü: genişlik x yükseklik x kare hızı x 0,28 (250 kbit/sn ile üst sınır arasında).
 * Kareler sırayla açılır (bellekte birikmez); YUV 4:2:0'a çevrilip kodlayıcıya verilir, zaman damgası kare sırasından hesaplanır.
 */
object VideoYazici {

    /** Dönüş: yazılan bayt sayısı (0: yazılamadı; çekim o zaman yalnız fotoğrafla gider). */
    fun yaz(kareler: List<ByteArray>?, yollar: List<String>?, fps: Double, enCokBit: Int, enCokKenar: Int, cikti: String): Long {
        val sayi = kareler?.size ?: yollar?.size ?: 0
        if (sayi == 0 || fps <= 0.0) return 0
        var sira = 0
        fun sonraki(): Bitmap? {
            while (sira < sayi) {
                val i = sira++
                val bmp = try {
                    if (kareler != null) BitmapFactory.decodeByteArray(kareler[i], 0, kareler[i].size)
                    else BitmapFactory.decodeFile(yollar!![i])
                } catch (e: Throwable) {
                    null
                }
                if (bmp != null) return bmp
            }
            return null
        }

        val ilk = sonraki() ?: return 0
        val olcek = min(1.0, enCokKenar.toDouble() / max(ilk.width, ilk.height))
        val w = max(2, (ilk.width * olcek).toInt() / 2 * 2)
        val h = max(2, (ilk.height * olcek).toInt() / 2 * 2)
        val bit = (w.toDouble() * h * fps * 0.28).coerceIn(250_000.0, max(250_000, enCokBit).toDouble()).toInt()
        val mime = MediaFormat.MIMETYPE_VIDEO_AVC
        val format = MediaFormat.createVideoFormat(mime, w, h).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            setInteger(MediaFormat.KEY_BIT_RATE, bit)
            setInteger(MediaFormat.KEY_FRAME_RATE, max(1, fps.roundToInt()))
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        File(cikti).delete()
        val codec = try {
            MediaCodec.createEncoderByType(mime)
        } catch (e: Throwable) {
            return 0
        }
        var muxer: MediaMuxer? = null
        var yazildi = 0
        try {
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            muxer = MediaMuxer(cikti, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            var iz = -1
            var basladi = false
            val bilgi = MediaCodec.BufferInfo()
            var bekleyen: Bitmap? = ilk
            var kare = 0L
            var girdiBitti = false
            var ciktiBitti = false
            val piksel = IntArray(w * h)
            var bosTur = 0
            while (!ciktiBitti) {
                var ilerledi = false
                if (!girdiBitti) {
                    val gi = codec.dequeueInputBuffer(10_000)
                    if (gi >= 0) {
                        ilerledi = true
                        val bmp = bekleyen ?: sonraki()
                        bekleyen = null
                        val zaman = (kare * 1_000_000.0 / fps).toLong()
                        if (bmp == null) {
                            codec.queueInputBuffer(gi, 0, 0, zaman, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            girdiBitti = true
                        } else {
                            val olcekli = if (bmp.width == w && bmp.height == h) bmp else Bitmap.createScaledBitmap(bmp, w, h, true)
                            olcekli.getPixels(piksel, 0, w, 0, 0, w, h)
                            if (olcekli !== bmp) olcekli.recycle()
                            bmp.recycle()
                            val resim = codec.getInputImage(gi) ?: throw IllegalStateException("kodlayıcı görüntü vermedi")
                            doldur(resim, piksel, w, h)
                            codec.queueInputBuffer(gi, 0, w * h * 3 / 2, zaman, 0)
                            kare++
                        }
                    }
                }
                val ci = codec.dequeueOutputBuffer(bilgi, 10_000)
                if (ci == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    ilerledi = true
                    iz = muxer.addTrack(codec.outputFormat)
                    muxer.start()
                    basladi = true
                } else if (ci >= 0) {
                    ilerledi = true
                    val veri = codec.getOutputBuffer(ci)
                    if (bilgi.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) bilgi.size = 0
                    if (veri != null && bilgi.size > 0 && basladi) {
                        veri.position(bilgi.offset)
                        veri.limit(bilgi.offset + bilgi.size)
                        muxer.writeSampleData(iz, veri, bilgi)
                        yazildi++
                    }
                    codec.releaseOutputBuffer(ci, false)
                    if (bilgi.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) ciktiBitti = true
                }
                bosTur = if (ilerledi) 0 else bosTur + 1
                if (bosTur > 1000) throw IllegalStateException("kodlayıcı ilerlemiyor") // ≈20 sn hiçbir şey olmadı
            }
            if (basladi) muxer.stop()
        } catch (e: Throwable) {
            yazildi = 0
        } finally {
            try {
                codec.stop()
            } catch (e: Throwable) {
            }
            codec.release()
            try {
                muxer?.release()
            } catch (e: Throwable) {
            }
        }
        val dosya = File(cikti)
        if (yazildi == 0) {
            dosya.delete()
            return 0
        }
        return if (dosya.exists()) dosya.length() else 0
    }

    /** ARGB pikselleri kodlayıcının YUV 4:2:0 görüntüsüne yazar (BT.601, dar aralık; satır ve piksel adımlarına uyarak). */
    private fun doldur(resim: Image, piksel: IntArray, w: Int, h: Int) {
        val y = resim.planes[0]
        val u = resim.planes[1]
        val v = resim.planes[2]
        val yb = y.buffer
        val ub = u.buffer
        val vb = v.buffer
        val ySatir = ByteArray(w)
        for (r in 0 until h) {
            val o = r * w
            for (c in 0 until w) {
                val p = piksel[o + c]
                val R = (p shr 16) and 0xff
                val G = (p shr 8) and 0xff
                val B = p and 0xff
                ySatir[c] = (((66 * R + 129 * G + 25 * B + 128) shr 8) + 16).toByte()
            }
            if (y.pixelStride == 1) {
                yb.position(r * y.rowStride)
                yb.put(ySatir, 0, w)
            } else {
                for (c in 0 until w) yb.put(r * y.rowStride + c * y.pixelStride, ySatir[c])
            }
        }
        for (r in 0 until h / 2) {
            for (c in 0 until w / 2) {
                val p = piksel[(2 * r) * w + 2 * c]
                val R = (p shr 16) and 0xff
                val G = (p shr 8) and 0xff
                val B = p and 0xff
                val U = (((-38 * R - 74 * G + 112 * B + 128) shr 8) + 128).toByte()
                val V = (((112 * R - 94 * G - 18 * B + 128) shr 8) + 128).toByte()
                ub.put(r * u.rowStride + c * u.pixelStride, U)
                vb.put(r * v.rowStride + c * v.pixelStride, V)
            }
        }
    }
}
