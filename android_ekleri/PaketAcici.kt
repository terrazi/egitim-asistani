// Derleme sırasında tools/android_yamala.py bu dosyayı MainActivity.kt'nin
// yanına kopyalar. Android'e bağımlı değildir (yalnızca java.io).
package com.ornek.egitim_asistani

import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream

/**
 * Model paketini (USTAR tar; parçalı olabilir) akış hâlinde açar.
 * Dosyalar belleğe tümüyle alınmaz: 1 MB'lık tamponla doğrudan diske yazılır.
 * Her dosya önce ".part" adıyla yazılır, tamamlanınca asıl adını alır.
 */
class PaketAcici(
    private val hedef: File,
    private val ilerleme: (okunan: Long) -> Unit = {},
) {
    /** Açılan dosya sayısı ve manifest.json içeriği. */
    data class Sonuc(val dosyaSayisi: Int, val manifest: String?)

    @Volatile var iptal = false

    fun ac(girdi: InputStream): Sonuc {
        hedef.mkdirs()
        val kok = hedef.canonicalPath
        val baslik = ByteArray(512)
        val tampon = ByteArray(1 shl 20)
        var okunan = 0L
        var sonBildirim = 0L
        var sayi = 0
        var manifest: String? = null

        while (true) {
            if (iptal) throw IOException("İptal edildi")
            if (!tamOku(girdi, baslik)) break
            okunan += 512
            if (baslik.all { it.toInt() == 0 }) break // arşiv sonu
            val ad = alan(baslik, 0, 100)
            val onEk = alan(baslik, 345, 155)
            val boyut = sekizlik(baslik, 124, 12)
            val tur = baslik[156].toInt()
            val dolgu = (boyut + 511) / 512 * 512 - boyut
            val yol = guvenliYol(if (onEk.isEmpty()) ad else "$onEk/$ad")

            if (yol != null && (tur == '0'.code || tur == 0)) {
                val cikti = File(hedef, yol)
                if (!cikti.canonicalPath.startsWith(kok)) throw IOException("Geçersiz yol: $yol")
                cikti.parentFile?.mkdirs()
                val gecici = File(cikti.path + ".part")
                FileOutputStream(gecici).use { o ->
                    var kalan = boyut
                    while (kalan > 0) {
                        if (iptal) throw IOException("İptal edildi")
                        val n = girdi.read(tampon, 0, minOf(tampon.size.toLong(), kalan).toInt())
                        if (n < 0) throw IOException("Paket eksik: $yol (eksik parça olabilir)")
                        o.write(tampon, 0, n)
                        kalan -= n
                        okunan += n
                        if (okunan - sonBildirim >= 8L * 1024 * 1024) {
                            sonBildirim = okunan
                            ilerleme(okunan)
                        }
                    }
                }
                if (cikti.exists()) cikti.delete()
                if (!gecici.renameTo(cikti)) throw IOException("Yazılamadı: $yol")
                if (yol == "manifest.json") manifest = cikti.readText(Charsets.UTF_8)
                sayi++
            } else {
                if (yol != null && tur == '5'.code) File(hedef, yol).mkdirs()
                atla(girdi, boyut)
                okunan += boyut
            }
            atla(girdi, dolgu)
            okunan += dolgu
        }
        ilerleme(okunan)
        return Sonuc(sayi, manifest)
    }

    companion object {
        /** Tamponu tamamen doldurur; akış en başta bittiyse false döner. */
        fun tamOku(girdi: InputStream, tampon: ByteArray): Boolean {
            var dolu = 0
            while (dolu < tampon.size) {
                val n = girdi.read(tampon, dolu, tampon.size - dolu)
                if (n < 0) {
                    if (dolu == 0) return false
                    throw IOException("Paket beklenmedik şekilde bitti")
                }
                dolu += n
            }
            return true
        }

        fun atla(girdi: InputStream, miktar: Long) {
            var kalan = miktar
            val cop = ByteArray(8192)
            while (kalan > 0) {
                val n = girdi.read(cop, 0, minOf(cop.size.toLong(), kalan).toInt())
                if (n < 0) throw IOException("Paket beklenmedik şekilde bitti")
                kalan -= n
            }
        }

        fun alan(b: ByteArray, bas: Int, uzunluk: Int): String {
            var son = bas
            while (son < bas + uzunluk && b[son].toInt() != 0) son++
            return String(b, bas, son - bas, Charsets.UTF_8).trim()
        }

        fun sekizlik(b: ByteArray, bas: Int, uzunluk: Int): Long {
            val s = alan(b, bas, uzunluk).replace(" ", "")
            return if (s.isEmpty()) 0L else s.toLong(8)
        }

        fun guvenliYol(yol: String): String? {
            var s = yol.replace('\\', '/')
            while (s.startsWith("./")) s = s.substring(2)
            s = s.trimEnd('/')
            if (s.isEmpty() || s.startsWith("/") || s.split('/').contains("..")) return null
            return s
        }
    }
}
