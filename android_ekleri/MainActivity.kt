// Derleme sırasında tools/android_yamala.py bu dosyayı
// android/app/src/main/kotlin/com/ornek/egitim_asistani/MainActivity.kt
// konumuna kopyalar.
package com.ornek.egitim_asistani

import android.app.ActivityManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.StatFs
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedInputStream
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.SequenceInputStream
import java.util.Collections

class MainActivity : FlutterActivity() {

    private val audio by lazy { getSystemService(Context.AUDIO_SERVICE) as AudioManager }

    private var channel: MethodChannel? = null
    private var pendingPick: MethodChannel.Result? = null
    private var pendingPack: MethodChannel.Result? = null
    @Volatile private var packAcici: PaketAcici? = null

    /** Programı kim açtı (günlük için): açan paket (ana ekran, Samsung Rutinler…), son uygulamalardan mı. */
    @Volatile private var launchInfo: Map<String, Any> = emptyMap()

    @Volatile private var playToken = 0
    @Volatile private var activeTrack: AudioTrack? = null

    /** Çalan ses "yalnız kulaklık" kuralıyla mı çalıyor (kulaklık koparsa hemen kesilir; hoparlöre düşmez). */
    @Volatile private var headphonesOnlyPlaying = false

    /** Kulaklık çıkınca Android ses hoparlöre dönmeden önce bu yayını gönderir (ACTION_AUDIO_BECOMING_NOISY). */
    private val noisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY && headphonesOnlyPlaying) stopPlayback()
        }
    }

    companion object {
        private const val PICK_DOCUMENT = 4711
        private const val PICK_PACK = 4712
        private val DOCUMENT_TYPES = arrayOf(
            "application/pdf",
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            "text/plain",
        )
    }

    /** Yakalanmamış Java/Kotlin hatası: nedeni programın günlüğüne (app_flutter/gunluk.txt) yazılır, sonra Android'e bırakılır. */
    private fun installCrashLog() {
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        if (previous is CrashLogger) return
        Thread.setDefaultUncaughtExceptionHandler(CrashLogger(getDir("flutter", Context.MODE_PRIVATE), previous))
    }

    private class CrashLogger(val dir: File, val previous: Thread.UncaughtExceptionHandler?) : Thread.UncaughtExceptionHandler {
        override fun uncaughtException(t: Thread, e: Throwable) {
            try {
                val stamp = java.text.SimpleDateFormat("dd.MM HH:mm:ss", java.util.Locale.ROOT).format(java.util.Date())
                val frames = e.stackTrace.take(6).joinToString(" < ") { "${it.className.substringAfterLast('.')}.${it.methodName}:${it.lineNumber}" }
                val cause = e.cause?.let { " | neden: ${it.javaClass.simpleName}: ${it.message}" } ?: ""
                File(dir, "gunluk.txt").appendText("$stamp [çöküş] ${t.name}: ${e.javaClass.simpleName}: ${e.message}$cause | $frames\n")
            } catch (_: Throwable) {
            }
            previous?.uncaughtException(t, e)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        recordLaunch(intent, if (savedInstanceState == null) "yeni" else "geri yuklendi")
        super.onCreate(savedInstanceState)
        try {
            registerReceiver(noisyReceiver, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
        } catch (e: Exception) { }
    }

    override fun onDestroy() {
        try { unregisterReceiver(noisyReceiver) } catch (e: Exception) { }
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        recordLaunch(intent, "one getirildi")
    }

    /** Açan paket Activity.getReferrer'dan okunur (ör. com.sec.android.app.launcher = ana ekran,
     *  com.samsung.android.app.routines = Modlar ve Rutinler). */
    private fun recordLaunch(launch: Intent?, how: String) {
        launchInfo = try {
            val ref = referrer
            mapOf(
                "referrer" to (if (ref == null) "" else if (ref.scheme == "android-app") (ref.host ?: "") else ref.toString()),
                "fromHistory" to (((launch?.flags ?: 0) and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0),
                "action" to (launch?.action ?: ""),
                "how" to how,
            )
        } catch (e: Exception) {
            emptyMap()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        installCrashLog()
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "egitim/system")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "totalRamMb" -> {
                        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                        val mi = ActivityManager.MemoryInfo()
                        am.getMemoryInfo(mi)
                        result.success((mi.totalMem / (1024L * 1024L)).toInt())
                    }
                    "freeStorageMb" -> {
                        val st = StatFs(filesDir.path)
                        result.success((st.availableBytes / (1024L * 1024L)).toInt())
                    }
                    "cpuCores" -> result.success(Runtime.getRuntime().availableProcessors())
                    "keepScreenOn" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        runOnUiThread {
                            if (on) window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            else window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    // Ekran kilidi açıkken uygulamadan çıkılmasın: ekran sabitleme (Ana ekran / Son uygulamalar çalışmaz).
                    "lockTask" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        runOnUiThread {
                            try {
                                if (on) startLockTask() else stopLockTask()
                            } catch (e: Exception) {
                            }
                        }
                        result.success(null)
                    }
                    // "Programı kapat": uygulama bilerek kapatılır.
                    "exitApp" -> {
                        result.success(null)
                        runOnUiThread {
                            try {
                                stopLockTask()
                            } catch (e: Exception) {
                            }
                            finishAndRemoveTask()
                            // iPhone'daki gibi program gerçekten kapanır: süreç arkada kalırsa kamera ve dil modeli eklentileri
                            // motor kapanırken çöküyordu (Android bunu "ÇÖKTÜ" diye kaydediyordu).
                            android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                                kotlin.system.exitProcess(0)
                            }, 300)
                        }
                    }
                    "thermalLoad" -> result.success(thermalLoad())
                    "exitReasons" -> result.success(exitReasons())
                    "launchInfo" -> result.success(launchInfo)
                    "listOutputs" -> result.success(listOutputs())
                    "deviceStatus" -> result.success(deviceStatus())
                    "playPcm" -> {
                        val pcm = call.argument<ByteArray>("pcm")
                        val rate = call.argument<Int>("sampleRate") ?: 22050
                        val deviceId = call.argument<Int>("deviceId") ?: -1
                        val headphonesOnly = call.argument<Boolean>("headphonesOnly") ?: false
                        if (pcm == null || pcm.isEmpty()) result.success(true)
                        else playPcm(pcm, rate, deviceId, headphonesOnly, result)
                    }
                    "stopPlayback" -> {
                        stopPlayback()
                        result.success(null)
                    }
                    "pickDocument" -> pickDocument(result)
                    "pickModelPack" -> pickModelPack(result)
                    "importModelPack" -> {
                        val uris = call.argument<List<String>>("uris")
                        val dest = call.argument<String>("dest")
                        if (uris == null || uris.isEmpty() || dest == null) result.error("ARG", "uris/dest eksik", null)
                        else importModelPack(uris, dest, result)
                    }
                    "cancelImport" -> {
                        packAcici?.iptal = true
                        result.success(null)
                    }
                    "deleteDocuments" -> {
                        val uris = call.argument<List<String>>("uris") ?: emptyList()
                        result.success(deleteDocuments(uris))
                    }
                    "bindToWifi" -> result.success(bindToWifi(call.argument<Boolean>("bind") ?: false))
                    "encodeMp4" -> {
                        val frames = call.argument<List<ByteArray>>("frames")
                        val paths = call.argument<List<String>>("paths")
                        val fps = call.argument<Double>("fps") ?: 2.0
                        val maxBitrate = call.argument<Int>("maxBitrate") ?: 1_500_000
                        val maxSide = call.argument<Int>("maxSide") ?: 1920
                        val out = call.argument<String>("out")
                        if (out == null) result.error("ARG", "out eksik", null)
                        else Thread {
                            val n = try {
                                VideoYazici.yaz(frames, paths, fps, maxBitrate, maxSide, out)
                            } catch (e: Throwable) {
                                0L
                            }
                            runOnUiThread { result.success(n) }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("SYSTEM", e.message, null)
            }
        }
    }

    // ------------------------------------------------------------ ısı

    /** 0 = serin, 1.0 = ağır kısıtlama eşiği (Android ölçeği); bilinmiyorsa -1. */
    private fun thermalLoad(): Double {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return -1.0
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val h = pm.getThermalHeadroom(10)
        return if (h.isNaN()) -1.0 else h.toDouble()
    }

    // ------------------------------------------------------------ ses çıkışı

    private fun outputKind(t: Int): String? = when (t) {
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "speaker"
        AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "wired"
        AudioDeviceInfo.TYPE_USB_HEADSET, AudioDeviceInfo.TYPE_USB_DEVICE, AudioDeviceInfo.TYPE_USB_ACCESSORY -> "usb"
        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, 26 /* BLE_HEADSET */, 27 /* BLE_SPEAKER */, 23 /* HEARING_AID */ -> "bluetooth"
        AudioDeviceInfo.TYPE_LINE_ANALOG, AudioDeviceInfo.TYPE_LINE_DIGITAL, AudioDeviceInfo.TYPE_AUX_LINE,
        AudioDeviceInfo.TYPE_HDMI -> "other"
        else -> null // ahize, telefon hattı, Bluetooth SCO vb. listelenmez
    }

    private fun outputLabel(d: AudioDeviceInfo): String {
        if (d.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER) return "Telefon hoparlörü"
        val name = d.productName?.toString()?.trim().orEmpty()
        if (name.isNotEmpty() && name != Build.MODEL) return name
        return when (outputKind(d.type)) {
            "wired" -> "Kablolu kulaklık"
            "usb" -> "USB ses cihazı"
            "bluetooth" -> "Bluetooth kulaklık"
            else -> "Harici ses çıkışı"
        }
    }

    /** Sesli raporlar: şarj, pil tasarrufu, kalan bellek, programın belleği, ısı ve sesin çıkabileceği cihazlar. */
    private fun deviceStatus(): Map<String, Any> {
        val bm = getSystemService(Context.BATTERY_SERVICE) as android.os.BatteryManager
        val level = bm.getIntProperty(android.os.BatteryManager.BATTERY_PROPERTY_CAPACITY)
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val mi = ActivityManager.MemoryInfo()
        am.getMemoryInfo(mi)
        val thermal = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            when (pm.currentThermalStatus) {
                PowerManager.THERMAL_STATUS_NONE -> 0
                PowerManager.THERMAL_STATUS_LIGHT -> 1
                PowerManager.THERMAL_STATUS_MODERATE, PowerManager.THERMAL_STATUS_SEVERE -> 2
                else -> 3
            }
        } else -1
        val outputs = listOutputs().map { mapOf("name" to (it["name"] ?: ""), "type" to (it["type"] ?: "other")) }
        return mapOf(
            "battery" to (if (level in 0..100) level else -1),
            "charging" to bm.isCharging,
            "lowPower" to pm.isPowerSaveMode,
            "availRamMb" to (mi.availMem / (1024L * 1024L)).toInt(),
            "usedRamMb" to (android.os.Debug.getPss() / 1024L).toInt(),
            "thermal" to thermal,
            "outputs" to outputs,
        )
    }

    private fun listOutputs(): List<Map<String, Any>> =
        audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).mapNotNull { d ->
            val kind = outputKind(d.type) ?: return@mapNotNull null
            mapOf("id" to d.id, "name" to outputLabel(d), "type" to kind)
        }

    /** Kulaklık sayılan çıkış (kablolu, USB, Bluetooth); telefonun hoparlörü ve ahizesi sayılmaz. */
    private fun isHeadphone(d: AudioDeviceInfo): Boolean = when (outputKind(d.type)) {
        "wired", "usb", "bluetooth" -> true
        else -> false
    }

    /** "Yalnız kulaklık" kuralında sesin gideceği kulaklık: seçili çıkış kulaklıksa o, değilse bağlı ilk kulaklık; yoksa null. */
    private fun headphoneTarget(deviceId: Int): AudioDeviceInfo? {
        val outs = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        return outs.firstOrNull { it.id == deviceId && isHeadphone(it) } ?: outs.firstOrNull { isHeadphone(it) }
    }

    /** Çalan ses kulaklıktan çıkmıyor mu (kulaklık çıkarıldı ya da ses hoparlöre/ahizeye döndü). */
    private fun leftHeadphones(t: AudioTrack): Boolean {
        if (audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).none { isHeadphone(it) }) return true
        val routed = try { t.routedDevice } catch (e: Exception) { null } ?: return false
        return routed.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER || routed.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE
    }

    /**
     * 16 bit mono PCM'i çalar. deviceId >= 0 ise ses o çıkışa yönlendirilir
     * (setPreferredDevice): Bluetooth kulaklık yüksek kalitede (A2DP) kalır.
     * headphonesOnly: ses yalnız kulaklıktan çıkar (eski Sesli Kontrol kuralı): kulaklık yoksa hiç çalınmaz,
     * çalarken kulaklık çıkarsa ya da ses hoparlöre dönerse hemen kesilir.
     * Sonuç ses bitince (true) veya durdurulunca / çalınmayınca (false) döner.
     */
    private fun playPcm(pcm: ByteArray, sampleRate: Int, deviceId: Int, headphonesOnly: Boolean, result: MethodChannel.Result) {
        stopPlayback()
        val token = playToken
        val target = if (headphonesOnly) headphoneTarget(deviceId) else null
        if (headphonesOnly && target == null) {
            result.success(false) // kulaklık yok: telefonun hoparlöründen çalınmaz
            return
        }
        Thread {
            var completed = false
            var track: AudioTrack? = null
            try {
                val minBuf = AudioTrack.getMinBufferSize(
                    sampleRate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT
                )
                val bufSize = maxOf(minBuf, sampleRate / 5 * 2) // ~200 ms
                val t = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sampleRate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(bufSize)
                    .setTransferMode(AudioTrack.MODE_STREAM)
                    .build()
                track = t
                if (target != null) {
                    t.setPreferredDevice(target)
                } else if (deviceId >= 0) {
                    val dev = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).firstOrNull { it.id == deviceId }
                    if (dev != null) t.setPreferredDevice(dev)
                }
                activeTrack = t
                headphonesOnlyPlaying = headphonesOnly
                t.play()
                var offset = 0
                while (offset < pcm.size && token == playToken) {
                    if (headphonesOnly && leftHeadphones(t)) { stopPlayback(); break }
                    val n = t.write(pcm, offset, minOf(8192, pcm.size - offset))
                    if (n <= 0) break
                    offset += n
                }
                // Tampondaki son sesin çalmasını bekle.
                val totalFrames = pcm.size / 2
                val deadline = System.currentTimeMillis() + 1500L + bufSize * 1000L / (sampleRate * 2)
                var waits = 0
                while (token == playToken && t.playbackHeadPosition < totalFrames &&
                    System.currentTimeMillis() < deadline
                ) {
                    // Kulaklık denetimi ~90 ms'de bir (yayın gelmezse diye; asıl kesme ACTION_AUDIO_BECOMING_NOISY ile).
                    if (headphonesOnly && waits++ % 6 == 0 && leftHeadphones(t)) { stopPlayback(); break }
                    Thread.sleep(15)
                }
                completed = token == playToken
            } catch (e: Exception) {
                completed = false
            } finally {
                val t = track
                if (activeTrack === t) {
                    activeTrack = null
                    headphonesOnlyPlaying = false
                }
                if (t != null) {
                    try { t.stop() } catch (e: Exception) { }
                    t.release()
                }
                val ok = completed
                runOnUiThread { result.success(ok) }
            }
        }.start()
    }

    private fun stopPlayback() {
        playToken++
        val t = activeTrack ?: return
        try {
            t.pause()
            t.flush()
        } catch (e: Exception) { }
    }

    // ------------------------------------------------------------ dosya seçiciler

    /** PDF, Word (.docx) veya düz metin seçtirir; uygulamanın geçici klasörüne kopyalar. */
    private fun pickDocument(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("BUSY", "Dosya seçici zaten açık", null)
            return
        }
        pendingPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, DOCUMENT_TYPES)
        }
        try {
            startActivityForResult(intent, PICK_DOCUMENT)
        } catch (e: Exception) {
            pendingPick = null
            result.error("PICK", "Dosya seçici açılamadı: ${e.message}", null)
        }
    }

    /** Model paketini (bir veya birden çok parça) seçtirir; kopyalamaz. */
    /// Android'in son kapanma nedenleri (Android 11+): bellek yetmedi mi, çöktü mü, kullanıcı mı kapattı.
    private fun exitReasons(): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT < 30) return emptyList()
        return try {
            val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            am.getHistoricalProcessExitReasons(packageName, 0, 12).map {
                mapOf(
                    "time" to it.timestamp,
                    "reason" to it.reason,
                    "status" to it.status,
                    "importance" to it.importance,
                    "pssKb" to it.pss,
                    "rssKb" to it.rss,
                    "description" to (it.description ?: ""),
                )
            }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun pickModelPack(result: MethodChannel.Result) {
        if (pendingPack != null) {
            result.error("BUSY", "Dosya seçici zaten açık", null)
            return
        }
        pendingPack = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
        }
        try {
            startActivityForResult(intent, PICK_PACK)
        } catch (e: Exception) {
            pendingPack = null
            result.error("PICK", "Dosya seçici açılamadı: ${e.message}", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            PICK_DOCUMENT -> {
                val res = pendingPick ?: return
                pendingPick = null
                val uri = data?.data
                if (resultCode != RESULT_OK || uri == null) {
                    res.success(null)
                    return
                }
                copyPickedDocument(uri, res)
            }
            PICK_PACK -> {
                val res = pendingPack ?: return
                pendingPack = null
                if (resultCode != RESULT_OK || data == null) {
                    res.success(null)
                    return
                }
                val uris = mutableListOf<Uri>()
                val clip = data.clipData
                if (clip != null) {
                    for (i in 0 until clip.itemCount) uris.add(clip.getItemAt(i).uri)
                } else {
                    data.data?.let { uris.add(it) }
                }
                val list = uris.map { u ->
                    mapOf("uri" to u.toString(), "name" to (displayName(u) ?: "paket"), "size" to sizeOf(u))
                }
                res.success(list)
            }
        }
    }

    private fun copyPickedDocument(uri: Uri, res: MethodChannel.Result) {
        Thread {
            try {
                val name = displayName(uri) ?: "Doküman"
                val mime = contentResolver.getType(uri) ?: ""
                val ext = when {
                    name.lowercase().endsWith(".pdf") || mime == "application/pdf" -> "pdf"
                    name.lowercase().endsWith(".docx") || mime.contains("wordprocessingml") -> "docx"
                    name.lowercase().endsWith(".txt") || mime.startsWith("text/") -> "txt"
                    else -> name.substringAfterLast('.', "bin").lowercase()
                }
                val dir = File(cacheDir, "secilen").apply { mkdirs() }
                val out = File(dir, "${System.currentTimeMillis()}.$ext")
                val input = contentResolver.openInputStream(uri) ?: throw IOException("Dosya açılamadı")
                input.use { inp -> FileOutputStream(out).use { o -> inp.copyTo(o, 1 shl 16) } }
                runOnUiThread { res.success(mapOf("path" to out.absolutePath, "name" to name, "ext" to ext)) }
            } catch (e: Exception) {
                runOnUiThread { res.error("PICK", e.message, null) }
            }
        }.start()
    }

    private fun displayName(uri: Uri): String? = try {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) c.getString(0) else null
        }
    } catch (e: Exception) {
        null
    }

    private fun sizeOf(uri: Uri): Long = try {
        contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { c ->
            if (c.moveToFirst() && !c.isNull(0)) c.getLong(0) else -1L
        } ?: -1L
    } catch (e: Exception) {
        -1L
    }

    // ------------------------------------------------------------ model paketi

    /**
     * Seçilen paket parçalarını (ada göre sıralı) tek bir akış gibi okuyup
     * uygulama klasörüne açar. İlerleme "packProgress" ile Dart'a bildirilir.
     */
    private fun importModelPack(uriStrings: List<String>, dest: String, result: MethodChannel.Result) {
        Thread {
            try {
                val uris = uriStrings.map { Uri.parse(it) }
                    .sortedBy { (displayName(it) ?: it.toString()).lowercase() }
                val total = uris.sumOf { maxOf(sizeOf(it), 0L) }
                val streams = uris.map { u ->
                    contentResolver.openInputStream(u) ?: throw IOException("Dosya açılamadı: ${displayName(u)}")
                }
                val acici = PaketAcici(File(dest)) { okunan ->
                    runOnUiThread {
                        channel?.invokeMethod("packProgress", mapOf("done" to okunan, "total" to total))
                    }
                }
                packAcici = acici
                val girdi: InputStream = BufferedInputStream(
                    SequenceInputStream(Collections.enumeration(streams)), 1 shl 20
                )
                val sonuc = girdi.use { acici.ac(it) }
                packAcici = null
                if (sonuc.manifest == null) throw IOException("Bu dosya bir model paketi değil (manifest.json yok).")
                runOnUiThread { result.success(sonuc.manifest) }
            } catch (e: Exception) {
                packAcici = null
                runOnUiThread { result.error("PACK", e.message ?: e.toString(), null) }
            }
        }.start()
    }

    /** İçe aktarılan paket dosyalarını siler (yer açmak için). Silinen sayıyı döndürür. */
    private fun deleteDocuments(uris: List<String>): Int {
        var deleted = 0
        for (s in uris) {
            try {
                if (DocumentsContract.deleteDocument(contentResolver, Uri.parse(s))) deleted++
            } catch (e: Exception) {
                // Sağlayıcı silmeye izin vermiyor; kullanıcı elle silebilir.
            }
        }
        return deleted
    }

    // ------------------------------------------------------------ Wi-Fi kamera

    /**
     * Telefon internetsiz bir kamera Wi-Fi'sine bağlıyken Android istekleri
     * mobil veriye yönlendirebilir. Süreci Wi-Fi ağına bağlayınca RTSP/HTTP
     * istekleri kameraya gider.
     */
    private fun bindToWifi(bind: Boolean): Boolean {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        if (!bind) return cm.bindProcessToNetwork(null)
        @Suppress("DEPRECATION")
        val wifi = cm.allNetworks.firstOrNull {
            cm.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        } ?: return false
        return cm.bindProcessToNetwork(wifi)
    }
}
