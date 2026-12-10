// ÜRETİLMİŞ DOSYA: tools/rapor_sinama_uret.py <Windows klasörü> > test/rapor_test.dart
// Beklenen değerleri Windows programı (sk/say.py, sk/app.py) üretir; elle değiştirmeyin.
import 'dart:io';

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/audio/tts_service.dart';
import 'package:egitim_asistani/camera/camera_source.dart';
import 'package:egitim_asistani/sinav/exam_commands.dart';
import 'package:egitim_asistani/sinav/exam_flow.dart';
import 'package:egitim_asistani/sinav/exam_say.dart';
import 'package:egitim_asistani/sinav/exam_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _System extends ExamSystem {
  (bool, bool, List<(String, bool)>) net = (true, true, [('Gemini', true)]);
  (bool, List<String>) mic = (true, ['USB Mikrofon']);
  (bool?, List<String>) out = (true, ['Bluetooth Kulaklık']);
  BatteryInfo? power = (percent: 64, charging: false, lowPower: false, hasBattery: true);
  int? heat = 0;
  (int?, int?, int?) mem = (4096, 180, 51200);
  bool live = true;

  @override
  Future<(bool, bool, List<(String, bool)>)> internet() async => net;
  @override
  Future<(bool, List<String>)> microphone() async => mic;
  @override
  Future<(bool?, List<String>)> outputs() async => out;
  @override
  Future<BatteryInfo?> battery() async => power;
  @override
  Future<int?> thermal() async => heat;
  @override
  Future<(int?, int?, int?)> memory() async => mem;
  @override
  bool get cameraLive => live;
}

class _Broken extends _System {
  @override
  Future<BatteryInfo?> battery() async => throw StateError('okunamadı');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('rapor sabitleri ve komut tabloları Windows programıyla aynı', () {
    expect(lowMemoryMb, 250);
    expect(lowDiskMb, 200);
    expect(lowVolume, 30);
    expect(minVolume, 20);
    expect(volumeStep, 10);
    expect(sayVolumeAlreadyMax, "Ses zaten en yüksek düzeyde. Daha fazlası için cihazın ses tuşlarını kullanın.");
    expect(sayCameraSettingBusy, "Kamera çalışırken ayar değiştirilemez. Çekim bitince tekrar söyleyin.");
    expect(sayHelpText, "Komutlar: Taramayı başlat. Otomatik başlat. Durdur. PDF gönder. Tekrar oku. Cevapları tekrarla. Son cevabı tekrarla. Beşinci sorunun cevabını tekrarla. Cevapsız soruları söyle. Bölümü tamamla. Testi bitir. Yeni test. Durum. Genel rapor. Sesi aç. Sesi kıs. Söylediğimi duymadıysanız bir daha söyle deyin.");
    expect(reportKinds, ["internet", "microphone", "headphones", "sound", "camera", "camera_battery", "battery", "thermal", "memory", "general"]);
    expect(reportCommands, {"report:internet": "internet raporu, internet durumu, internet var mı, bağlantı durumu, bağlantı raporu", "report:microphone": "mikrofon durumu, mikrofon raporu, mikrofon çalışıyor mu, beni duyuyor musun", "report:headphones": "kulaklık durumu, kulaklık raporu, kulaklık bağlı mı", "report:camera": "kamera durumu, kamera raporu, kamera ayarları", "report:camera_battery": "kamera pili, kamera şarjı, kameranın pili, kameranın şarjı", "report:battery": "şarj durumu, şarj raporu, şarj kaç, pil durumu, pil raporu, pil kaç", "report:thermal": "ısı durumu, ısı raporu, sıcaklık durumu, ısındı mı", "report:memory": "ram durumu, ram raporu, bellek durumu, bellek raporu, hafıza durumu, depolama durumu", "report:general": "genel rapor, sistem raporu, rapor ver, tüm raporlar, tüm raporları söyle", "report:sound": "ses seviyesi kaç, ses seviyesi, ses durumu, ses raporu"});
    expect(settingCommands, {"set:quality:1": "görüntü kalitesini yüksek yap, kaliteyi yüksek yap, görüntü kalitesi yüksek olsun, kaliteyi yükselt", "set:quality:0": "görüntü kalitesini düşük yap, kaliteyi düşük yap, görüntü kalitesi düşük olsun, kaliteyi düşür", "set:series_guidance:1": "toplu çekimde konumlandırmayı aç, konumlandırma desteğini aç", "set:series_guidance:0": "toplu çekimde konumlandırmayı kapat, konumlandırma desteğini kapat", "set:preview:1": "canlı önizlemeyi aç, önizlemeyi aç", "set:preview:0": "canlı önizlemeyi kapat, önizlemeyi kapat", "set:guidance_frame:1": "kadrajı dikey yap, kadraj dikey olsun, kadrajı dikeye al", "set:guidance_frame:0": "kadrajı yatay yap, kadraj yatay olsun, kadrajı yataya al", "set:image_orientation:rotate180": "görüntüyü ters çevir, görüntüyü yüz seksen derece çevir, görüntü yönünü ters yap, görüntüyü ters yap, görüntüyü tersine çevir", "set:image_orientation:right90": "görüntüyü sağa çevir, görüntüyü sağa döndür, görüntü yönünü sağa çevir, görüntü yönünü sağa yap", "set:image_orientation:left90": "görüntüyü sola çevir, görüntüyü sola döndür, görüntü yönünü sola çevir, görüntü yönünü sola yap", "set:image_orientation:normal": "görüntüyü normal yap, görüntü yönünü normal yap, görüntüyü düz yap, görüntüyü düzelt", "set:enhancement:2": "iyileştirmeyi güçlü yap, iyileştirme güçlü olsun, güçlü iyileştirme", "set:enhancement:1": "iyileştirmeyi hafif yap, iyileştirme hafif olsun, iyileştirmeyi aç, hafif iyileştirme", "set:enhancement:0": "iyileştirmeyi kapat, iyileştirme kapalı olsun, iyileştirme olmasın", "set:video:1": "videoyu gönder, videoyu da gönder, video gönderilsin, videoyu aç, video açık olsun, videoyu kullan", "set:video:0": "videoyu gönderme, videoyu kapat, video gönderilmesin, video kapalı olsun, videoyu kullanma"});
    expect(volumeCommandPhrases(), {"volume:100": "sesi yüzde yüz yap, ses seviyesini yüzde yüz yap, ses yüzde yüz olsun, sesi sonuna kadar aç, sesi tamamen aç", "volume:90": "sesi yüzde doksan yap, ses seviyesini yüzde doksan yap, ses yüzde doksan olsun", "volume:80": "sesi yüzde seksen yap, ses seviyesini yüzde seksen yap, ses yüzde seksen olsun", "volume:70": "sesi yüzde yetmiş yap, ses seviyesini yüzde yetmiş yap, ses yüzde yetmiş olsun", "volume:60": "sesi yüzde altmış yap, ses seviyesini yüzde altmış yap, ses yüzde altmış olsun", "volume:50": "sesi yüzde elli yap, ses seviyesini yüzde elli yap, ses yüzde elli olsun", "volume:40": "sesi yüzde kırk yap, ses seviyesini yüzde kırk yap, ses yüzde kırk olsun", "volume:30": "sesi yüzde otuz yap, ses seviyesini yüzde otuz yap, ses yüzde otuz olsun", "volume:20": "sesi yüzde yirmi yap, ses seviyesini yüzde yirmi yap, ses yüzde yirmi olsun", "volume:10": "sesi yüzde on yap, ses seviyesini yüzde on yap, ses yüzde on olsun", "volume:up": "sesi aç, sesi artır, sesi yükselt", "volume:down": "sesi kıs, sesi azalt, sesi düşür"});
    expect(videoSecondsPhrases(), {"set:video_seconds:15": "video süresini on beş saniye yap, video süresi on beş saniye olsun, çekim süresini on beş saniye yap", "set:video_seconds:14": "video süresini on dört saniye yap, video süresi on dört saniye olsun, çekim süresini on dört saniye yap", "set:video_seconds:13": "video süresini on üç saniye yap, video süresi on üç saniye olsun, çekim süresini on üç saniye yap", "set:video_seconds:12": "video süresini on iki saniye yap, video süresi on iki saniye olsun, çekim süresini on iki saniye yap", "set:video_seconds:11": "video süresini on bir saniye yap, video süresi on bir saniye olsun, çekim süresini on bir saniye yap", "set:video_seconds:10": "video süresini on saniye yap, video süresi on saniye olsun, çekim süresini on saniye yap", "set:video_seconds:9": "video süresini dokuz saniye yap, video süresi dokuz saniye olsun, çekim süresini dokuz saniye yap", "set:video_seconds:8": "video süresini sekiz saniye yap, video süresi sekiz saniye olsun, çekim süresini sekiz saniye yap", "set:video_seconds:7": "video süresini yedi saniye yap, video süresi yedi saniye olsun, çekim süresini yedi saniye yap", "set:video_seconds:6": "video süresini altı saniye yap, video süresi altı saniye olsun, çekim süresini altı saniye yap", "set:video_seconds:5": "video süresini beş saniye yap, video süresi beş saniye olsun, çekim süresini beş saniye yap", "set:video_seconds:4": "video süresini dört saniye yap, video süresi dört saniye olsun, çekim süresini dört saniye yap", "set:video_seconds:3": "video süresini üç saniye yap, video süresi üç saniye olsun, çekim süresini üç saniye yap"});
    expect(trialCommands, {"trial": "deneme çekimi, deneme çekimi yap, deneme çekimini başlat, deneme çekimi başlat, deneme çekelim"});
    expect(sayTrialNotReady, "Deneme çekimi için kamera hazır olmalı. Başlat'tan sonra kamera bağlanınca söyleyin.");
    expect(sayTrialBusy, "Deneme çekimi zaten sürüyor.");
    expect(sayTrialFailed, "Deneme çekimi yapılamadı.");
  });

