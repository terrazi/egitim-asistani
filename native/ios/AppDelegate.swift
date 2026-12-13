// iPhone uygulamasının AppDelegate'i. GitHub'daki iPhone derlemesinde
// tools/ios_yamala.py bunu ios/Runner/AppDelegate.swift olarak kopyalar.
// Flutter 3.41+ UIScene yaşam döngüsü: eklentiler ve kanal
// didInitializeImplicitFlutterEngine içinde kaydedilir.
import AppIntents
import AVFoundation
import ImageIO
import os
import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate,
  AVAudioPlayerDelegate
{
  private var pendingPick: FlutterResult?
  private var pickingPack = false
  private var player: AVAudioPlayer?
  private var pendingPlay: FlutterResult?
  /// Çalan ses "yalnız kulaklık" kuralıyla mı çalıyor (kulaklık koparsa hemen kesilir; hoparlöre düşmez).
  private var headphonesOnlyPlaying = false
  private var routeObserver: NSObjectProtocol?
  /// Model paketi yerinde (kopyalanmadan) okunur; erişim izni aktarım bitene kadar açık kalır.
  private var packURLs: [URL] = []

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    ShortcutBridge.hookSceneOpenURL()  // Kestirmeler'in dönüş adresi (egitimasistanim://kestirme/…) sahneye gelmeden önce kurulur
    CrashLog.install()  // yakalanmamış hatalar ve bellek uyarıları günlüğe (gunluk.txt) yazılır
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Sahnesiz düzende gelen adresler: kestirme dönüşüyse burada işlenir.
  override func application(
    _ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if ShortcutBridge.shared.handle(url) { return true }
    return super.application(app, open: url, options: options)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "egitim/system", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result: result) }
  }

  /// Ekrandaki en üst görünüm denetleyicisi (UIScene'de AppDelegate.window boştur).
  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    var vc = scene?.keyWindow?.rootViewController ?? scene?.windows.first?.rootViewController
    while let presented = vc?.presentedViewController { vc = presented }
    return vc
  }

  private func releasePackAccess() {
    for u in packURLs { u.stopAccessingSecurityScopedResource() }
    packURLs = []
  }

  private func deviceStatus() -> [String: Any] {
    let device = UIDevice.current
    device.isBatteryMonitoringEnabled = true
    let level = device.batteryLevel
    let state = device.batteryState
    var thermal = -1
    switch ProcessInfo.processInfo.thermalState {
    case .nominal: thermal = 0
    case .fair: thermal = 1
    case .serious: thermal = 2
    case .critical: thermal = 3
    @unknown default: thermal = -1
    }
    var outputs: [[String: Any]] = []
    for port in AVAudioSession.sharedInstance().currentRoute.outputs {
      var kind = "other"
      switch port.portType {
      case .builtInSpeaker, .builtInReceiver: kind = "speaker"
      case .headphones: kind = "wired"
      case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE: kind = "bluetooth"
      case .usbAudio: kind = "usb"
      default: kind = "other"
      }
      outputs.append(["name": port.portName, "type": kind])
    }
    return [
      "battery": level < 0 ? -1 : Int((level * 100).rounded()),
      "charging": state == .charging || state == .full,
      "lowPower": ProcessInfo.processInfo.isLowPowerModeEnabled,
      "availRamMb": Int(os_proc_available_memory() / 1024 / 1024),
      "usedRamMb": AppDelegate.footprintMb(),
      "thermal": thermal,
      "outputs": outputs,
    ]
  }

  /// Programın kullandığı bellek (MB; iOS'un "phys_footprint" ölçüsü, Ayarlar > Genel > iPhone Saklama Alanı'ndakiyle aynı ölçü). Okunamazsa -1.
  static func footprintMb() -> Int {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let kr = withUnsafeMutablePointer(to: &info) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
      }
    }
    return kr == KERN_SUCCESS ? Int(info.phys_footprint / 1024 / 1024) : -1
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    do {
      switch call.method {
      case "totalRamMb":
        result(Int(ProcessInfo.processInfo.physicalMemory / 1024 / 1024))

      case "freeStorageMb":
        let url = URL(fileURLWithPath: NSHomeDirectory())
        let values = try url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        result(Int((values.volumeAvailableCapacityForImportantUsage ?? 0) / 1024 / 1024))

      // Android ölçeğine çevrilmiş ısı yükü: 0 serin, 1.0 ağır kısıtlama
      case "thermalLoad":
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: result(0.2)
        case .fair: result(0.6)
        case .serious: result(0.9)
        case .critical: result(1.1)
        @unknown default: result(-1.0)
        }

      // iOS'ta çıkış Denetim Merkezi'nden seçilir; uygulama sistem rotasını izler.
      case "listOutputs":
        result([])

      // Sesli raporlar: şarj, düşük güç modu, kalan bellek, ısı ve sesin çıktığı cihazlar.
      case "deviceStatus":
        result(deviceStatus())

      case "playPcm":
        guard let data = args["pcm"] as? FlutterStandardTypedData else {
          result(true)
          return
        }
        let rate = args["sampleRate"] as? Int ?? 22050
        let headphonesOnly = args["headphonesOnly"] as? Bool ?? false
        try playPcm(data.data, sampleRate: rate, headphonesOnly: headphonesOnly, result: result)

      case "stopPlayback":
        stopPlayback()
        result(nil)

      case "cpuCores":
        result(ProcessInfo.processInfo.activeProcessorCount)

      // Uzun alıştırmada ekran kapanıp uygulama askıya alınmasın.
      case "keepScreenOn":
        let on = args["on"] as? Bool ?? false
        DispatchQueue.main.async { UIApplication.shared.isIdleTimerDisabled = on }
        result(nil)

      // Yeniden açma engeli: boş = program kapanınca yeniden açılabilir; dolu = açılmaz, değer nedenidir.
      case "reopenBlock":
        ReopenFlag.set(args["reason"] as? String ?? "")
        result(nil)

      // "Programı kapat": uygulama bilerek kapatılır (Kestirmeler otomasyonu yeniden açmaz).
      // exit(0) kapanırken genel nesneleri yok eder; kamera, ses ve yerel model iş parçacıkları o sırada çalışıyorsa program
      // kapanırken çökebilir (Android'de kamera açıkken görülen çöküşün iPhone karşılığı). _exit temizlik yapmadan hemen kapatır;
      // ayarlar ve günlük daha önce diske yazılmıştır.
      case "exitApp":
        result(nil)
        ReopenLog.add("[koruma] program kapatılıyor")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
          UserDefaults.standard.synchronize()
          _exit(0)
        }

      case "pickDocument":
        pickFiles(pack: false, result: result)

      case "pickModelPack":
        pickFiles(pack: true, result: result)

      // iOS'ta paket Dart tarafında açılır (dosya yollarıyla, yerinde).
      case "importModelPack":
        result(FlutterMethodNotImplemented)

      case "cancelImport":
        result(nil)

      // Aktarım bitti: paket dosyasına erişim izni kapatılır.
      case "releasePack":
        releasePackAccess()
        result(nil)

      case "deleteDocuments":
        let uris = args["uris"] as? [String] ?? []
        var n = 0
        for u in uris {
          let url = URL(string: u) ?? URL(fileURLWithPath: u)
          if (try? FileManager.default.removeItem(at: url)) != nil { n += 1 }
        }
        releasePackAccess()
        result(n)

      case "bindToWifi":
        result(true)

      case "runShortcut":
        guard let url = args["url"] as? String else {
          result("hata:adres eksik")
          return
        }
        ShortcutBridge.shared.run(url, result: result)

      case "encodeMp4":
        let frames = (args["frames"] as? [FlutterStandardTypedData])?.map { $0.data }
        let paths = args["paths"] as? [String]
        let fps = (args["fps"] as? NSNumber)?.doubleValue ?? 2.0
        let maxBitrate = (args["maxBitrate"] as? NSNumber)?.intValue ?? 1_500_000
        let maxSide = (args["maxSide"] as? NSNumber)?.intValue ?? 1920
        guard let out = args["out"] as? String else {
          result(FlutterError(code: "ARG", message: "out eksik", details: nil))
          return
        }
        DispatchQueue.global(qos: .userInitiated).async {
          let n = Mp4Writer.write(frames: frames, paths: paths, fps: fps, maxBitrate: maxBitrate, maxSide: maxSide, out: out)
          DispatchQueue.main.async { result(n) }
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(code: "SYSTEM", message: error.localizedDescription, details: nil))
    }
  }

  // MARK: - Ses çalma (16 bit mono PCM)

  /// Sesin çıktığı yolda kulaklık (kablolu, USB, Bluetooth) var mı; telefonun hoparlörü ve ahizesi sayılmaz.
  static func routeHasHeadphones() -> Bool {
    AVAudioSession.sharedInstance().currentRoute.outputs.contains { port in
      switch port.portType {
      case .headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .usbAudio: return true
      default: return false
      }
    }
  }

  /// headphonesOnly: ses yalnız kulaklıktan çıkar (eski Sesli Kontrol kuralı: `.defaultToSpeaker` kullanılmaz,
  /// kulaklık yoksa hiç çalınmaz, çalarken kulaklık çıkarsa hemen kesilir).
  private func playPcm(_ pcm: Data, sampleRate: Int, headphonesOnly: Bool, result: @escaping FlutterResult) throws {
    stopPlayback()
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playAndRecord, mode: .default,
                            options: headphonesOnly ? [.allowBluetoothA2DP, .allowBluetooth]
                              : [.defaultToSpeaker, .allowBluetoothA2DP, .allowBluetooth])
    try session.setActive(true)
    if headphonesOnly && !AppDelegate.routeHasHeadphones() {
      result(false)  // kulaklık yok: telefonun hoparlöründen çalınmaz
      return
    }
    if routeObserver == nil {
      routeObserver = NotificationCenter.default.addObserver(
        forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
      ) { [weak self] _ in
        guard let self = self, self.headphonesOnlyPlaying, !AppDelegate.routeHasHeadphones() else { return }
        self.stopPlayback()
      }
    }
    let p = try AVAudioPlayer(data: wav(pcm, sampleRate: sampleRate))
    p.delegate = self
    player = p
    pendingPlay = result
    headphonesOnlyPlaying = headphonesOnly
    if !p.play() {
      finishPlay(false)
    }
  }

  private func stopPlayback() {
    player?.stop()
    player = nil
    finishPlay(false)
  }

  private func finishPlay(_ completed: Bool) {
    headphonesOnlyPlaying = false
    let r = pendingPlay
    pendingPlay = nil
    r?(completed)
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    if player === self.player {
      self.player = nil
      finishPlay(flag)
    }
  }

  private func wav(_ pcm: Data, sampleRate: Int) -> Data {
    var d = Data()
    func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
    func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
    d.append("RIFF".data(using: .ascii)!)
    u32(UInt32(36 + pcm.count))
    d.append("WAVEfmt ".data(using: .ascii)!)
    u32(16); u16(1); u16(1)
    u32(UInt32(sampleRate)); u32(UInt32(sampleRate * 2))
    u16(2); u16(16)
    d.append("data".data(using: .ascii)!)
    u32(UInt32(pcm.count))
    d.append(pcm)
    return d
  }

  // MARK: - Dosya seçiciler

  private func pickFiles(pack: Bool, result: @escaping FlutterResult) {
    if pendingPick != nil {
      result(FlutterError(code: "BUSY", message: "Dosya seçici zaten açık", details: nil))
      return
    }
    var types: [UTType] = [UTType.data]
    if !pack {
      types = [UTType.pdf, UTType.plainText]
      if let docx = UTType(filenameExtension: "docx") { types.append(docx) }
    }
    // Model paketi (~2 GB) kopyalanmaz, yerinde okunur: telefonda ikinci kopya için yer gerekmez.
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: !pack)
    picker.delegate = self
    picker.allowsMultipleSelection = pack
    guard let top = topViewController() else {
      result(FlutterError(code: "PICK", message: "Ekran hazır değil", details: nil))
      return
    }
    pendingPick = result
    pickingPack = pack
    top.present(picker, animated: true)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let r = pendingPick
    pendingPick = nil
    guard !urls.isEmpty else { r?(nil); return }
    if pickingPack {
      releasePackAccess()
      for u in urls { _ = u.startAccessingSecurityScopedResource() }
      packURLs = urls
      let list: [[String: Any]] = urls.map { u in
        let attrs = try? FileManager.default.attributesOfItem(atPath: u.path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value ?? -1
        return ["uri": u.absoluteString, "name": u.lastPathComponent, "size": size]
      }
      r?(list)
      return
    }
    let url = urls[0]
    do {
      let dir = FileManager.default.temporaryDirectory.appendingPathComponent("secilen", isDirectory: true)
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      let ext = url.pathExtension.lowercased()
      let dest = dir.appendingPathComponent("\(Int(Date().timeIntervalSince1970 * 1000)).\(ext)")
      try FileManager.default.copyItem(at: url, to: dest)
      r?(["path": dest.path, "name": url.lastPathComponent, "ext": ext])
    } catch {
      r?(FlutterError(code: "PICK", message: error.localizedDescription, details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let r = pendingPick
    pendingPick = nil
    r?(nil)
  }
}

/// Kestirmeler'deki "Eğitim Asistanım kapatılınca yeniden aç" otomasyonu programa sorar (eski Sesli Kontrol'deki düzen):
/// Otomasyon > Uygulama > Eğitim Asistanım > "Kapatıldığında" > bu eylem > "Eğer Evet ise" > "Uygulamayı Aç: Eğitim Asistanım".
/// Program "Programı kapat" düğmesiyle bilerek kapatıldıysa ya da "Kapanma engeli" kapalıysa Hayır; başka her kapanmada Evet döner.
/// Bayraklar uygulamanın ayarlarından okunur (shared_preferences: "flutter." önekli anahtarlar).
@available(iOS 16.0, *)
struct ReopenQuestionIntent: AppIntent {
  static var title: LocalizedStringResource = "Yeniden açılsın mı"
  static var description = IntentDescription(
    "Program bilerek kapatıldıysa ya da bir kestirme çalıştırmak ya da günlüğü yapıştırmak için ayrıldıysa Hayır, başka her kapanmada Evet döner. Otomasyonda: Evet ise aynı uygulamayı aç.")
  static var openAppWhenRun: Bool = false

  @MainActor
  func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
    // eski Sesli Kontrol'deki gibi: engel yoksa Evet (program bilerek kapatılmadıkça her kapanışta yeniden açılır)
    let guardOn = UserDefaults.standard.object(forKey: "flutter.closeGuard") as? Bool ?? true
    var reason = ReopenFlag.reason() ?? ""
    if !guardOn { reason = "Kapanma engeli kapalı" }
    let answer = reason.isEmpty
    // eski Sesli Kontrol'deki gibi her soru günlüğe yazılır (yeniden açılmazsa nedeni görülsün)
    ReopenLog.add("[otomasyon] \"Yeniden açılsın mı\" soruldu: \(answer ? "evet" : "hayır (\(reason))")")
    return .result(value: answer)
  }
}

/// Yeniden açma engeli (eski Sesli Kontrol'deki "journal.reopenBlock" gibi): program doğrudan UserDefaults'a yazar,
/// "Yeniden açılsın mı" eylemi buradan okur. Yoksa ya da boşsa program yeniden açılabilir.
enum ReopenFlag {
  static let key = "egitim.reopenBlock"

  static func reason() -> String? {
    let r = UserDefaults.standard.string(forKey: key) ?? ""
    return r.isEmpty ? nil : r
  }

  static func set(_ reason: String) {
    if reason.isEmpty {
      UserDefaults.standard.removeObject(forKey: key)
    } else {
      UserDefaults.standard.set(reason, forKey: key)
    }
    UserDefaults.standard.synchronize()
  }
}

/// Programın günlüğüne (Belgeler/gunluk.txt; lib/core/app_log.dart ile aynı dosya ve satır biçimi) satır ekler.
/// iPhone'da yakalanmamış Objective-C hataları ve sistemin bellek uyarıları günlüğe yazılır (çöküşün nedeni sonradan görülebilsin).
enum CrashLog {
  static func install() {
    NSSetUncaughtExceptionHandler { e in
      ReopenLog.add("[çöküş] \(e.name.rawValue): \(e.reason ?? "") | \(e.callStackSymbols.prefix(6).joined(separator: " / "))")
    }
    NotificationCenter.default.addObserver(
      forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
    ) { _ in
      ReopenLog.add("[bellek] iPhone bellek uyarısı verdi (programa kalan bellek \(os_proc_available_memory() / 1024 / 1024) MB)")
    }
  }
}

enum ReopenLog {
  static func add(_ text: String) {
    guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
    let url = dir.appendingPathComponent("gunluk.txt")
    let f = DateFormatter()
    f.locale = Locale(identifier: "tr_TR")
    f.dateFormat = "dd.MM HH:mm:ss"
    guard let data = "\(f.string(from: Date())) \(text)\n".data(using: .utf8) else { return }
    if let handle = try? FileHandle(forWritingTo: url) {
      defer { try? handle.close() }
      _ = try? handle.seekToEnd()
      try? handle.write(contentsOf: data)
    } else {
      try? data.write(to: url)
    }
  }
}

/// JPEG karelerinden H.264 MP4 (soru videosu: saniyede iki kare; deneme çekimi: saniyede sekiz kare). Eski Sesli Kontrol'deki
/// VideoRecorder ve Windows'taki sk/video.py ile aynı bit hızı formülü: genişlik x yükseklik x kare hızı x 0,28 (250 kbit/sn ile üst
/// sınır arasında). Kareler sırayla açılır (bellekte birikmez). Dönüş: yazılan bayt sayısı (0: yazılamadı).
enum Mp4Writer {
  static func write(frames: [Data]?, paths: [String]?, fps: Double, maxBitrate: Int, maxSide: Int, out: String) -> Int {
    let count = frames?.count ?? paths?.count ?? 0
    guard count > 0, fps > 0 else { return 0 }
    var index = 0
    func next() -> CGImage? {
      while index < count {
        let i = index
        index += 1
        let data: Data? = frames != nil ? frames![i] : FileManager.default.contents(atPath: paths![i])
        guard let d = data, let source = CGImageSourceCreateWithData(d as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
        return image
      }
      return nil
    }
    guard let first = next() else { return 0 }
    let scale = min(1.0, Double(maxSide) / Double(max(first.width, first.height)))
    let w = max(2, Int(Double(first.width) * scale) / 2 * 2)
    let h = max(2, Int(Double(first.height) * scale) / 2 * 2)
    let bitrate = Int(min(max(Double(w * h) * fps * 0.28, 250_000), Double(max(250_000, maxBitrate))))
    let url = URL(fileURLWithPath: out)
    try? FileManager.default.removeItem(at: url)
    guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return 0 }
    let settings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: w,
      AVVideoHeightKey: h,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: bitrate,
        AVVideoMaxKeyFrameIntervalKey: max(1, Int(fps.rounded())),
      ],
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: w,
        kCVPixelBufferHeightKey as String: h,
      ])
    guard writer.canAdd(input) else { return 0 }
    writer.add(input)
    guard writer.startWriting() else { return 0 }
    writer.startSession(atSourceTime: .zero)
    var written: Int64 = 0
    var current: CGImage? = first
    let space = CGColorSpaceCreateDeviceRGB()
    while let image = current {
      autoreleasepool {
        var waited = 0
        while !input.isReadyForMoreMediaData && waited < 4000 {
          Thread.sleep(forTimeInterval: 0.005)
          waited += 1
        }
        var buffer: CVPixelBuffer?
        if let pool = adaptor.pixelBufferPool {
          CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
        } else {
          CVPixelBufferCreate(nil, w, h, kCVPixelFormatType_32BGRA, nil, &buffer)
        }
        if let pb = buffer, input.isReadyForMoreMediaData {
          CVPixelBufferLockBaseAddress(pb, [])
          if let context = CGContext(
            data: CVPixelBufferGetBaseAddress(pb), width: w, height: h, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
          {
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
          }
          CVPixelBufferUnlockBaseAddress(pb, [])
          let time = CMTime(value: CMTimeValue((Double(written) * 600.0 / fps).rounded()), timescale: 600)
          if adaptor.append(pb, withPresentationTime: time) { written += 1 }
        }
      }
      current = next()
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    guard writer.status == .completed, written > 0 else {
      try? FileManager.default.removeItem(at: url)
      return 0
    }
    let size = (try? FileManager.default.attributesOfItem(atPath: out))?[.size] as? NSNumber
    return size?.intValue ?? 0
  }
}


