// Derleme sırasında tools/android_yamala.py bu dosyayı
// android/app/src/main/kotlin/com/ornek/egitim_asistani/MainActivity.kt
// konumuna kopyalar.
package com.ornek.egitim_asistani

import android.Manifest
import android.app.ActivityManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.pm.PackageManager
import android.os.BatteryManager
import android.content.Context
import android.content.Intent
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
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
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
import java.util.Locale
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class MainActivity : FlutterActivity() {

    private val audio by lazy { getSystemService(Context.AUDIO_SERVICE) as AudioManager }

    private var channel: MethodChannel? = null
    private var pendingPick: MethodChannel.Result? = null
    private var pendingSave: MethodChannel.Result? = null
    private var pendingSavePath: String? = null
    @Volatile private var launchAction: String? = null
    private var pendingPack: MethodChannel.Result? = null
    @Volatile private var packAcici: PaketAcici? = null

    @Volatile private var playToken = 0
    @Volatile private var activeTrack: AudioTrack? = null

    companion object {
        private const val PICK_DOCUMENT = 4711
        private const val PICK_PACK = 4712
        private const val SAVE_DOCUMENT = 4713
        private val DOCUMENT_TYPES = arrayOf(
            "application/pdf",
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            "text/plain",
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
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
                    "thermalLoad" -> result.success(thermalLoad())
                    "listOutputs" -> result.success(listOutputs())
                    "playPcm" -> {
                        val pcm = call.argument<ByteArray>("pcm")
                        val rate = call.argument<Int>("sampleRate") ?: 22050
                        val deviceId = call.argument<Int>("deviceId") ?: -1
                        if (pcm == null || pcm.isEmpty()) result.success(true)
                        else playPcm(pcm, rate, deviceId, result)
                    }
                    "stopPlayback" -> {
                        stopPlayback()
                        result.success(null)
                    }
                    "pickDocument" -> pickDocument(result, call.argument<Boolean>("any") ?: false)
                    "saveDocument" -> {
                        val path = call.argument<String>("path")
                        val name = call.argument<String>("name") ?: "yedek"
                        if (path == null) result.error("ARG", "path eksik", null) else saveDocument(path, name, result)
                    }
                    "batteryInfo" -> result.success(batteryInfo())
                    "notify" -> {
                        notifyUser(call.argument<String>("title") ?: "Eğitim Asistanı", call.argument<String>("text") ?: "")
                        result.success(null)
                    }
                    "requestNotifications" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4720)
                        }
                        result.success(null)
                    }
                    "takeLaunchAction" -> {
                        val a = launchAction
                        launchAction = null
                        result.success(a)
                    }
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
                    "systemTtsInfo" -> systemTtsInfo(result)
                    "systemTtsSynth" -> {
                        val text = call.argument<String>("text") ?: ""
                        val lang = call.argument<String>("lang") ?: "tr"
                        val rate = call.argument<Double>("rate") ?: 1.0
                        systemTtsSynth(text, lang, rate, result)
                    }
                    "lastExit" -> result.success(lastExit())
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("SYSTEM", e.message, null)
            }
        }
    }

    // ------------------------------------------------------------ telefonun sesi (TTS)

    private val ttsLock = Object()
    @Volatile private var tts: TextToSpeech? = null
    @Volatile private var ttsEngine: String = ""

    /** Telefonun seslendirme motoru; Samsung'unki varsa o (Türkçesi daha doğal). Arka plan iş parçacığında çağrılmalı. */
    private fun ensureTts(): TextToSpeech? {
        tts?.let { return it }
        fun open(engine: String?): TextToSpeech? {
            val latch = CountDownLatch(1)
            var status = TextToSpeech.ERROR
            val listener = TextToSpeech.OnInitListener { st -> status = st; latch.countDown() }
            val t = if (engine != null) TextToSpeech(applicationContext, listener, engine) else TextToSpeech(applicationContext, listener)
            if (!latch.await(15, TimeUnit.SECONDS) || status != TextToSpeech.SUCCESS) {
                try { t.shutdown() } catch (ignored: Exception) {}
                return null
            }
            return t
        }
        val samsung = "com.samsung.SMT"
        val hasSamsung = try {
            TextToSpeech(applicationContext) {}.let { probe -> val e = probe.engines.any { it.name == samsung }; probe.shutdown(); e }
        } catch (ignored: Exception) { false }
        var engineName = ""
        val t = (if (hasSamsung) open(samsung)?.also { engineName = samsung } else null)
            ?: open(null)?.also { engineName = it.defaultEngine ?: "" }
            ?: return null
        ttsEngine = engineName
        tts = t
        return t
    }

    private fun systemTtsInfo(result: MethodChannel.Result) {
        Thread {
            val info: Map<String, Any?> = try {
                synchronized(ttsLock) {
                    val t = ensureTts()
                    if (t == null) mapOf("available" to false)
                    else mapOf(
                        "available" to true,
                        "engine" to ttsEngine,
                        "tr" to (t.isLanguageAvailable(Locale("tr", "TR")) >= TextToSpeech.LANG_AVAILABLE),
                        "en" to (t.isLanguageAvailable(Locale.US) >= TextToSpeech.LANG_AVAILABLE),
                    )
                }
            } catch (e: Exception) {
                mapOf("available" to false, "error" to (e.message ?: e.toString()))
            }
            runOnUiThread { result.success(info) }
        }.start()
    }

    /** Cümleyi telefonun sesiyle WAV dosyasına yazar; dosya yolunu döndürür (çalma uygulamanın kendi yolundan). */
    private fun systemTtsSynth(text: String, lang: String, rate: Double, result: MethodChannel.Result) {
        Thread {
            try {
                val path = synchronized(ttsLock) {
                    val t = ensureTts() ?: throw IOException("Telefonun seslendirme motoru açılamadı")
                    t.setLanguage(if (lang == "en") Locale.US else Locale("tr", "TR"))
                    t.setSpeechRate(rate.toFloat())
                    val out = File(cacheDir, "tts-${System.nanoTime()}.wav")
                    val id = "u${System.nanoTime()}"
                    val latch = CountDownLatch(1)
                    var ok = false
                    t.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(utteranceId: String?) {}
                        override fun onDone(utteranceId: String?) {
                            if (utteranceId == id) { ok = true; latch.countDown() }
                        }
                        @Deprecated("Deprecated in Java")
                        override fun onError(utteranceId: String?) {
                            if (utteranceId == id) latch.countDown()
                        }
                        override fun onError(utteranceId: String?, errorCode: Int) {
                            if (utteranceId == id) latch.countDown()
                        }
                    })
                    if (t.synthesizeToFile(text, Bundle(), out, id) != TextToSpeech.SUCCESS) {
                        throw IOException("Seslendirme başlatılamadı")
                    }
                    if (!latch.await(30, TimeUnit.SECONDS) || !ok) throw IOException("Seslendirme tamamlanamadı")
                    out.absolutePath
                }
                runOnUiThread { result.success(path) }
            } catch (e: Exception) {
                runOnUiThread { result.error("TTS", e.message ?: e.toString(), null) }
            }
        }.start()
    }

    // ------------------------------------------------------------ kaydetme, pil, bildirim, kısayol

    /** Dosyayı kullanıcının seçtiği yere kaydettirir (yedek, eğitim verisi). */
    private fun saveDocument(path: String, name: String, result: MethodChannel.Result) {
        if (pendingSave != null) {
            result.error("BUSY", "Kaydetme penceresi zaten açık", null)
            return
        }
        pendingSave = result
        pendingSavePath = path
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/octet-stream"
            putExtra(Intent.EXTRA_TITLE, name)
        }
        try {
            startActivityForResult(intent, SAVE_DOCUMENT)
        } catch (e: Exception) {
            pendingSave = null
            pendingSavePath = null
            result.error("SAVE", "Kaydetme penceresi açılamadı: ${e.message}", null)
        }
    }

    private fun batteryInfo(): Map<String, Any> {
        val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        return mapOf(
            "level" to bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY),
            "charging" to bm.isCharging,
        )
    }

    private fun notifyUser(title: String, text: String) {
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 26) {
                nm.createNotificationChannel(NotificationChannel("bitti", "Toplu çözüm", NotificationManager.IMPORTANCE_DEFAULT))
            }
            val open = PendingIntent.getActivity(
                this, 0, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            @Suppress("DEPRECATION")
            val b = if (Build.VERSION.SDK_INT >= 26) android.app.Notification.Builder(this, "bitti") else android.app.Notification.Builder(this)
            val n = b.setSmallIcon(applicationInfo.icon)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(android.app.Notification.BigTextStyle().bigText(text))
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
            nm.notify(7, n)
        } catch (ignored: Exception) {
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        launchAction = intent?.getStringExtra("eylem")
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra("eylem")?.let { a ->
            launchAction = a
            channel?.invokeMethod("launchAction", a)
        }
    }

    // ------------------------------------------------------------ son kapanma nedeni

    /** Uygulamanın bir önceki kapanışının nedeni (Android 11+): bellek, hata, kullanıcı… */
    private fun lastExit(): Map<String, Any?>? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        return try {
            val am = getSystemService(ActivityManager::class.java) ?: return null
            val e = am.getHistoricalProcessExitReasons(packageName, 0, 1).firstOrNull() ?: return null
            mapOf(
                "reason" to e.reason,
                "status" to e.status,
                "description" to (e.description ?: ""),
                "time" to e.timestamp,
                "pssKb" to e.pss,
                "rssKb" to e.rss,
                "importance" to e.importance,
            )
        } catch (ignored: Exception) {
            null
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

    private fun listOutputs(): List<Map<String, Any>> =
        audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).mapNotNull { d ->
            val kind = outputKind(d.type) ?: return@mapNotNull null
            mapOf("id" to d.id, "name" to outputLabel(d), "type" to kind)
        }

    /**
     * 16 bit mono PCM'i çalar. deviceId >= 0 ise ses o çıkışa yönlendirilir
     * (setPreferredDevice): Bluetooth kulaklık yüksek kalitede (A2DP) kalır.
     * Sonuç ses bitince (true) veya durdurulunca (false) döner.
     */
    private fun playPcm(pcm: ByteArray, sampleRate: Int, deviceId: Int, result: MethodChannel.Result) {
        stopPlayback()
        val token = playToken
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
                if (deviceId >= 0) {
                    val dev = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).firstOrNull { it.id == deviceId }
                    if (dev != null) t.setPreferredDevice(dev)
                }
                activeTrack = t
                t.play()
                var offset = 0
                while (offset < pcm.size && token == playToken) {
                    val n = t.write(pcm, offset, minOf(8192, pcm.size - offset))
                    if (n <= 0) break
                    offset += n
                }
                // Tampondaki son sesin çalmasını bekle.
                val totalFrames = pcm.size / 2
                val deadline = System.currentTimeMillis() + 1500L + bufSize * 1000L / (sampleRate * 2)
                while (token == playToken && t.playbackHeadPosition < totalFrames &&
                    System.currentTimeMillis() < deadline
                ) {
                    Thread.sleep(15)
                }
                completed = token == playToken
            } catch (e: Exception) {
                completed = false
            } finally {
                val t = track
                if (activeTrack === t) activeTrack = null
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

    /** PDF, Word (.docx) veya düz metin (any: her tür) seçtirir; uygulamanın geçici klasörüne kopyalar. */
    private fun pickDocument(result: MethodChannel.Result, any: Boolean = false) {
        if (pendingPick != null) {
            result.error("BUSY", "Dosya seçici zaten açık", null)
            return
        }
        pendingPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            if (!any) putExtra(Intent.EXTRA_MIME_TYPES, DOCUMENT_TYPES)
        }
        try {
            startActivityForResult(intent, PICK_DOCUMENT)
        } catch (e: Exception) {
            pendingPick = null
            result.error("PICK", "Dosya seçici açılamadı: ${e.message}", null)
        }
    }

    /** Model paketini (bir veya birden çok parça) seçtirir; kopyalamaz. */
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
            SAVE_DOCUMENT -> {
                val res = pendingSave ?: return
                val src = pendingSavePath
                pendingSave = null
                pendingSavePath = null
                val uri = data?.data
                if (resultCode != RESULT_OK || uri == null || src == null) {
                    res.success(false)
                    return
                }
                Thread {
                    try {
                        contentResolver.openOutputStream(uri)?.use { out -> File(src).inputStream().use { it.copyTo(out, 1 shl 20) } }
                            ?: throw IOException("Dosya yazılamadı")
                        runOnUiThread { res.success(true) }
                    } catch (e: Exception) {
                        runOnUiThread { res.error("SAVE", e.message ?: e.toString(), null) }
                    }
                }.start()
            }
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