  test('rapor ve ayar cümleleri aynı', () {
    expect(megabytes(-5), "0 megabayt");
    expect(megabytes(0), "0 megabayt");
    expect(megabytes(1), "1 megabayt");
    expect(megabytes(412), "412 megabayt");
    expect(megabytes(999), "999 megabayt");
    expect(megabytes(1000), "1 gigabayt");
    expect(megabytes(1024), "1 gigabayt");
    expect(megabytes(1280), "1,3 gigabayt");
    expect(megabytes(1792), "1,8 gigabayt");
    expect(megabytes(1946), "1,9 gigabayt");
    expect(megabytes(2048), "2 gigabayt");
    expect(megabytes(51200), "50 gigabayt");
    expect(megabytes(10240), "10 gigabayt");
    expect(megabytes(1536), "1,5 gigabayt");
    expect(megabytes(1075), "1 gigabayt");
    expect(megabytes(1076), "1,1 gigabayt");
    expect(reportInternet(false, false, engines: [], phone: false), "İnternet yok. Bilgisayar hiçbir ağa bağlı değil.");
    expect(reportInternet(false, false, engines: [], phone: true), "İnternet yok. Telefon hiçbir ağa bağlı değil.");
    expect(reportInternet(false, false, engines: [("Gemini", true)], phone: false), "İnternet yok. Bilgisayar hiçbir ağa bağlı değil.");
    expect(reportInternet(false, false, engines: [("Gemini", true)], phone: true), "İnternet yok. Telefon hiçbir ağa bağlı değil.");
    expect(reportInternet(false, false, engines: [("Gemini", false)], phone: false), "İnternet yok. Bilgisayar hiçbir ağa bağlı değil.");
    expect(reportInternet(false, false, engines: [("Gemini", false)], phone: true), "İnternet yok. Telefon hiçbir ağa bağlı değil.");
    expect(reportInternet(false, false, engines: [("Gemini", true), ("Claude", false), ("ChatGPT", true)], phone: false), "İnternet yok. Bilgisayar hiçbir ağa bağlı değil.");
    expect(reportInternet(false, false, engines: [("Gemini", true), ("Claude", false), ("ChatGPT", true)], phone: true), "İnternet yok. Telefon hiçbir ağa bağlı değil.");
    expect(reportInternet(false, true, engines: [], phone: false), "İnternet yok. Bilgisayar hiçbir ağa bağlı değil.");
    expect(reportInternet(false, true, engines: [], phone: true), "İnternet yok. Telefon hiçbir ağa bağlı değil.");
    expect(reportInternet(false, true, engines: [("Gemini", true)], phone: false), "İnternet yok. Bilgisayar hiçbir ağa bağlı değil.");
    expect(reportInternet(false, true, engines: [("Gemini", true)], phone: true), "İnternet yok. Telefon hiçbir ağa bağlı değil.");
    expect(reportInternet(false, true, engines: [("Gemini", false)], phone: false), "İnternet yok. Bilgisayar hiçbir ağa bağlı değil.");
    expect(reportInternet(false, true, engines: [("Gemini", false)], phone: true), "İnternet yok. Telefon hiçbir ağa bağlı değil.");
    expect(reportInternet(false, true, engines: [("Gemini", true), ("Claude", false), ("ChatGPT", true)], phone: false), "İnternet yok. Bilgisayar hiçbir ağa bağlı değil.");
    expect(reportInternet(false, true, engines: [("Gemini", true), ("Claude", false), ("ChatGPT", true)], phone: true), "İnternet yok. Telefon hiçbir ağa bağlı değil.");
    expect(reportInternet(true, false, engines: [], phone: false), "Ağa bağlısınız ama internete ulaşılamıyor.");
    expect(reportInternet(true, false, engines: [], phone: true), "Ağa bağlısınız ama internete ulaşılamıyor.");
    expect(reportInternet(true, false, engines: [("Gemini", true)], phone: false), "Ağa bağlısınız ama internete ulaşılamıyor.");
    expect(reportInternet(true, false, engines: [("Gemini", true)], phone: true), "Ağa bağlısınız ama internete ulaşılamıyor.");
    expect(reportInternet(true, false, engines: [("Gemini", false)], phone: false), "Ağa bağlısınız ama internete ulaşılamıyor.");
    expect(reportInternet(true, false, engines: [("Gemini", false)], phone: true), "Ağa bağlısınız ama internete ulaşılamıyor.");
    expect(reportInternet(true, false, engines: [("Gemini", true), ("Claude", false), ("ChatGPT", true)], phone: false), "Ağa bağlısınız ama internete ulaşılamıyor.");
    expect(reportInternet(true, false, engines: [("Gemini", true), ("Claude", false), ("ChatGPT", true)], phone: true), "Ağa bağlısınız ama internete ulaşılamıyor.");
    expect(reportInternet(true, true, engines: [], phone: false), "İnternet var.");
    expect(reportInternet(true, true, engines: [], phone: true), "İnternet var.");
    expect(reportInternet(true, true, engines: [("Gemini", true)], phone: false), "İnternet var. Gemini sunucusuna ulaşılıyor.");
    expect(reportInternet(true, true, engines: [("Gemini", true)], phone: true), "İnternet var. Gemini sunucusuna ulaşılıyor.");
    expect(reportInternet(true, true, engines: [("Gemini", false)], phone: false), "İnternet var. Gemini sunucusuna ulaşılamıyor.");
    expect(reportInternet(true, true, engines: [("Gemini", false)], phone: true), "İnternet var. Gemini sunucusuna ulaşılamıyor.");
    expect(reportInternet(true, true, engines: [("Gemini", true), ("Claude", false), ("ChatGPT", true)], phone: false), "İnternet var. Gemini sunucusuna ulaşılıyor. Claude sunucusuna ulaşılamıyor. ChatGPT sunucusuna ulaşılıyor.");
    expect(reportInternet(true, true, engines: [("Gemini", true), ("Claude", false), ("ChatGPT", true)], phone: true), "İnternet var. Gemini sunucusuna ulaşılıyor. Claude sunucusuna ulaşılamıyor. ChatGPT sunucusuna ulaşılıyor.");
    expect(reportHeadphones(true, []), "Kulaklık bağlı.");
    expect(reportHeadphones(true, ["AirPods"]), "Kulaklık bağlı: AirPods.");
    expect(reportHeadphones(true, ["Hoparlör", "HDMI"]), "Kulaklık bağlı: Hoparlör, HDMI.");
    expect(reportHeadphones(false, []), "Kulaklık bağlı görünmüyor.");
    expect(reportHeadphones(false, ["AirPods"]), "Kulaklık bağlı görünmüyor. Ses şuradan çıkıyor: AirPods.");
    expect(reportHeadphones(false, ["Hoparlör", "HDMI"]), "Kulaklık bağlı görünmüyor. Ses şuradan çıkıyor: Hoparlör, HDMI.");
    expect(reportHeadphones(null, []), "Ses çıkış cihazı okunamadı.");
    expect(reportHeadphones(null, ["AirPods"]), "Kulaklık bağlı görünmüyor. Ses şuradan çıkıyor: AirPods.");
    expect(reportHeadphones(null, ["Hoparlör", "HDMI"]), "Kulaklık bağlı görünmüyor. Ses şuradan çıkıyor: Hoparlör, HDMI.");
    expect(reportMicrophone(true, []), "Mikrofon hazır. Sizi duyuyorum.");
    expect(reportMicrophone(true, ["Kulaklık"]), "Mikrofon bağlı: Kulaklık. Sizi duyuyorum.");
    expect(reportMicrophone(true, ["USB Mikrofon", "Dahili"]), "Mikrofon bağlı: USB Mikrofon, Dahili. Sizi duyuyorum.");
    expect(reportMicrophone(false, []), "Mikrofon şu anda kullanılamıyor. Sesli komutlar çalışmaz; tarama ekrandaki düğmelerle sürdürülebilir.");
    expect(reportMicrophone(false, ["Kulaklık"]), "Mikrofon şu anda kullanılamıyor. Sesli komutlar çalışmaz; tarama ekrandaki düğmelerle sürdürülebilir.");
    expect(reportMicrophone(false, ["USB Mikrofon", "Dahili"]), "Mikrofon şu anda kullanılamıyor. Sesli komutlar çalışmaz; tarama ekrandaki düğmelerle sürdürülebilir.");
    expect(reportSound(20, true), "Ses seviyesi yüzde 20. Çok düşük; sesi aç diyebilirsiniz. Ses kulaklığa gidiyor.");
    expect(reportSound(20, false), "Ses seviyesi yüzde 20. Çok düşük; sesi aç diyebilirsiniz. Ses kulaklığa gitmiyor.");
    expect(reportSound(20, null), "Ses seviyesi yüzde 20. Çok düşük; sesi aç diyebilirsiniz.");
    expect(reportSound(29, true), "Ses seviyesi yüzde 29. Çok düşük; sesi aç diyebilirsiniz. Ses kulaklığa gidiyor.");
    expect(reportSound(29, false), "Ses seviyesi yüzde 29. Çok düşük; sesi aç diyebilirsiniz. Ses kulaklığa gitmiyor.");
    expect(reportSound(29, null), "Ses seviyesi yüzde 29. Çok düşük; sesi aç diyebilirsiniz.");
    expect(reportSound(30, true), "Ses seviyesi yüzde 30. Ses kulaklığa gidiyor.");
    expect(reportSound(30, false), "Ses seviyesi yüzde 30. Ses kulaklığa gitmiyor.");
    expect(reportSound(30, null), "Ses seviyesi yüzde 30.");
    expect(reportSound(50, true), "Ses seviyesi yüzde 50. Ses kulaklığa gidiyor.");
    expect(reportSound(50, false), "Ses seviyesi yüzde 50. Ses kulaklığa gitmiyor.");
    expect(reportSound(50, null), "Ses seviyesi yüzde 50.");
    expect(reportSound(100, true), "Ses seviyesi yüzde 100. Ses kulaklığa gidiyor.");
    expect(reportSound(100, false), "Ses seviyesi yüzde 100. Ses kulaklığa gitmiyor.");
    expect(reportSound(100, null), "Ses seviyesi yüzde 100.");
    expect(reportBattery(null, charging: false, lowPower: false, phone: false), "Bilgisayarın şarj durumu okunamıyor.");
    expect(reportBattery(null, charging: false, lowPower: false, phone: true), "Telefonun şarj durumu okunamıyor.");
    expect(reportBattery(null, charging: false, lowPower: true, phone: false), "Bilgisayarın şarj durumu okunamıyor.");
    expect(reportBattery(null, charging: false, lowPower: true, phone: true), "Telefonun şarj durumu okunamıyor.");
    expect(reportBattery(null, charging: true, lowPower: false, phone: false), "Bilgisayarın şarj durumu okunamıyor.");
    expect(reportBattery(null, charging: true, lowPower: false, phone: true), "Telefonun şarj durumu okunamıyor.");
    expect(reportBattery(null, charging: true, lowPower: true, phone: false), "Bilgisayarın şarj durumu okunamıyor.");
    expect(reportBattery(null, charging: true, lowPower: true, phone: true), "Telefonun şarj durumu okunamıyor.");
    expect(reportBattery(0, charging: false, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 0. Şarj düşük; bilgisayarı şarja takın.");
    expect(reportBattery(0, charging: false, lowPower: false, phone: true), "Telefonun şarjı yüzde 0. Şarj düşük; telefonu şarja takın.");
    expect(reportBattery(0, charging: false, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 0. Şarj düşük; bilgisayarı şarja takın. Düşük güç modu açık.");
    expect(reportBattery(0, charging: false, lowPower: true, phone: true), "Telefonun şarjı yüzde 0. Şarj düşük; telefonu şarja takın. Düşük güç modu açık.");
    expect(reportBattery(0, charging: true, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 0, şarjda.");
    expect(reportBattery(0, charging: true, lowPower: false, phone: true), "Telefonun şarjı yüzde 0, şarjda.");
    expect(reportBattery(0, charging: true, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 0, şarjda. Düşük güç modu açık.");
    expect(reportBattery(0, charging: true, lowPower: true, phone: true), "Telefonun şarjı yüzde 0, şarjda. Düşük güç modu açık.");
    expect(reportBattery(15, charging: false, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 15. Şarj düşük; bilgisayarı şarja takın.");
    expect(reportBattery(15, charging: false, lowPower: false, phone: true), "Telefonun şarjı yüzde 15. Şarj düşük; telefonu şarja takın.");
    expect(reportBattery(15, charging: false, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 15. Şarj düşük; bilgisayarı şarja takın. Düşük güç modu açık.");
    expect(reportBattery(15, charging: false, lowPower: true, phone: true), "Telefonun şarjı yüzde 15. Şarj düşük; telefonu şarja takın. Düşük güç modu açık.");
    expect(reportBattery(15, charging: true, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 15, şarjda.");
    expect(reportBattery(15, charging: true, lowPower: false, phone: true), "Telefonun şarjı yüzde 15, şarjda.");
    expect(reportBattery(15, charging: true, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 15, şarjda. Düşük güç modu açık.");
    expect(reportBattery(15, charging: true, lowPower: true, phone: true), "Telefonun şarjı yüzde 15, şarjda. Düşük güç modu açık.");
    expect(reportBattery(20, charging: false, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 20. Şarj düşük; bilgisayarı şarja takın.");
    expect(reportBattery(20, charging: false, lowPower: false, phone: true), "Telefonun şarjı yüzde 20. Şarj düşük; telefonu şarja takın.");
    expect(reportBattery(20, charging: false, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 20. Şarj düşük; bilgisayarı şarja takın. Düşük güç modu açık.");
    expect(reportBattery(20, charging: false, lowPower: true, phone: true), "Telefonun şarjı yüzde 20. Şarj düşük; telefonu şarja takın. Düşük güç modu açık.");
    expect(reportBattery(20, charging: true, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 20, şarjda.");
    expect(reportBattery(20, charging: true, lowPower: false, phone: true), "Telefonun şarjı yüzde 20, şarjda.");
    expect(reportBattery(20, charging: true, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 20, şarjda. Düşük güç modu açık.");
    expect(reportBattery(20, charging: true, lowPower: true, phone: true), "Telefonun şarjı yüzde 20, şarjda. Düşük güç modu açık.");
    expect(reportBattery(21, charging: false, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 21.");
    expect(reportBattery(21, charging: false, lowPower: false, phone: true), "Telefonun şarjı yüzde 21.");
    expect(reportBattery(21, charging: false, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 21. Düşük güç modu açık.");
    expect(reportBattery(21, charging: false, lowPower: true, phone: true), "Telefonun şarjı yüzde 21. Düşük güç modu açık.");
    expect(reportBattery(21, charging: true, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 21, şarjda.");
    expect(reportBattery(21, charging: true, lowPower: false, phone: true), "Telefonun şarjı yüzde 21, şarjda.");
    expect(reportBattery(21, charging: true, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 21, şarjda. Düşük güç modu açık.");
    expect(reportBattery(21, charging: true, lowPower: true, phone: true), "Telefonun şarjı yüzde 21, şarjda. Düşük güç modu açık.");
    expect(reportBattery(64, charging: false, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 64.");
    expect(reportBattery(64, charging: false, lowPower: false, phone: true), "Telefonun şarjı yüzde 64.");
    expect(reportBattery(64, charging: false, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 64. Düşük güç modu açık.");
    expect(reportBattery(64, charging: false, lowPower: true, phone: true), "Telefonun şarjı yüzde 64. Düşük güç modu açık.");
    expect(reportBattery(64, charging: true, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 64, şarjda.");
    expect(reportBattery(64, charging: true, lowPower: false, phone: true), "Telefonun şarjı yüzde 64, şarjda.");
    expect(reportBattery(64, charging: true, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 64, şarjda. Düşük güç modu açık.");
    expect(reportBattery(64, charging: true, lowPower: true, phone: true), "Telefonun şarjı yüzde 64, şarjda. Düşük güç modu açık.");
    expect(reportBattery(100, charging: false, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 100.");
    expect(reportBattery(100, charging: false, lowPower: false, phone: true), "Telefonun şarjı yüzde 100.");
    expect(reportBattery(100, charging: false, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 100. Düşük güç modu açık.");
    expect(reportBattery(100, charging: false, lowPower: true, phone: true), "Telefonun şarjı yüzde 100. Düşük güç modu açık.");
    expect(reportBattery(100, charging: true, lowPower: false, phone: false), "Bilgisayarın şarjı yüzde 100, şarjda.");
    expect(reportBattery(100, charging: true, lowPower: false, phone: true), "Telefonun şarjı yüzde 100, şarjda.");
    expect(reportBattery(100, charging: true, lowPower: true, phone: false), "Bilgisayarın şarjı yüzde 100, şarjda. Düşük güç modu açık.");
    expect(reportBattery(100, charging: true, lowPower: true, phone: true), "Telefonun şarjı yüzde 100, şarjda. Düşük güç modu açık.");
    expect(reportBattery(null, hasBattery: false), "Bu bilgisayarda pil yok; prize bağlı çalışıyor.");
    expect(reportBattery(50, phone: true, hasBattery: false), "Bu bilgisayarda pil yok; prize bağlı çalışıyor.");
    expect(reportThermal(null, phone: false), "Bilgisayarın ısısı okunamıyor.");
    expect(reportThermal(null, phone: true), "Telefonun ısısı okunamıyor.");
    expect(reportThermal(0, phone: false), "Bilgisayarın ısısı normal.");
    expect(reportThermal(0, phone: true), "Telefonun ısısı normal.");
    expect(reportThermal(1, phone: false), "Bilgisayar biraz ısındı.");
    expect(reportThermal(1, phone: true), "Telefon biraz ısındı.");
    expect(reportThermal(2, phone: false), "Bilgisayar ısındı ve yavaşlayabilir. Serin bir yere koyun.");
    expect(reportThermal(2, phone: true), "Telefon ısındı ve yavaşlayabilir. Serin bir yere koyun.");
    expect(reportThermal(3, phone: false), "Bilgisayar çok sıcak. Hemen serin bir yere koyun; kapanabilir.");
    expect(reportThermal(3, phone: true), "Telefon çok sıcak. Hemen serin bir yere koyun; kapanabilir.");
    expect(reportMemory(availableMb: null, footprintMb: null, freeDiskMb: null), "Bellek bilgisi okunamadı.");
    expect(reportMemory(availableMb: null, footprintMb: null, freeDiskMb: 150), "Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: null, footprintMb: null, freeDiskMb: 199), "Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: null, footprintMb: null, freeDiskMb: 200), "Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: null, footprintMb: null, freeDiskMb: 51200), "Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: null, footprintMb: 180, freeDiskMb: null), "Program 180 megabayt kullanıyor.");
    expect(reportMemory(availableMb: null, footprintMb: 180, freeDiskMb: 150), "Program 180 megabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: null, footprintMb: 180, freeDiskMb: 199), "Program 180 megabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: null, footprintMb: 180, freeDiskMb: 200), "Program 180 megabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: null, footprintMb: 180, freeDiskMb: 51200), "Program 180 megabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: null, footprintMb: 1500, freeDiskMb: null), "Program 1,5 gigabayt kullanıyor.");
    expect(reportMemory(availableMb: null, footprintMb: 1500, freeDiskMb: 150), "Program 1,5 gigabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: null, footprintMb: 1500, freeDiskMb: 199), "Program 1,5 gigabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: null, footprintMb: 1500, freeDiskMb: 200), "Program 1,5 gigabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: null, footprintMb: 1500, freeDiskMb: 51200), "Program 1,5 gigabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 100, footprintMb: null, freeDiskMb: null), "Kalan bellek yaklaşık 100 megabayt. Bellek az.");
    expect(reportMemory(availableMb: 100, footprintMb: null, freeDiskMb: 150), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 100, footprintMb: null, freeDiskMb: 199), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 100, footprintMb: null, freeDiskMb: 200), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 100, footprintMb: null, freeDiskMb: 51200), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 100, footprintMb: 180, freeDiskMb: null), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 180 megabayt kullanıyor.");
    expect(reportMemory(availableMb: 100, footprintMb: 180, freeDiskMb: 150), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 180 megabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 100, footprintMb: 180, freeDiskMb: 199), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 180 megabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 100, footprintMb: 180, freeDiskMb: 200), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 180 megabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 100, footprintMb: 180, freeDiskMb: 51200), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 180 megabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 100, footprintMb: 1500, freeDiskMb: null), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor.");
    expect(reportMemory(availableMb: 100, footprintMb: 1500, freeDiskMb: 150), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 100, footprintMb: 1500, freeDiskMb: 199), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 100, footprintMb: 1500, freeDiskMb: 200), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 100, footprintMb: 1500, freeDiskMb: 51200), "Kalan bellek yaklaşık 100 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 249, footprintMb: null, freeDiskMb: null), "Kalan bellek yaklaşık 249 megabayt. Bellek az.");
    expect(reportMemory(availableMb: 249, footprintMb: null, freeDiskMb: 150), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 249, footprintMb: null, freeDiskMb: 199), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 249, footprintMb: null, freeDiskMb: 200), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 249, footprintMb: null, freeDiskMb: 51200), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 249, footprintMb: 180, freeDiskMb: null), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 180 megabayt kullanıyor.");
    expect(reportMemory(availableMb: 249, footprintMb: 180, freeDiskMb: 150), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 180 megabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 249, footprintMb: 180, freeDiskMb: 199), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 180 megabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 249, footprintMb: 180, freeDiskMb: 200), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 180 megabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 249, footprintMb: 180, freeDiskMb: 51200), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 180 megabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 249, footprintMb: 1500, freeDiskMb: null), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor.");
    expect(reportMemory(availableMb: 249, footprintMb: 1500, freeDiskMb: 150), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 249, footprintMb: 1500, freeDiskMb: 199), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 249, footprintMb: 1500, freeDiskMb: 200), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 249, footprintMb: 1500, freeDiskMb: 51200), "Kalan bellek yaklaşık 249 megabayt. Bellek az. Program 1,5 gigabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 250, footprintMb: null, freeDiskMb: null), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli.");
    expect(reportMemory(availableMb: 250, footprintMb: null, freeDiskMb: 150), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 250, footprintMb: null, freeDiskMb: 199), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 250, footprintMb: null, freeDiskMb: 200), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 250, footprintMb: null, freeDiskMb: 51200), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 250, footprintMb: 180, freeDiskMb: null), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 180 megabayt kullanıyor.");
    expect(reportMemory(availableMb: 250, footprintMb: 180, freeDiskMb: 150), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 250, footprintMb: 180, freeDiskMb: 199), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 250, footprintMb: 180, freeDiskMb: 200), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 250, footprintMb: 180, freeDiskMb: 51200), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 250, footprintMb: 1500, freeDiskMb: null), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor.");
    expect(reportMemory(availableMb: 250, footprintMb: 1500, freeDiskMb: 150), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 250, footprintMb: 1500, freeDiskMb: 199), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 250, footprintMb: 1500, freeDiskMb: 200), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 250, footprintMb: 1500, freeDiskMb: 51200), "Kalan bellek yaklaşık 250 megabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 4096, footprintMb: null, freeDiskMb: null), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli.");
    expect(reportMemory(availableMb: 4096, footprintMb: null, freeDiskMb: 150), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 4096, footprintMb: null, freeDiskMb: 199), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 4096, footprintMb: null, freeDiskMb: 200), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 4096, footprintMb: null, freeDiskMb: 51200), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 4096, footprintMb: 180, freeDiskMb: null), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 180 megabayt kullanıyor.");
    expect(reportMemory(availableMb: 4096, footprintMb: 180, freeDiskMb: 150), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 4096, footprintMb: 180, freeDiskMb: 199), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 4096, footprintMb: 180, freeDiskMb: 200), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 4096, footprintMb: 180, freeDiskMb: 51200), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportMemory(availableMb: 4096, footprintMb: 1500, freeDiskMb: null), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor.");
    expect(reportMemory(availableMb: 4096, footprintMb: 1500, freeDiskMb: 150), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor. Boş depolama 150 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 4096, footprintMb: 1500, freeDiskMb: 199), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor. Boş depolama 199 megabayt. Depolama az.");
    expect(reportMemory(availableMb: 4096, footprintMb: 1500, freeDiskMb: 200), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor. Boş depolama 200 megabayt.");
    expect(reportMemory(availableMb: 4096, footprintMb: 1500, freeDiskMb: 51200), "Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 1,5 gigabayt kullanıyor. Boş depolama 50 gigabayt.");
    expect(reportCamera("Wi-Fi kamera", live: false, highQuality: false, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: Wi-Fi kamera. Kamera bağlı değil. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("Wi-Fi kamera", live: false, highQuality: false, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: Wi-Fi kamera. Kamera bağlı değil. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("Wi-Fi kamera", live: false, highQuality: false, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: Wi-Fi kamera. Kamera bağlı değil. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("Wi-Fi kamera", live: false, highQuality: false, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: Wi-Fi kamera. Kamera bağlı değil. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("Wi-Fi kamera", live: false, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: Wi-Fi kamera. Kamera bağlı değil. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("Wi-Fi kamera", live: false, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: Wi-Fi kamera. Kamera bağlı değil. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("Wi-Fi kamera", live: false, highQuality: true, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: Wi-Fi kamera. Kamera bağlı değil. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("Wi-Fi kamera", live: false, highQuality: true, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: Wi-Fi kamera. Kamera bağlı değil. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("Wi-Fi kamera", live: true, highQuality: false, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("Wi-Fi kamera", live: true, highQuality: false, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("Wi-Fi kamera", live: true, highQuality: false, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("Wi-Fi kamera", live: true, highQuality: false, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("Wi-Fi kamera", live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("Wi-Fi kamera", live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("Wi-Fi kamera", live: true, highQuality: true, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("Wi-Fi kamera", live: true, highQuality: true, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("telefon kamerası", live: false, highQuality: false, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: telefon kamerası. Kamera bağlı değil. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("telefon kamerası", live: false, highQuality: false, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: telefon kamerası. Kamera bağlı değil. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("telefon kamerası", live: false, highQuality: false, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: telefon kamerası. Kamera bağlı değil. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("telefon kamerası", live: false, highQuality: false, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: telefon kamerası. Kamera bağlı değil. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("telefon kamerası", live: false, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: telefon kamerası. Kamera bağlı değil. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("telefon kamerası", live: false, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: telefon kamerası. Kamera bağlı değil. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("telefon kamerası", live: false, highQuality: true, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: telefon kamerası. Kamera bağlı değil. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("telefon kamerası", live: false, highQuality: true, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: telefon kamerası. Kamera bağlı değil. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("telefon kamerası", live: true, highQuality: false, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("telefon kamerası", live: true, highQuality: false, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("telefon kamerası", live: true, highQuality: false, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("telefon kamerası", live: true, highQuality: false, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi düşük. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("telefon kamerası", live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("telefon kamerası", live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera("telefon kamerası", live: true, highQuality: true, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: false), "Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme kapalı.");
    expect(reportCamera("telefon kamerası", live: true, highQuality: true, seriesGuidance: true, scanSeconds: 60, captureSeconds: 10, preview: true), "Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği açık. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportGeneral(['A.', '', 'B.']), "Genel rapor. A. B.");
    expect(volumeAlreadyMin(20), "Ses zaten en düşük sınırda, yüzde 20. Daha fazla kısılmaz.");
    expect(volumeSame(20), "Ses zaten yüzde 20.");
    expect(volumeChanged(20, "up"), "Ses açıldı. Ses seviyesi yüzde 20.");
    expect(volumeChanged(20, "up", floored: 20), "Ses en az yüzde 20 olabilir. Ses açıldı. Ses seviyesi yüzde 20.");
    expect(volumeChanged(20, "down"), "Ses kısıldı. Ses seviyesi yüzde 20.");
    expect(volumeChanged(20, "down", floored: 20), "Ses en az yüzde 20 olabilir. Ses kısıldı. Ses seviyesi yüzde 20.");
    expect(volumeChanged(20, "set"), "Ses seviyesi yüzde 20 yapıldı.");
    expect(volumeChanged(20, "set", floored: 20), "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı.");
    expect(volumeAlreadyMin(35), "Ses zaten en düşük sınırda, yüzde 35. Daha fazla kısılmaz.");
    expect(volumeSame(35), "Ses zaten yüzde 35.");
    expect(volumeChanged(35, "up"), "Ses açıldı. Ses seviyesi yüzde 35.");
    expect(volumeChanged(35, "up", floored: 20), "Ses en az yüzde 20 olabilir. Ses açıldı. Ses seviyesi yüzde 35.");
    expect(volumeChanged(35, "down"), "Ses kısıldı. Ses seviyesi yüzde 35.");
    expect(volumeChanged(35, "down", floored: 20), "Ses en az yüzde 20 olabilir. Ses kısıldı. Ses seviyesi yüzde 35.");
    expect(volumeChanged(35, "set"), "Ses seviyesi yüzde 35 yapıldı.");
    expect(volumeChanged(35, "set", floored: 20), "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 35 yapıldı.");
    expect(volumeAlreadyMin(100), "Ses zaten en düşük sınırda, yüzde 100. Daha fazla kısılmaz.");
    expect(volumeSame(100), "Ses zaten yüzde 100.");
    expect(volumeChanged(100, "up"), "Ses açıldı. Ses seviyesi yüzde 100.");
    expect(volumeChanged(100, "up", floored: 20), "Ses en az yüzde 20 olabilir. Ses açıldı. Ses seviyesi yüzde 100.");
    expect(volumeChanged(100, "down"), "Ses kısıldı. Ses seviyesi yüzde 100.");
    expect(volumeChanged(100, "down", floored: 20), "Ses en az yüzde 20 olabilir. Ses kısıldı. Ses seviyesi yüzde 100.");
    expect(volumeChanged(100, "set"), "Ses seviyesi yüzde 100 yapıldı.");
    expect(volumeChanged(100, "set", floored: 20), "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 100 yapıldı.");
    expect(volumeTarget(20, "up"), (30, "Ses açıldı. Ses seviyesi yüzde 30."));
    expect(volumeTarget(20, "down"), (20, "Ses zaten en düşük sınırda, yüzde 20. Daha fazla kısılmaz."));
    expect(volumeTarget(20, 0), (20, "Ses zaten yüzde 20."));
    expect(volumeTarget(20, 5), (20, "Ses zaten yüzde 20."));
    expect(volumeTarget(20, 20), (20, "Ses zaten yüzde 20."));
    expect(volumeTarget(20, 50), (50, "Ses seviyesi yüzde 50 yapıldı."));
    expect(volumeTarget(20, 70), (70, "Ses seviyesi yüzde 70 yapıldı."));
    expect(volumeTarget(20, 100), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(20, 150), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(25, "up"), (35, "Ses açıldı. Ses seviyesi yüzde 35."));
    expect(volumeTarget(25, "down"), (20, "Ses kısıldı. Ses seviyesi yüzde 20."));
    expect(volumeTarget(25, 0), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(25, 5), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(25, 20), (20, "Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(25, 50), (50, "Ses seviyesi yüzde 50 yapıldı."));
    expect(volumeTarget(25, 70), (70, "Ses seviyesi yüzde 70 yapıldı."));
    expect(volumeTarget(25, 100), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(25, 150), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(30, "up"), (40, "Ses açıldı. Ses seviyesi yüzde 40."));
    expect(volumeTarget(30, "down"), (20, "Ses kısıldı. Ses seviyesi yüzde 20."));
    expect(volumeTarget(30, 0), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(30, 5), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(30, 20), (20, "Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(30, 50), (50, "Ses seviyesi yüzde 50 yapıldı."));
    expect(volumeTarget(30, 70), (70, "Ses seviyesi yüzde 70 yapıldı."));
    expect(volumeTarget(30, 100), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(30, 150), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(50, "up"), (60, "Ses açıldı. Ses seviyesi yüzde 60."));
    expect(volumeTarget(50, "down"), (40, "Ses kısıldı. Ses seviyesi yüzde 40."));
    expect(volumeTarget(50, 0), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(50, 5), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(50, 20), (20, "Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(50, 50), (50, "Ses zaten yüzde 50."));
    expect(volumeTarget(50, 70), (70, "Ses seviyesi yüzde 70 yapıldı."));
    expect(volumeTarget(50, 100), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(50, 150), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(95, "up"), (100, "Ses açıldı. Ses seviyesi yüzde 100."));
    expect(volumeTarget(95, "down"), (85, "Ses kısıldı. Ses seviyesi yüzde 85."));
    expect(volumeTarget(95, 0), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(95, 5), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(95, 20), (20, "Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(95, 50), (50, "Ses seviyesi yüzde 50 yapıldı."));
    expect(volumeTarget(95, 70), (70, "Ses seviyesi yüzde 70 yapıldı."));
    expect(volumeTarget(95, 100), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(95, 150), (100, "Ses seviyesi yüzde 100 yapıldı."));
    expect(volumeTarget(100, "up"), (100, "Ses zaten en yüksek düzeyde. Daha fazlası için cihazın ses tuşlarını kullanın."));
    expect(volumeTarget(100, "down"), (90, "Ses kısıldı. Ses seviyesi yüzde 90."));
    expect(volumeTarget(100, 0), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(100, 5), (20, "Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(100, 20), (20, "Ses seviyesi yüzde 20 yapıldı."));
    expect(volumeTarget(100, 50), (50, "Ses seviyesi yüzde 50 yapıldı."));
    expect(volumeTarget(100, 70), (70, "Ses seviyesi yüzde 70 yapıldı."));
    expect(volumeTarget(100, 100), (100, "Ses zaten yüzde 100."));
    expect(volumeTarget(100, 150), (100, "Ses zaten yüzde 100."));
    expect(cameraQuality(false, already: false), "Görüntü kalitesi düşük yapıldı.");
    expect(cameraSeriesGuidance(false, already: false), "Toplu çekimde sesli konumlandırma kapatıldı. Çekim sırasında sessiz kalınacak.");
    expect(cameraPreview(false, already: false), "Canlı önizleme kapatıldı. Pil tasarrufu için ekranda görüntü görünmez.");
    expect(cameraQuality(false, already: true), "Görüntü kalitesi zaten düşük.");
    expect(cameraSeriesGuidance(false, already: true), "Toplu çekimde sesli konumlandırma zaten kapalı.");
    expect(cameraPreview(false, already: true), "Canlı önizleme zaten kapalı.");
    expect(cameraQuality(true, already: false), "Görüntü kalitesi yüksek yapıldı.");
    expect(cameraSeriesGuidance(true, already: false), "Toplu çekimde sesli konumlandırma açıldı. Çekim sürerken kamera kadrajı sesle tarif edecek.");
    expect(cameraPreview(true, already: false), "Canlı önizleme açıldı.");
    expect(cameraQuality(true, already: true), "Görüntü kalitesi zaten yüksek.");
    expect(cameraSeriesGuidance(true, already: true), "Toplu çekimde sesli konumlandırma zaten açık.");
    expect(cameraPreview(true, already: true), "Canlı önizleme zaten açık.");
  });

  test('rapor ve ayar komutları: Windows tablosundaki her söyleniş telefonda da aynı komuta gider', () {
    const cases = <(String, String)>[
      ("görüntü kalitesini yüksek yap", "set:quality:1"),
      ("kaliteyi yüksek yap", "set:quality:1"),
      ("görüntü kalitesi yüksek olsun", "set:quality:1"),
      ("kaliteyi yükselt", "set:quality:1"),
      ("görüntü kalitesini düşük yap", "set:quality:0"),
      ("kaliteyi düşük yap", "set:quality:0"),
      ("görüntü kalitesi düşük olsun", "set:quality:0"),
      ("kaliteyi düşür", "set:quality:0"),
      ("toplu çekimde konumlandırmayı aç", "set:series_guidance:1"),
      ("konumlandırma desteğini aç", "set:series_guidance:1"),
      ("toplu çekimde konumlandırmayı kapat", "set:series_guidance:0"),
      ("konumlandırma desteğini kapat", "set:series_guidance:0"),
      ("canlı önizlemeyi aç", "set:preview:1"),
      ("önizlemeyi aç", "set:preview:1"),
      ("canlı önizlemeyi kapat", "set:preview:0"),
      ("önizlemeyi kapat", "set:preview:0"),
      ("kadrajı dikey yap", "set:guidance_frame:1"),
      ("kadraj dikey olsun", "set:guidance_frame:1"),
      ("kadrajı dikeye al", "set:guidance_frame:1"),
      ("kadrajı yatay yap", "set:guidance_frame:0"),
      ("kadraj yatay olsun", "set:guidance_frame:0"),
      ("kadrajı yataya al", "set:guidance_frame:0"),
      ("görüntüyü ters çevir", "set:image_orientation:rotate180"),
      ("görüntüyü yüz seksen derece çevir", "set:image_orientation:rotate180"),
      ("görüntü yönünü ters yap", "set:image_orientation:rotate180"),
      ("görüntüyü ters yap", "set:image_orientation:rotate180"),
      ("görüntüyü tersine çevir", "set:image_orientation:rotate180"),
      ("görüntüyü sağa çevir", "set:image_orientation:right90"),
      ("görüntüyü sağa döndür", "set:image_orientation:right90"),
      ("görüntü yönünü sağa çevir", "set:image_orientation:right90"),
      ("görüntü yönünü sağa yap", "set:image_orientation:right90"),
      ("görüntüyü sola çevir", "set:image_orientation:left90"),
      ("görüntüyü sola döndür", "set:image_orientation:left90"),
      ("görüntü yönünü sola çevir", "set:image_orientation:left90"),
      ("görüntü yönünü sola yap", "set:image_orientation:left90"),
      ("görüntüyü normal yap", "set:image_orientation:normal"),
      ("görüntü yönünü normal yap", "set:image_orientation:normal"),
      ("görüntüyü düz yap", "set:image_orientation:normal"),
      ("görüntüyü düzelt", "set:image_orientation:normal"),
      ("iyileştirmeyi güçlü yap", "set:enhancement:2"),
      ("iyileştirme güçlü olsun", "set:enhancement:2"),
      ("güçlü iyileştirme", "set:enhancement:2"),
      ("iyileştirmeyi hafif yap", "set:enhancement:1"),
      ("iyileştirme hafif olsun", "set:enhancement:1"),
      ("iyileştirmeyi aç", "set:enhancement:1"),
      ("hafif iyileştirme", "set:enhancement:1"),
      ("iyileştirmeyi kapat", "set:enhancement:0"),
      ("iyileştirme kapalı olsun", "set:enhancement:0"),
      ("iyileştirme olmasın", "set:enhancement:0"),
      ("videoyu gönder", "set:video:1"),
      ("videoyu da gönder", "set:video:1"),
      ("video gönderilsin", "set:video:1"),
      ("videoyu aç", "set:video:1"),
      ("video açık olsun", "set:video:1"),
      ("videoyu kullan", "set:video:1"),
      ("videoyu gönderme", "set:video:0"),
      ("videoyu kapat", "set:video:0"),
      ("video gönderilmesin", "set:video:0"),
      ("video kapalı olsun", "set:video:0"),
      ("videoyu kullanma", "set:video:0"),
      ("sesi yüzde yüz yap", "volume:100"),
      ("ses seviyesini yüzde yüz yap", "volume:100"),
      ("ses yüzde yüz olsun", "volume:100"),
      ("sesi sonuna kadar aç", "volume:100"),
      ("sesi tamamen aç", "volume:100"),
      ("sesi yüzde doksan yap", "volume:90"),
      ("ses seviyesini yüzde doksan yap", "volume:90"),
      ("ses yüzde doksan olsun", "volume:90"),
      ("sesi yüzde seksen yap", "volume:80"),
      ("ses seviyesini yüzde seksen yap", "volume:80"),
      ("ses yüzde seksen olsun", "volume:80"),
      ("sesi yüzde yetmiş yap", "volume:70"),
      ("ses seviyesini yüzde yetmiş yap", "volume:70"),
      ("ses yüzde yetmiş olsun", "volume:70"),
      ("sesi yüzde altmış yap", "volume:60"),
      ("ses seviyesini yüzde altmış yap", "volume:60"),
      ("ses yüzde altmış olsun", "volume:60"),
      ("sesi yüzde elli yap", "volume:50"),
      ("ses seviyesini yüzde elli yap", "volume:50"),
      ("ses yüzde elli olsun", "volume:50"),
      ("sesi yüzde kırk yap", "volume:40"),
      ("ses seviyesini yüzde kırk yap", "volume:40"),
      ("ses yüzde kırk olsun", "volume:40"),
      ("sesi yüzde otuz yap", "volume:30"),
      ("ses seviyesini yüzde otuz yap", "volume:30"),
      ("ses yüzde otuz olsun", "volume:30"),
      ("sesi yüzde yirmi yap", "volume:20"),
      ("ses seviyesini yüzde yirmi yap", "volume:20"),
      ("ses yüzde yirmi olsun", "volume:20"),
      ("sesi yüzde on yap", "volume:10"),
      ("ses seviyesini yüzde on yap", "volume:10"),
      ("ses yüzde on olsun", "volume:10"),
      ("sesi aç", "volume:up"),
      ("sesi artır", "volume:up"),
      ("sesi yükselt", "volume:up"),
      ("sesi kıs", "volume:down"),
      ("sesi azalt", "volume:down"),
      ("sesi düşür", "volume:down"),
      ("internet raporu", "report:internet"),
      ("internet durumu", "report:internet"),
      ("internet var mı", "report:internet"),
      ("bağlantı durumu", "report:internet"),
      ("bağlantı raporu", "report:internet"),
      ("mikrofon durumu", "report:microphone"),
      ("mikrofon raporu", "report:microphone"),
      ("mikrofon çalışıyor mu", "report:microphone"),
      ("beni duyuyor musun", "report:microphone"),
      ("kulaklık durumu", "report:headphones"),
      ("kulaklık raporu", "report:headphones"),
      ("kulaklık bağlı mı", "report:headphones"),
      ("kamera durumu", "report:camera"),
      ("kamera raporu", "report:camera"),
      ("kamera ayarları", "report:camera"),
      ("kamera pili", "report:camera_battery"),
      ("kamera şarjı", "report:camera_battery"),
      ("kameranın pili", "report:camera_battery"),
      ("kameranın şarjı", "report:camera_battery"),
      ("şarj durumu", "report:battery"),
      ("şarj raporu", "report:battery"),
      ("şarj kaç", "report:battery"),
      ("pil durumu", "report:battery"),
      ("pil raporu", "report:battery"),
      ("pil kaç", "report:battery"),
      ("ısı durumu", "report:thermal"),
      ("ısı raporu", "report:thermal"),
      ("sıcaklık durumu", "report:thermal"),
      ("ısındı mı", "report:thermal"),
      ("ram durumu", "report:memory"),
      ("ram raporu", "report:memory"),
      ("bellek durumu", "report:memory"),
      ("bellek raporu", "report:memory"),
      ("hafıza durumu", "report:memory"),
      ("depolama durumu", "report:memory"),
      ("genel rapor", "report:general"),
      ("sistem raporu", "report:general"),
      ("rapor ver", "report:general"),
      ("tüm raporlar", "report:general"),
      ("tüm raporları söyle", "report:general"),
      ("ses seviyesi kaç", "report:sound"),
      ("ses seviyesi", "report:sound"),
      ("ses durumu", "report:sound"),
      ("ses raporu", "report:sound"),
      ("video süresini on beş saniye yap", "set:video_seconds:15"),
      ("video süresi on beş saniye olsun", "set:video_seconds:15"),
      ("çekim süresini on beş saniye yap", "set:video_seconds:15"),
      ("video süresini on dört saniye yap", "set:video_seconds:14"),
      ("video süresi on dört saniye olsun", "set:video_seconds:14"),
      ("çekim süresini on dört saniye yap", "set:video_seconds:14"),
      ("video süresini on üç saniye yap", "set:video_seconds:13"),
      ("video süresi on üç saniye olsun", "set:video_seconds:13"),
      ("çekim süresini on üç saniye yap", "set:video_seconds:13"),
      ("video süresini on iki saniye yap", "set:video_seconds:12"),
      ("video süresi on iki saniye olsun", "set:video_seconds:12"),
      ("çekim süresini on iki saniye yap", "set:video_seconds:12"),
      ("video süresini on bir saniye yap", "set:video_seconds:11"),
      ("video süresi on bir saniye olsun", "set:video_seconds:11"),
      ("çekim süresini on bir saniye yap", "set:video_seconds:11"),
      ("video süresini on saniye yap", "set:video_seconds:10"),
      ("video süresi on saniye olsun", "set:video_seconds:10"),
      ("çekim süresini on saniye yap", "set:video_seconds:10"),
      ("video süresini dokuz saniye yap", "set:video_seconds:9"),
      ("video süresi dokuz saniye olsun", "set:video_seconds:9"),
      ("çekim süresini dokuz saniye yap", "set:video_seconds:9"),
      ("video süresini sekiz saniye yap", "set:video_seconds:8"),
      ("video süresi sekiz saniye olsun", "set:video_seconds:8"),
      ("çekim süresini sekiz saniye yap", "set:video_seconds:8"),
      ("video süresini yedi saniye yap", "set:video_seconds:7"),
      ("video süresi yedi saniye olsun", "set:video_seconds:7"),
      ("çekim süresini yedi saniye yap", "set:video_seconds:7"),
      ("video süresini altı saniye yap", "set:video_seconds:6"),
      ("video süresi altı saniye olsun", "set:video_seconds:6"),
      ("çekim süresini altı saniye yap", "set:video_seconds:6"),
      ("video süresini beş saniye yap", "set:video_seconds:5"),
      ("video süresi beş saniye olsun", "set:video_seconds:5"),
      ("çekim süresini beş saniye yap", "set:video_seconds:5"),
      ("video süresini dört saniye yap", "set:video_seconds:4"),
      ("video süresi dört saniye olsun", "set:video_seconds:4"),
      ("çekim süresini dört saniye yap", "set:video_seconds:4"),
      ("video süresini üç saniye yap", "set:video_seconds:3"),
      ("video süresi üç saniye olsun", "set:video_seconds:3"),
      ("çekim süresini üç saniye yap", "set:video_seconds:3"),
      ("deneme çekimi", "trial"),
      ("deneme çekimi yap", "trial"),
      ("deneme çekimini başlat", "trial"),
      ("deneme çekimi başlat", "trial"),
      ("deneme çekelim", "trial"),
      ("kamera bağlantısını onar", "shortcut:wifi"),
      ("kamera bağlantısını düzelt", "shortcut:wifi"),
      ("kamerayı yeniden bağla", "shortcut:wifi"),
      ("hücresel veriyi aç", "shortcut:cellular"),
      ("interneti onar", "shortcut:cellular"),
      ("interneti düzelt", "shortcut:cellular"),
      ("bluetooth'u yenile", "shortcut:bluetooth"),
      ("bluetoothu yenile", "shortcut:bluetooth"),
      ("bluetooth'u düzelt", "shortcut:bluetooth"),
      ("bağlantıları sıfırla", "shortcut:reset"),
      ("sistemi sıfırla", "shortcut:reset"),
      ("kulaklığı düzelt", "shortcut:output"),
      ("sesi kulaklığa al", "shortcut:output"),
    ];
    for (final (phrase, name) in cases) {
      expect(examNamedCommand(phrase), name, reason: phrase);
      expect(examCommandOf(phrase), ExamCommand.named, reason: phrase);
    }
    for (final phrase in const ["durum", "durum nedir", "taramayı başlat", "tekrar oku", "durdur", "son cevabı tekrarla", "ne duydun", "yardım", "soru oku", "testi bitir"]) {
      expect(examNamedCommand(phrase), isNull, reason: phrase);
      expect(examCommandOf(phrase), isNot(ExamCommand.named), reason: phrase);
      expect(examCommandOf(phrase), isNotNull, reason: phrase);
    }
    for (final phrase in const ["aşağıdakilerden hangisi belleğin görevidir", "ısı nedir", "sesi duyan canlılar hangileridir sorusunun cevabı için kaynak aranır"]) {
      expect(examCommandOf(phrase), isNull, reason: phrase);
    }
    expect(examNamedCommand('Şarj durumu.'), 'report:battery');
    expect(examNamedCommand('lütfen sesi biraz kıs'), isNull, reason: 'söyleniş sözcük sözcük geçmeli');
    expect(examNamedCommand('lütfen sesi kıs'), 'volume:down');
  });

  test('cihaz durumu çözümü: pil, ısı ve ses çıkışları', () {
    expect(batteryOf(const {}), isNull);
    expect(batteryOf(const {'battery': 77, 'charging': true, 'lowPower': false}),
        (percent: 77, charging: true, lowPower: false, hasBattery: true));
    expect(batteryOf(const {'battery': -1, 'charging': false, 'lowPower': true})!.percent, isNull);
    expect(thermalOf(const {'thermal': 2}), 2);
    expect(thermalOf(const {'thermal': -1}), isNull);
    expect(thermalOf(const {}), isNull);
    final (none, noNames) = outputsOf(const {});
    expect(none, isNull);
    expect(noNames, isEmpty);
    final (buds, budNames) = outputsOf(const {
      'outputs': [
        {'name': 'Telefon hoparlörü', 'type': 'speaker'},
        {'name': 'Galaxy Buds', 'type': 'bluetooth'},
      ],
    });
    expect(buds, isTrue);
    expect(budNames, ['Galaxy Buds']);
    final (speaker, speakerNames) = outputsOf(const {
      'outputs': [
        {'name': 'Telefon hoparlörü', 'type': 'speaker'},
      ],
    });
    expect(speaker, isFalse);
    expect(speakerNames, ['Telefon hoparlörü']);
    final (empty, emptyNames) = outputsOf(const {'outputs': <Object>[]});
    expect(empty, isNull);
    expect(emptyNames, isEmpty);
    expect(enginesFor('gemini'), [('Gemini', 'generativelanguage.googleapis.com')]);
    expect(enginesFor('multi').map((e) => e.$1), ['Gemini', 'Claude', 'ChatGPT']);
    expect(enginesFor('modal'), isEmpty);
    expect(cameraSourceName(CameraKind.lookcam), 'Wi-Fi kamera');
    expect(cameraSourceName(CameraKind.dahili), 'telefon kamerası');
  });

  test('konuşma sesi: 16 bit ses yüzdeye göre kısılır', () {
    final pcm = Uint8List.fromList([0x10, 0x27, 0xf0, 0xd8]); // 10000, -10000
    expect(scalePcm16(pcm, 100), pcm);
    expect(scalePcm16(pcm, 50), [0x88, 0x13, 0x78, 0xec]); // 5000, -5000
    expect(scalePcm16(Uint8List(0), 50), isEmpty);
  });

  testWidgets('raporlar, ses seviyesi ve sesle kamera ayarı akışta söylenir', (tester) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const ['egitim/system', 'com.llfbandit.record/messages']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async => null);
    }
    SharedPreferences.setMockInitialValues({'cloudEnabled': false});
    final s = (await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('ea_rapor_test');
      return AppServices.createAt(dir.path, libraryRoot: '${dir.path}/kutuphaneler');
    }))!;
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_rapor'));
    final flow = ExamFlow(s, root: () async => dir);
    final said = <String>[];
    flow.onSay = said.add;
    final system = _System();
    flow.system = system;
    Future<void> run(Future<bool> Function() command) async => expect(await tester.runAsync(command), isTrue);

    await run(() => flow.report('internet'));
    expect(said.last, 'İnternet var. Gemini sunucusuna ulaşılıyor.');
    system.net = (true, false, const []);
    await run(() => flow.report('internet'));
    expect(said.last, 'Ağa bağlısınız ama internete ulaşılamıyor.');
    await run(() => flow.report('battery'));
    expect(said.last, 'Telefonun şarjı yüzde 64.');
    await run(() => flow.report('thermal'));
    expect(said.last, 'Telefonun ısısı normal.');
    await run(() => flow.report('memory'));
    expect(said.last, 'Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 50 gigabayt.');
    await run(() => flow.report('microphone'));
    expect(said.last, 'Mikrofon bağlı: USB Mikrofon. Sizi duyuyorum.');
    await run(() => flow.report('headphones'));
    expect(said.last, 'Kulaklık bağlı: Bluetooth Kulaklık.');
    await run(() => flow.report('sound'));
    expect(said.last, 'Ses seviyesi yüzde 100. Ses kulaklığa gidiyor.');
    await run(() => flow.report('camera'));
    expect(said.last, startsWith('Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi yüksek.'));
    expect(said.last, contains('Canlı önizleme açık.'));
    await run(() => flow.report('general'));
    expect(said.last, startsWith('Genel rapor. Ağa bağlısınız ama internete ulaşılamıyor. Kulaklık bağlı: Bluetooth Kulaklık. Mikrofon bağlı'));
    expect(said.last, contains('Telefonun şarjı yüzde 64.'));
    expect(said.last, endsWith('Boş depolama 50 gigabayt.'));
    expect(await tester.runAsync(() => flow.report('hava')), isFalse);
    expect(flow.phase, ExamPhase.idle);

    // Bilgi okunamazsa söylenir
    flow.system = _Broken();
    await run(() => flow.report('battery'));
    expect(said.last, 'Telefonun şarj durumu okunamıyor.');
    flow.system = null;
    await run(() => flow.report('memory'));
    expect(said.last, 'Bellek bilgisi okunamadı.');
    await run(() => flow.report('internet'));
    expect(said.last, 'İnternet yok. Telefon hiçbir ağa bağlı değil.');
    flow.system = system;

    // Ses seviyesi
    await run(() => flow.named('volume:up'));
    expect(said.last, sayVolumeAlreadyMax);
    await run(() => flow.named('volume:down'));
    expect(said.last, 'Ses kısıldı. Ses seviyesi yüzde 90.');
    expect(s.settings.speechVolume, 90);
    await run(() => flow.named('volume:50'));
    expect(said.last, 'Ses seviyesi yüzde 50 yapıldı.');
    expect(s.settings.speechVolume, 50);
    await run(() => flow.changeVolume(5));
    expect(said.last, 'Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı.');
    await run(() => flow.named('volume:down'));
    expect(said.last, 'Ses zaten en düşük sınırda, yüzde 20. Daha fazla kısılmaz.');
    await run(() => flow.named('volume:up'));
    expect(s.settings.speechVolume, 30);

    // Sesle kamera ayarı
    await run(() => flow.named('set:quality:0'));
    expect(said.last, 'Görüntü kalitesi düşük yapıldı.');
    expect(s.settings.camera.highQuality, isFalse);
    await run(() => flow.named('set:quality:0'));
    expect(said.last, 'Görüntü kalitesi zaten düşük.');
    await run(() => flow.named('set:quality:1'));
    expect(s.settings.camera.highQuality, isTrue);
    await run(() => flow.named('set:preview:0'));
    expect(said.last, startsWith('Canlı önizleme kapatıldı.'));
    expect(s.settings.examPreviewOff, isTrue);
    await run(() => flow.named('set:preview:1'));
    expect(said.last, 'Canlı önizleme açıldı.');
    expect(s.settings.examPreviewOff, isFalse);
    await run(() => flow.named('set:series_guidance:1'));
    expect(said.last, startsWith('Toplu çekimde sesli konumlandırma açıldı.'));
    expect(s.settings.examSeriesGuidance, isTrue);
    await run(() => flow.named('set:series_guidance:1'));
    expect(said.last, 'Toplu çekimde sesli konumlandırma zaten açık.');
    expect(await tester.runAsync(() => flow.named('set:renk:1')), isFalse);
    expect(await tester.runAsync(() => flow.named('bilinmeyen')), isFalse);
    flow.dispose();
  });
}