/// Kestirmeler (eski Sesli Kontrol: ShortcutRunner.swift): kestirme x-callback-url ile açılır, dönüş adresi
/// (egitimasistanim://kestirme/ok | iptal | hata?errorMessage=…) gelene ya da süre dolana kadar beklenir.
/// Sonuç: "ok", "iptal", "hata:<ileti>", "zaman". Uygulamaya dönüldüğü hâlde adres gelmezse 3 sn sonra "zaman".
final class ShortcutBridge {
  static let shared = ShortcutBridge()
  private var pending: FlutterResult?
  private var token = 0
  private var opening = false
  private var early: String?
  private var activeObserver: NSObjectProtocol?
  private static var hooked = false
  private static var originalOpenURL: IMP?

  func run(_ text: String, result: @escaping FlutterResult) {
    guard let url = URL(string: text) else {
      result("hata:Kestirme adresi geçersiz")
      return
    }
    ShortcutBridge.hookSceneOpenURL()
    if let previous = pending {
      pending = nil
      previous("iptal")
    }
    clearObserver()
    token += 1
    let my = token
    early = nil
    opening = true
    pending = result
    UIApplication.shared.open(url, options: [:]) { [weak self] opened in
      guard let self = self else { return }
      self.opening = false
      guard opened else {
        self.finish("hata:Kestirmeler uygulaması açılamadı", token: my)
        return
      }
      if let e = self.early {
        self.early = nil
        self.finish(e, token: my)
        return
      }
      self.activeObserver = NotificationCenter.default.addObserver(
        forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
      ) { [weak self] _ in
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self?.finish("zaman", token: my) }
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self] in self?.finish("zaman", token: my) }
    }
  }

  /// Bizim kestirme dönüş adresimizse işlenir ve true döner.
  @discardableResult
  func handle(_ url: URL) -> Bool {
    // Sürüme göre adres: egitimasistanim (tam) ya da egitimasistanimsinav (yalnız Sınav)
    guard let scheme = url.scheme, scheme.hasPrefix("egitimasistanim"), url.host == "kestirme" else { return false }
    let kind: String
    switch url.lastPathComponent {
    case "ok": kind = "ok"
    case "iptal": kind = "iptal"
    case "hata":
      let message = URLComponents(url: url, resolvingAgainstBaseURL: false)?
        .queryItems?.first(where: { $0.name == "errorMessage" })?.value ?? ""
      kind = "hata:" + message
    default: return true
    }
    if opening {
      early = kind
      return true
    }
    finish(kind, token: token)
    return true
  }

  private func clearObserver() {
    if let o = activeObserver {
      NotificationCenter.default.removeObserver(o)
      activeObserver = nil
    }
  }

  private func finish(_ kind: String, token my: Int) {
    guard my == token, let p = pending else { return }
    pending = nil
    clearObserver()
    p(kind)
  }

  /// UIScene düzeninde adresler FlutterSceneDelegate'in scene(_:openURLContexts:) yöntemine gelir. O yöntem çalışma anında
  /// sarılır: kestirme dönüşleri burada işlenir, ötekiler Flutter'ın kendi yöntemine (varsa) geçer.
  static func hookSceneOpenURL() {
    guard !hooked, let cls = NSClassFromString("FlutterSceneDelegate") else { return }
    hooked = true
    let sel = NSSelectorFromString("scene:openURLContexts:")
    typealias Fn = @convention(c) (AnyObject, Selector, UIScene, Set<UIOpenURLContext>) -> Void
    let block: @convention(block) (AnyObject, UIScene, Set<UIOpenURLContext>) -> Void = { obj, scene, contexts in
      var rest = Set<UIOpenURLContext>()
      for c in contexts where !ShortcutBridge.shared.handle(c.url) { rest.insert(c) }
      if !rest.isEmpty, let orig = ShortcutBridge.originalOpenURL {
        unsafeBitCast(orig, to: Fn.self)(obj, sel, scene, rest)
      }
    }
    let imp = imp_implementationWithBlock(block as Any)
    if let m = class_getInstanceMethod(cls, sel) {
      originalOpenURL = method_setImplementation(m, imp)
    } else {
      class_addMethod(cls, sel, imp, "v@:@@")
    }
  }
}
