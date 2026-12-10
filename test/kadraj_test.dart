// ÜRETİLMİŞ DOSYA: tools/kadraj_sinama_uret.py <Windows klasörü> > test/kadraj_test.dart
// Beklenen değerleri Windows programı (sk/say.py, sk/spotter.py, sk/cambattery.py, sk/app.py) üretir; elle değiştirmeyin.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/camera/lookcam_battery.dart';
import 'package:egitim_asistani/rag/cloud_engines.dart';
import 'package:egitim_asistani/sinav/exam_commands.dart';
import 'package:egitim_asistani/sinav/exam_flow.dart';
import 'package:egitim_asistani/sinav/exam_frames.dart';
import 'package:egitim_asistani/sinav/exam_prompts.dart';
import 'package:egitim_asistani/sinav/exam_say.dart';
import 'package:egitim_asistani/sinav/exam_session.dart';
import 'package:egitim_asistani/sinav/guidance.dart' as gd;
import 'package:egitim_asistani/sinav/question_spotter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sabitler ve komut tabloları Windows programıyla aynı', () {
    expect(pendingSendAttempts, 3);
    expect(sayCameraPendingSending, "İnternet bağlantısı tekrar kuruldu, dosya gönderimi yapılıyor, lütfen biraz bekleyiniz.");
    expect(sayCameraPendingDone, "Bekleyen tüm dosyalar yapay zekaya gönderildi ve cevapları alındı. Canlı sorulara devam edebilirsiniz.");
    expect(sayCameraPendingParked, "Önceki tarama birkaç kez gönderilemedi. Klasörde duruyor; bu testte kendiliğinden denenmeyecek. Göndermek için bekleyenleri gönder deyin.");
    expect(sayNothingPending, "Gönderilmeyi bekleyen tarama yok.");
    expect(sayAutoResending, "Evrak gösterilmedi. Önceki tarama yapay zekaya yeniden gönderiliyor.");
    expect(resendCommands, {"resend": "bekleyenleri gönder, bekleyen taramaları gönder, taramayı yeniden gönder, yeniden gönder"});
    expect(cutText, {"options_below": "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın.", "head_above": "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın.", "between": "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."});
    expect(troubleLooks, 3);
    expect(troubleLimit, 3);
    expect(FramingTiming.troubleEvery, 20.0);
    expect(FramingTiming.positionSeconds, 30.0);
    expect(sayViewGood, "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(sayViewTextOnly, "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(sayViewNoText, "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(sayViewNoOcr, "Yazı tanıma çalışmadı, kadraj değerlendirilemedi.");
    expect(sayViewNoFrames, "Kameradan görüntü gelmiyor.");
    expect(sayViewBlurry, "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewMinChars, 25);
    expect(viewBlurrySharpness, 60.0);
    expect(sayCameraReady, "Kamera hazır. Soruyu kadraja alın.");
    expect(sayCameraReadyPassage, "Kamera hazır. Ortak paragrafı kadraja alın.");
    expect(sayFramingStatus, "Soruyu kadraja alın");
    expect(sayFramingStatusPassage, "Paragrafı kadraja alın");
    expect(sayShooting, "Çekiyorum, kamerayı sabit tutun.");
    expect(sayShootingForced, "Yine de çekiyorum, kamerayı sabit tutun.");
    expect(sayCameraLost, "Kamera görüntüsü kesildi.");
    expect(framingCommands, {"view_check": "kadraj kontrolü, kadrajı kontrol et, kadraj nasıl, kadraj iyi mi", "set:guidance:1": "sesle konumlandırmayı aç, konumlandırmayı aç, yönlendirmeyi aç", "set:guidance:0": "sesle konumlandırmayı kapat, konumlandırmayı kapat, yönlendirmeyi kapat"});
    expect(passagePages, 3);
    expect(sayPassageTakenCamera, "Paragrafın fotoğrafı alındı. Bu paragraf hangi sorular için? Soru numaralarını söyleyip Tamam deyin.");
    expect(passageCaptureCommands, {"capture_passage": "ortak paragrafı çek, paragrafı çek, paragraf çek"});
    expect(sayCameraBatteryUnknown, "Kameranın şarjı okunamıyor. Bu bilgiyi yalnız Wi-Fi kamera, görüntü verirken gönderir.");
    expect(frameEdge, 0.02);
    expect(frameEdgeShare, 0.5);
    expect(frameMinEdgeLines, 3);
    expect(frameEdgeLineLetters, 4);
    expect(frameSmallSpan, 0.35);
    expect(frameSmallLines, 4);
    expect(frameMinText, 8);
    expect(batteryHeaderOffset, 25);
    expect(batteryChargingCode, 99);
    expect(batteryStableFrames, 8);
    expect(batteryMaxAge, 60.0);
  });

  test('cümleler aynı', () {
    expect(scanSaved(1), "Tarama saklandı. Şu an 1 bekleyen tarama var; internet gelince eskiden yeniye sırayla gönderilecek. Sıradaki soruya geçebilirsiniz.");
    expect(pendingSending(1), "Bekleyen 1 tarama gönderiliyor, lütfen biraz bekleyiniz.");
    expect(pendingLeft(1), "1 tarama yine gönderilemedi; klasörde bekliyor.");
    expect(autoGapResend(5), "Önceki tarama cevapsız kaldı. Yeni tarama için 5 saniye içinde evrakı kameraya gösterin; göstermezseniz önceki tarama yapay zekaya yeniden gönderilecek.");
    expect(passageCaptureStarted(3), "Ortak paragraf çekiliyor. Paragrafı 3 saniye görüntünün ortasında tutun.");
    expect(scanSaved(2), "Tarama saklandı. Şu an 2 bekleyen tarama var; internet gelince eskiden yeniye sırayla gönderilecek. Sıradaki soruya geçebilirsiniz.");
    expect(pendingSending(2), "Bekleyen 2 tarama gönderiliyor, lütfen biraz bekleyiniz.");
    expect(pendingLeft(2), "2 tarama yine gönderilemedi; klasörde bekliyor.");
    expect(autoGapResend(10), "Önceki tarama cevapsız kaldı. Yeni tarama için 10 saniye içinde evrakı kameraya gösterin; göstermezseniz önceki tarama yapay zekaya yeniden gönderilecek.");
    expect(passageCaptureStarted(6), "Ortak paragraf çekiliyor. Paragrafı 6 saniye görüntünün ortasında tutun.");
    expect(scanSaved(7), "Tarama saklandı. Şu an 7 bekleyen tarama var; internet gelince eskiden yeniye sırayla gönderilecek. Sıradaki soruya geçebilirsiniz.");
    expect(pendingSending(7), "Bekleyen 7 tarama gönderiliyor, lütfen biraz bekleyiniz.");
    expect(pendingLeft(7), "7 tarama yine gönderilemedi; klasörde bekliyor.");
    expect(autoGapResend(35), "Önceki tarama cevapsız kaldı. Yeni tarama için 35 saniye içinde evrakı kameraya gösterin; göstermezseniz önceki tarama yapay zekaya yeniden gönderilecek.");
    expect(passageCaptureStarted(21), "Ortak paragraf çekiliyor. Paragrafı 21 saniye görüntünün ortasında tutun.");
    expect(passagePagesForCapture(3, [4]), "PDF'in ilk 3 sayfası kamerayla çekilen ortak paragraftır; 4 numaralı sorular için ortaktır. Çekilen soru bu numaralardan biriyse paragrafa göre çöz, değilse paragrafı yok say. Çekilen soru sonraki sayfalardadır.");
    expect(withPassagePages('Soru metni', [4]), "Ekteki görüntüler kamerayla çekilen ortak paragraftır (4 numaralı sorular için ortaktır; soruyu bu paragrafa göre çöz).\n\nŞimdi sorulan soru:\nSoru metni");
    expect(passagePagesForCapture(3, [4, 5]), "PDF'in ilk 3 sayfası kamerayla çekilen ortak paragraftır; 4 ve 5 numaralı sorular için ortaktır. Çekilen soru bu numaralardan biriyse paragrafa göre çöz, değilse paragrafı yok say. Çekilen soru sonraki sayfalardadır.");
    expect(withPassagePages('Soru metni', [4, 5]), "Ekteki görüntüler kamerayla çekilen ortak paragraftır (4 ve 5 numaralı sorular için ortaktır; soruyu bu paragrafa göre çöz).\n\nŞimdi sorulan soru:\nSoru metni");
    expect(passagePagesForCapture(3, [1, 2, 3, 9]), "PDF'in ilk 3 sayfası kamerayla çekilen ortak paragraftır; 1, 2, 3 ve 9 numaralı sorular için ortaktır. Çekilen soru bu numaralardan biriyse paragrafa göre çöz, değilse paragrafı yok say. Çekilen soru sonraki sayfalardadır.");
    expect(withPassagePages('Soru metni', [1, 2, 3, 9]), "Ekteki görüntüler kamerayla çekilen ortak paragraftır (1, 2, 3 ve 9 numaralı sorular için ortaktır; soruyu bu paragrafa göre çöz).\n\nŞimdi sorulan soru:\nSoru metni");
    expect(cameraGuidance(false, already: false), "Sesle konumlandırma kapatıldı. Kamera sizi yönlendirmeyecek.");
    expect(cameraGuidance(false, already: true), "Sesle konumlandırma zaten kapalı.");
    expect(cameraGuidance(true, already: false), "Sesle konumlandırma açıldı. Toplu çekimde de kamera sizi sesle yönlendirecek.");
    expect(cameraGuidance(true, already: true), "Sesle konumlandırma zaten açık.");
    expect(cameraBatteryShort("charging"), "Kamera şarjda");
    expect(cameraBatteryPhrase("charging"), "kamera şarjda");
    expect(reportCameraBattery("charging"), "Kamera şarjda.");
    expect(cameraBatteryShort(0), "Kamera pili ≈ %0–20");
    expect(cameraBatteryPhrase(0), "kamera şarjı tahminen yüzde 20'nin altında, kapanabilir");
    expect(reportCameraBattery(0), "Kamera şarjı tahminen yüzde 20'nin altında, kapanabilir.");
    expect(cameraBatteryShort(1), "Kamera pili ≈ %20–40");
    expect(cameraBatteryPhrase(1), "kamera şarjı tahminen yüzde 20 ile 40 arasında");
    expect(reportCameraBattery(1), "Kamera şarjı tahminen yüzde 20 ile 40 arasında.");
    expect(cameraBatteryShort(2), "Kamera pili ≈ %40–60");
    expect(cameraBatteryPhrase(2), "kamera şarjı tahminen yüzde 40 ile 60 arasında");
    expect(reportCameraBattery(2), "Kamera şarjı tahminen yüzde 40 ile 60 arasında.");
    expect(cameraBatteryShort(3), "Kamera pili ≈ %60–80");
    expect(cameraBatteryPhrase(3), "kamera şarjı tahminen yüzde 60 ile 80 arasında");
    expect(reportCameraBattery(3), "Kamera şarjı tahminen yüzde 60 ile 80 arasında.");
    expect(cameraBatteryShort(4), "Kamera pili ≈ %80–100");
    expect(cameraBatteryPhrase(4), "kamera şarjı tahminen yüzde 80'in üzerinde");
    expect(reportCameraBattery(4), "Kamera şarjı tahminen yüzde 80'in üzerinde.");
    expect(reportCameraBattery(null), "Kameranın şarjı okunamıyor. Bu bilgiyi yalnız Wi-Fi kamera, görüntü verirken gönderir.");
    expect(cameraBatteryLow(-1), "Kamera şarjı tahminen yüzde 20'nin altında, kapanabilir. Kamerayı şarja takın.");
    expect(cameraBatteryLow(0), "Kamera şarjı tahminen yüzde 20'nin altında, kapanabilir. Kamerayı şarja takın.");
    expect(cameraBatteryLow(1), "Kamera şarjı tahminen yüzde 20 ile 40 arasında, düşük. Kamerayı şarja takın.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 0, guidance: false, battery: null), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 0, guidance: false, battery: "charging"), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. Son çekimde kamera şarjda görüldü.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 0, guidance: false, battery: 1), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. Son çekimde kamera şarjı tahminen yüzde 20 ile 40 arasında görüldü.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 0, guidance: true, battery: null), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma açık. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 0, guidance: true, battery: "charging"), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma açık. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. Son çekimde kamera şarjda görüldü.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 0, guidance: true, battery: 1), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma açık. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. Son çekimde kamera şarjı tahminen yüzde 20 ile 40 arasında görüldü.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 2, guidance: false, battery: null), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. 2 çekim gönderilmeyi bekliyor.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 2, guidance: false, battery: "charging"), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. 2 çekim gönderilmeyi bekliyor. Son çekimde kamera şarjda görüldü.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 2, guidance: false, battery: 1), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma kapalı. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. 2 çekim gönderilmeyi bekliyor. Son çekimde kamera şarjı tahminen yüzde 20 ile 40 arasında görüldü.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 2, guidance: true, battery: null), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma açık. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. 2 çekim gönderilmeyi bekliyor.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 2, guidance: true, battery: "charging"), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma açık. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. 2 çekim gönderilmeyi bekliyor. Son çekimde kamera şarjda görüldü.");
    expect(reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, pending: 2, guidance: true, battery: 1), "Kaynak: Wi-Fi kamera. Kamera bağlı. Görüntü kalitesi yüksek. Sesle konumlandırma açık. Toplu çekimde sesli konumlandırma desteği kapalı. Tarama süresi 60 saniye, tek soru çekimi 10 saniye. Canlı önizleme açık. 2 çekim gönderilmeyi bekliyor. Son çekimde kamera şarjı tahminen yüzde 20 ile 40 arasında görüldü.");
  });

  test('neden ve kadraj kontrolü kuralları aynı', () {
    expect(sightTrouble(null, null, quietNoText: true), isNull);
    expect(sightTrouble(null, null, quietNoText: false), isNull);
    expect(sightTrouble(null, "options_below", quietNoText: true), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble(null, "options_below", quietNoText: false), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble(null, "head_above", quietNoText: true), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble(null, "head_above", quietNoText: false), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble(null, "between", quietNoText: true), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble(null, "between", quietNoText: false), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("damaged", null, quietNoText: true), ("damaged", "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun."));
    expect(sightTrouble("damaged", null, quietNoText: false), ("damaged", "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun."));
    expect(sightTrouble("damaged", "options_below", quietNoText: true), ("damaged", "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun."));
    expect(sightTrouble("damaged", "options_below", quietNoText: false), ("damaged", "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun."));
    expect(sightTrouble("damaged", "head_above", quietNoText: true), ("damaged", "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun."));
    expect(sightTrouble("damaged", "head_above", quietNoText: false), ("damaged", "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun."));
    expect(sightTrouble("damaged", "between", quietNoText: true), ("damaged", "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun."));
    expect(sightTrouble("damaged", "between", quietNoText: false), ("damaged", "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun."));
    expect(sightTrouble("motion", null, quietNoText: true), isNull);
    expect(sightTrouble("motion", null, quietNoText: false), isNull);
    expect(sightTrouble("motion", "options_below", quietNoText: true), isNull);
    expect(sightTrouble("motion", "options_below", quietNoText: false), isNull);
    expect(sightTrouble("motion", "head_above", quietNoText: true), isNull);
    expect(sightTrouble("motion", "head_above", quietNoText: false), isNull);
    expect(sightTrouble("motion", "between", quietNoText: true), isNull);
    expect(sightTrouble("motion", "between", quietNoText: false), isNull);
    expect(sightTrouble("focus", null, quietNoText: true), ("focus", "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun."));
    expect(sightTrouble("focus", null, quietNoText: false), ("focus", "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun."));
    expect(sightTrouble("focus", "options_below", quietNoText: true), ("focus", "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun."));
    expect(sightTrouble("focus", "options_below", quietNoText: false), ("focus", "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun."));
    expect(sightTrouble("focus", "head_above", quietNoText: true), ("focus", "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun."));
    expect(sightTrouble("focus", "head_above", quietNoText: false), ("focus", "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun."));
    expect(sightTrouble("focus", "between", quietNoText: true), ("focus", "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun."));
    expect(sightTrouble("focus", "between", quietNoText: false), ("focus", "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun."));
    expect(sightTrouble("too_close", null, quietNoText: true), ("too_close", "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("too_close", null, quietNoText: false), ("too_close", "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("too_close", "options_below", quietNoText: true), ("too_close", "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("too_close", "options_below", quietNoText: false), ("too_close", "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("too_close", "head_above", quietNoText: true), ("too_close", "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("too_close", "head_above", quietNoText: false), ("too_close", "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("too_close", "between", quietNoText: true), ("too_close", "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("too_close", "between", quietNoText: false), ("too_close", "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("glare", null, quietNoText: true), ("glare", "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin."));
    expect(sightTrouble("glare", null, quietNoText: false), ("glare", "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin."));
    expect(sightTrouble("glare", "options_below", quietNoText: true), ("glare", "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin."));
    expect(sightTrouble("glare", "options_below", quietNoText: false), ("glare", "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin."));
    expect(sightTrouble("glare", "head_above", quietNoText: true), ("glare", "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin."));
    expect(sightTrouble("glare", "head_above", quietNoText: false), ("glare", "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin."));
    expect(sightTrouble("glare", "between", quietNoText: true), ("glare", "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin."));
    expect(sightTrouble("glare", "between", quietNoText: false), ("glare", "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin."));
    expect(sightTrouble("no_text", null, quietNoText: true), isNull);
    expect(sightTrouble("no_text", null, quietNoText: false), ("no_text", "Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun."));
    expect(sightTrouble("no_text", "options_below", quietNoText: true), isNull);
    expect(sightTrouble("no_text", "options_below", quietNoText: false), ("no_text", "Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun."));
    expect(sightTrouble("no_text", "head_above", quietNoText: true), isNull);
    expect(sightTrouble("no_text", "head_above", quietNoText: false), ("no_text", "Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun."));
    expect(sightTrouble("no_text", "between", quietNoText: true), isNull);
    expect(sightTrouble("no_text", "between", quietNoText: false), ("no_text", "Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun."));
    expect(sightTrouble("small", null, quietNoText: true), ("small", "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın."));
    expect(sightTrouble("small", null, quietNoText: false), ("small", "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın."));
    expect(sightTrouble("small", "options_below", quietNoText: true), ("small", "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın."));
    expect(sightTrouble("small", "options_below", quietNoText: false), ("small", "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın."));
    expect(sightTrouble("small", "head_above", quietNoText: true), ("small", "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın."));
    expect(sightTrouble("small", "head_above", quietNoText: false), ("small", "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın."));
    expect(sightTrouble("small", "between", quietNoText: true), ("small", "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın."));
    expect(sightTrouble("small", "between", quietNoText: false), ("small", "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın."));
    expect(sightTrouble("cut_left", null, quietNoText: true), ("cut_left", "Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın."));
    expect(sightTrouble("cut_left", null, quietNoText: false), ("cut_left", "Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın."));
    expect(sightTrouble("cut_left", "options_below", quietNoText: true), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("cut_left", "options_below", quietNoText: false), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("cut_left", "head_above", quietNoText: true), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("cut_left", "head_above", quietNoText: false), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("cut_left", "between", quietNoText: true), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("cut_left", "between", quietNoText: false), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("cut_right", null, quietNoText: true), ("cut_right", "Yazı sağ kenarda kesiliyor. Kamerayı biraz sağa kaydırın."));
    expect(sightTrouble("cut_right", null, quietNoText: false), ("cut_right", "Yazı sağ kenarda kesiliyor. Kamerayı biraz sağa kaydırın."));
    expect(sightTrouble("cut_right", "options_below", quietNoText: true), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("cut_right", "options_below", quietNoText: false), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("cut_right", "head_above", quietNoText: true), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("cut_right", "head_above", quietNoText: false), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("cut_right", "between", quietNoText: true), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("cut_right", "between", quietNoText: false), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("overflow", null, quietNoText: true), ("overflow", "Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("overflow", null, quietNoText: false), ("overflow", "Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın."));
    expect(sightTrouble("overflow", "options_below", quietNoText: true), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("overflow", "options_below", quietNoText: false), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("overflow", "head_above", quietNoText: true), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("overflow", "head_above", quietNoText: false), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("overflow", "between", quietNoText: true), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("overflow", "between", quietNoText: false), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("tilt_rising", null, quietNoText: true), ("tilt_rising", "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin."));
    expect(sightTrouble("tilt_rising", null, quietNoText: false), ("tilt_rising", "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin."));
    expect(sightTrouble("tilt_rising", "options_below", quietNoText: true), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("tilt_rising", "options_below", quietNoText: false), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("tilt_rising", "head_above", quietNoText: true), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("tilt_rising", "head_above", quietNoText: false), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("tilt_rising", "between", quietNoText: true), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("tilt_rising", "between", quietNoText: false), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("tilt_falling", null, quietNoText: true), ("tilt_falling", "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Kamerayı saat yönünde biraz çevirin."));
    expect(sightTrouble("tilt_falling", null, quietNoText: false), ("tilt_falling", "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Kamerayı saat yönünde biraz çevirin."));
    expect(sightTrouble("tilt_falling", "options_below", quietNoText: true), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("tilt_falling", "options_below", quietNoText: false), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("tilt_falling", "head_above", quietNoText: true), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("tilt_falling", "head_above", quietNoText: false), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("tilt_falling", "between", quietNoText: true), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("tilt_falling", "between", quietNoText: false), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("bilinmeyen", null, quietNoText: true), isNull);
    expect(sightTrouble("bilinmeyen", null, quietNoText: false), isNull);
    expect(sightTrouble("bilinmeyen", "options_below", quietNoText: true), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("bilinmeyen", "options_below", quietNoText: false), ("options_below", "Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("bilinmeyen", "head_above", quietNoText: true), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("bilinmeyen", "head_above", quietNoText: false), ("head_above", "Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın."));
    expect(sightTrouble("bilinmeyen", "between", quietNoText: true), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(sightTrouble("bilinmeyen", "between", quietNoText: false), ("between", "Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. Bir soruyu numarasıyla ve şıklarıyla kadraja alın."));
    expect(shouldSayTrouble(0, 0), false);
    expect(shouldSayTrouble(0, 0, 0.0), false);
    expect(shouldSayTrouble(0, 0, 19.9), false);
    expect(shouldSayTrouble(0, 0, 20.0), false);
    expect(shouldSayTrouble(0, 0, 60.0), false);
    expect(shouldSayTrouble(0, 2), false);
    expect(shouldSayTrouble(0, 2, 0.0), false);
    expect(shouldSayTrouble(0, 2, 19.9), false);
    expect(shouldSayTrouble(0, 2, 20.0), false);
    expect(shouldSayTrouble(0, 2, 60.0), false);
    expect(shouldSayTrouble(0, 3), false);
    expect(shouldSayTrouble(0, 3, 0.0), false);
    expect(shouldSayTrouble(0, 3, 19.9), false);
    expect(shouldSayTrouble(0, 3, 20.0), false);
    expect(shouldSayTrouble(0, 3, 60.0), false);
    expect(shouldSayTrouble(2, 0), false);
    expect(shouldSayTrouble(2, 0, 0.0), false);
    expect(shouldSayTrouble(2, 0, 19.9), false);
    expect(shouldSayTrouble(2, 0, 20.0), false);
    expect(shouldSayTrouble(2, 0, 60.0), false);
    expect(shouldSayTrouble(2, 2), false);
    expect(shouldSayTrouble(2, 2, 0.0), false);
    expect(shouldSayTrouble(2, 2, 19.9), false);
    expect(shouldSayTrouble(2, 2, 20.0), false);
    expect(shouldSayTrouble(2, 2, 60.0), false);
    expect(shouldSayTrouble(2, 3), false);
    expect(shouldSayTrouble(2, 3, 0.0), false);
    expect(shouldSayTrouble(2, 3, 19.9), false);
    expect(shouldSayTrouble(2, 3, 20.0), false);
    expect(shouldSayTrouble(2, 3, 60.0), false);
    expect(shouldSayTrouble(3, 0), true);
    expect(shouldSayTrouble(3, 0, 0.0), false);
    expect(shouldSayTrouble(3, 0, 19.9), false);
    expect(shouldSayTrouble(3, 0, 20.0), true);
    expect(shouldSayTrouble(3, 0, 60.0), true);
    expect(shouldSayTrouble(3, 2), true);
    expect(shouldSayTrouble(3, 2, 0.0), false);
    expect(shouldSayTrouble(3, 2, 19.9), false);
    expect(shouldSayTrouble(3, 2, 20.0), true);
    expect(shouldSayTrouble(3, 2, 60.0), true);
    expect(shouldSayTrouble(3, 3), false);
    expect(shouldSayTrouble(3, 3, 0.0), false);
    expect(shouldSayTrouble(3, 3, 19.9), false);
    expect(shouldSayTrouble(3, 3, 20.0), false);
    expect(shouldSayTrouble(3, 3, 60.0), false);
    expect(shouldSayTrouble(9, 0), true);
    expect(shouldSayTrouble(9, 0, 0.0), false);
    expect(shouldSayTrouble(9, 0, 19.9), false);
    expect(shouldSayTrouble(9, 0, 20.0), true);
    expect(shouldSayTrouble(9, 0, 60.0), true);
    expect(shouldSayTrouble(9, 2), true);
    expect(shouldSayTrouble(9, 2, 0.0), false);
    expect(shouldSayTrouble(9, 2, 19.9), false);
    expect(shouldSayTrouble(9, 2, 20.0), true);
    expect(shouldSayTrouble(9, 2, 60.0), true);
    expect(shouldSayTrouble(9, 3), false);
    expect(shouldSayTrouble(9, 3, 0.0), false);
    expect(shouldSayTrouble(9, 3, 19.9), false);
    expect(shouldSayTrouble(9, 3, 20.0), false);
    expect(shouldSayTrouble(9, 3, 60.0), false);
    expect(viewVerdict(false, seen: false), "Kameradan görüntü gelmiyor.");
    expect(viewVerdict(true, seen: false), "Yazı tanıma çalışmadı, kadraj değerlendirilemedi.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: null, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: null, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 30.0, framing: null, correction: false), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 30.0, framing: null, correction: true), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 60.0, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 60.0, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 400.0, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 400.0, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: false, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: null, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: null, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 30.0, framing: null, correction: false), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 30.0, framing: null, correction: true), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 60.0, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 60.0, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 400.0, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 400.0, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 0, question: true, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: null, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: null, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 30.0, framing: null, correction: false), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 30.0, framing: null, correction: true), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 60.0, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 60.0, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 400.0, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 400.0, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: false, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: null, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: null, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 30.0, framing: null, correction: false), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 30.0, framing: null, correction: true), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 60.0, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 60.0, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 400.0, framing: null, correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 400.0, framing: null, correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 24, question: true, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: null, framing: null, correction: false), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: null, framing: null, correction: true), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 30.0, framing: null, correction: false), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 30.0, framing: null, correction: true), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 60.0, framing: null, correction: false), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 60.0, framing: null, correction: true), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 400.0, framing: null, correction: false), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 400.0, framing: null, correction: true), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 25, question: false, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: null, framing: null, correction: false), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: null, framing: null, correction: true), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 30.0, framing: null, correction: false), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 30.0, framing: null, correction: true), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 60.0, framing: null, correction: false), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 60.0, framing: null, correction: true), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 400.0, framing: null, correction: false), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 400.0, framing: null, correction: true), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 25, question: true, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: null, framing: null, correction: false), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: null, framing: null, correction: true), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 30.0, framing: null, correction: false), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 30.0, framing: null, correction: true), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 60.0, framing: null, correction: false), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 60.0, framing: null, correction: true), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 400.0, framing: null, correction: false), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 400.0, framing: null, correction: true), "Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.");
    expect(viewVerdict(true, seen: true, chars: 100, question: false, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: null, framing: null, correction: false), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: null, framing: null, correction: true), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: null, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 30.0, framing: null, correction: false), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 30.0, framing: null, correction: true), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 30.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 60.0, framing: null, correction: false), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 60.0, framing: null, correction: true), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 60.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 400.0, framing: null, correction: false), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 400.0, framing: null, correction: true), "Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: false), "Tek sayfa görünüyor, tam sığıyor. Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.");
    expect(viewVerdict(true, seen: true, chars: 100, question: true, sharpness: 400.0, framing: "Tek sayfa görünüyor, tam sığıyor.", correction: true), "Tek sayfa görünüyor, tam sığıyor.");
  });

  test('kamera pili: kodlar ve başlıktan okuma aynı', () {
    expect(decodeBatteryCode(-1), null);
    expect(decodeBatteryCode(0), null);
    expect(decodeBatteryCode(1), 0);
    expect(decodeBatteryCode(2), 1);
    expect(decodeBatteryCode(3), 2);
    expect(decodeBatteryCode(4), 3);
    expect(decodeBatteryCode(5), 4);
    expect(decodeBatteryCode(6), null);
    expect(decodeBatteryCode(98), null);
    expect(decodeBatteryCode(99), "charging");
    expect(decodeBatteryCode(100), null);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), null);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), 0);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 32, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), 1);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 64, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), 2);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 20, 174, 159, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), 3);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 160, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), 4);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 205, 204, 188, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), 4);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), null);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 198, 66, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), "charging");
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 205, 204, 199, 66, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), "charging");
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 121, 68, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), null);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 122, 68, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), null);
    expect(decodeBattery(Uint8List.fromList([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 128, 191, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), null);
    expect(decodeBattery(Uint8List(20)), null);
  });

  test('kadraj sorunu: aynı satırlar telefonda da aynı hükmü verir', () {
    const cases = <(List<(String, double, double, double, double)>, String?)>[
      ([("seçenek seçenek", 0.1, 0.423, 0.381, 0.465), ("23 C)", 0.18, 0.4725, 0.422, 0.523), ("ve İkinci Aşağıdakilerden 23 23 paragraf", 0.26, 0.4875, 0.446, 0.529), ("seçenek metni Aşağıdakilerden Birinci", 0.34, 0.453, 0.378, 0.528), ("metni Aşağıdakilerden B) ve", 0.42, 0.5995, 0.431, 0.768), ("A) paragraf B) hangisi", 0.5, 0.4505, 0.352, 0.549), ("seçenek 1. doğrudur Aşağıdakilerden", 0.58, 0.479, 0.377, 0.581), ("Aşağıdakilerden seçenek", 0.66, 0.47, 0.413, 0.527)], null),
      ([("metni Aşağıdakilerden paragraf ve", 0.1, 0.3455, 0.01, 0.681), ("hangisi doğrudur 23 İkinci", 0.18, 0.4235, 0.01, 0.837), ("1.", 0.26, 0.363, 0.021, 0.705), ("ve", 0.34, 0.3795, 0.021, 0.738)], null),
      ([("Aşağıdakilerden B)", 0.1, 0.618, 0.236, 1.0), ("seçenek", 0.18, 0.521, 0.063, 0.979), ("hangisi B) seçenek İkinci", 0.26, 0.5785, 0.177, 0.98), ("hangisi ve", 0.34, 0.539, 0.098, 0.98)], "cut_right"),
      ([("A)", 0.1, 0.5, 0.021, 0.979), ("ve 23 paragraf Birinci C) C)", 0.18, 0.51, 0.02, 1.0), ("İkinci", 0.26, 0.5, 0.021, 0.979), ("Aşağıdakilerden", 0.34, 0.5, 0.021, 0.979), ("Aşağıdakilerden", 0.42, 0.505, 0.01, 1.0)], "overflow"),
      ([("ve", 0.1, 0.5095, 0.219, 0.8), ("A)", 0.18, 0.5895, 0.28, 0.899), ("B) A) paragraf seçenek paragraf A)", 0.26, 0.436, 0.117, 0.755), ("şık 23 şık doğrudur", 0.34, 0.5935, 0.259, 0.928)], null),
      ([("hangisi metni", 0.1, 0.4955, 0.087, 0.904), ("1. İkinci", 0.18, 0.6035, 0.261, 0.946), ("C)", 0.26, 0.5455, 0.242, 0.849), ("ve", 0.34, 0.615, 0.295, 0.935), ("doğrudur", 0.42, 0.4985, 0.139, 0.858)], null),
      ([], "no_text"),
      ([("İkinci hangisi", 0.1, 0.6125, 0.246, 0.979), ("hangisi metni metni şık", 0.18, 0.5885, 0.177, 1.0), ("23 hangisi C) doğrudur Aşağıdakilerden A)", 0.26, 0.5405, 0.102, 0.979), ("Aşağıdakilerden hangisi 1. şık", 0.34, 0.6135, 0.248, 0.979), ("23", 0.42, 0.5555, 0.121, 0.99)], null),
      ([], "no_text"),
      ([("A) ve Aşağıdakilerden Birinci", 0.1, 0.344, 0.02, 0.668), ("C)", 0.18, 0.444, 0.021, 0.867), ("Aşağıdakilerden", 0.26, 0.3315, 0.02, 0.643), ("Birinci ve A) C)", 0.34, 0.4595, 0.01, 0.909), ("şık 1. ve metni", 0.42, 0.406, 0.0, 0.812), ("C)", 0.5, 0.4775, 0.01, 0.945), ("hangisi", 0.58, 0.4635, 0.021, 0.906), ("paragraf C) doğrudur 23 hangisi paragraf", 0.66, 0.3685, 0.021, 0.716)], "cut_left"),
      ([("ve", 0.1, 0.5105, 0.021, 1.0), ("paragraf Aşağıdakilerden", 0.18, 0.6085, 0.217, 1.0)], null),
      ([], "no_text"),
      ([("Aşağıdakilerden doğrudur Aşağıdakilerden 23", 0.1, 0.578, 0.176, 0.98), ("şık 1.", 0.18, 0.5605, 0.141, 0.98), ("1.", 0.26, 0.5555, 0.132, 0.979)], null),
      ([("ve", 0.1, 0.584, 0.423, 0.745), ("Aşağıdakilerden", 0.18, 0.471, 0.407, 0.535), ("Birinci doğrudur A) hangisi", 0.26, 0.4925, 0.401, 0.584), ("seçenek", 0.34, 0.587, 0.41, 0.764), ("A) doğrudur", 0.42, 0.5465, 0.427, 0.666), ("B) 23 metni B)", 0.5, 0.5905, 0.418, 0.763), ("İkinci seçenek", 0.58, 0.521, 0.355, 0.687), ("paragraf hangisi B) paragraf şık A)", 0.66, 0.574, 0.408, 0.74)], null),
      ([("1. doğrudur doğrudur B) İkinci B)", 0.1, 0.342, 0.0, 0.684), ("doğrudur", 0.18, 0.578, 0.176, 0.98), ("C)", 0.26, 0.5105, 0.021, 1.0)], null),
      ([("A)", 0.1, 0.544, 0.393, 0.695), ("şık B)", 0.18, 0.4225, 0.368, 0.477), ("paragraf", 0.26, 0.534, 0.37, 0.698)], null),
      ([("B) doğrudur", 0.1, 0.568, 0.233, 0.903), ("Birinci A)", 0.18, 0.5605, 0.268, 0.853), ("Aşağıdakilerden seçenek", 0.26, 0.519, 0.224, 0.814), ("B) A) ve Aşağıdakilerden", 0.34, 0.423, 0.095, 0.751), ("1. seçenek", 0.42, 0.444, 0.249, 0.639), ("ve", 0.5, 0.4935, 0.173, 0.814), ("Aşağıdakilerden", 0.58, 0.498, 0.291, 0.705), ("B) İkinci", 0.66, 0.456, 0.148, 0.764)], null),
      ([("B) ve", 0.1, 0.5285, 0.251, 0.806), ("1. şık şık 1.", 0.18, 0.411, 0.181, 0.641), ("seçenek B) A) 23 ve paragraf", 0.26, 0.511, 0.137, 0.885), ("ve", 0.34, 0.456, 0.084, 0.828)], null),
      ([], "no_text"),
      ([("Birinci", 0.1, 0.505, 0.01, 1.0), ("şık", 0.18, 0.5055, 0.021, 0.99), ("A) Aşağıdakilerden metni şık", 0.26, 0.505, 0.01, 1.0), ("şık A) B) 1. Aşağıdakilerden 1.", 0.34, 0.5, 0.0, 1.0), ("23 paragraf metni şık C) B)", 0.42, 0.505, 0.02, 0.99), ("hangisi C) A) hangisi paragraf hangisi", 0.5, 0.5055, 0.021, 0.99), ("seçenek ve B) metni", 0.58, 0.495, 0.01, 0.98), ("1.", 0.66, 0.505, 0.02, 0.99)], "overflow"),
      ([("hangisi paragraf İkinci Birinci", 0.1, 0.4485, 0.021, 0.876), ("Aşağıdakilerden", 0.18, 0.3495, 0.021, 0.678), ("İkinci", 0.26, 0.33, 0.021, 0.639), ("seçenek seçenek Birinci paragraf 1. A)", 0.34, 0.4565, 0.021, 0.892)], null),
      ([("seçenek", 0.1, 0.5785, 0.431, 0.726), ("şık", 0.18, 0.526, 0.397, 0.655), ("metni", 0.26, 0.418, 0.369, 0.467), ("Birinci 23 Aşağıdakilerden doğrudur", 0.34, 0.519, 0.367, 0.671), ("hangisi metni", 0.42, 0.504, 0.369, 0.639)], null),
      ([("Birinci", 0.1, 0.405, 0.196, 0.614), ("ve Birinci İkinci İkinci B) hangisi", 0.18, 0.465, 0.131, 0.799)], null),
      ([("seçenek", 0.1, 0.495, 0.01, 0.98), ("A)", 0.18, 0.505, 0.01, 1.0)], null),
      ([("B) paragraf", 0.1, 0.356, 0.0, 0.712)], null),
      ([("hangisi seçenek", 0.1, 0.5005, 0.021, 0.98), ("metni hangisi İkinci İkinci", 0.18, 0.505, 0.02, 0.99), ("seçenek şık ve paragraf", 0.26, 0.4945, 0.01, 0.979)], "overflow"),
      ([], "no_text"),
      ([], "no_text"),
      ([("seçenek", 0.1, 0.519, 0.277, 0.761), ("23", 0.18, 0.4665, 0.169, 0.764), ("ve Birinci şık İkinci hangisi metni", 0.26, 0.519, 0.13, 0.908)], null),
      ([("C) Aşağıdakilerden A) ve", 0.1, 0.465, 0.01, 0.92), ("Aşağıdakilerden", 0.18, 0.361, 0.02, 0.702)], null),
      ([("doğrudur C)", 0.1, 0.517, 0.299, 0.735), ("A)", 0.18, 0.415, 0.157, 0.673), ("hangisi paragraf seçenek seçenek Birinci metni", 0.26, 0.399, 0.157, 0.641)], null),
      ([("23", 0.1, 0.4815, 0.072, 0.891), ("metni hangisi hangisi şık şık 23", 0.18, 0.411, 0.099, 0.723), ("Aşağıdakilerden", 0.26, 0.52, 0.137, 0.903), ("ve", 0.34, 0.4315, 0.179, 0.684), ("23", 0.42, 0.445, 0.163, 0.727), ("1. ve", 0.5, 0.5905, 0.258, 0.923), ("paragraf doğrudur İkinci 1.", 0.58, 0.4715, 0.186, 0.757), ("Birinci metni", 0.66, 0.562, 0.236, 0.888)], null),
      ([("metni", 0.1, 0.534, 0.434, 0.634), ("şık paragraf paragraf ve A) A)", 0.18, 0.487, 0.379, 0.595), ("Aşağıdakilerden paragraf paragraf metni 23 şık", 0.26, 0.5885, 0.441, 0.736), ("Aşağıdakilerden A) Aşağıdakilerden A)", 0.34, 0.5015, 0.441, 0.562), ("seçenek", 0.42, 0.536, 0.37, 0.702), ("doğrudur", 0.5, 0.4305, 0.377, 0.484), ("metni metni şık Birinci", 0.58, 0.507, 0.381, 0.633), ("C)", 0.66, 0.4975, 0.411, 0.584)], null),
      ([("ve B)", 0.1, 0.5245, 0.172, 0.877), ("şık 1. metni Aşağıdakilerden", 0.18, 0.343, 0.073, 0.613), ("paragraf", 0.26, 0.442, 0.157, 0.727), ("B) ve 1. metni 23 C)", 0.34, 0.4825, 0.271, 0.694)], null),
      ([("23", 0.1, 0.51, 0.02, 1.0)], "no_text"),
      ([("hangisi Birinci 1. hangisi C) B)", 0.1, 0.387, 0.353, 0.421), ("şık İkinci 1. Aşağıdakilerden", 0.18, 0.465, 0.404, 0.526), ("Aşağıdakilerden", 0.26, 0.482, 0.358, 0.606)], null),
      ([("hangisi hangisi İkinci paragraf 1. paragraf", 0.1, 0.382, 0.01, 0.754)], null),
      ([("23 Birinci", 0.1, 0.449, 0.383, 0.515), ("B)", 0.18, 0.5215, 0.357, 0.686), ("B) C)", 0.26, 0.4675, 0.417, 0.518)], null),
      ([("1.", 0.1, 0.636, 0.282, 0.99), ("doğrudur paragraf", 0.18, 0.595, 0.19, 1.0)], null),
      ([], "no_text"),
      ([("23 Aşağıdakilerden ve doğrudur şık hangisi", 0.1, 0.5465, 0.244, 0.849), ("İkinci ve", 0.18, 0.467, 0.295, 0.639), ("A) B)", 0.26, 0.4815, 0.224, 0.739), ("paragraf", 0.34, 0.512, 0.101, 0.923), ("B) 23 ve A) Birinci C)", 0.42, 0.5525, 0.207, 0.898), ("C) metni", 0.5, 0.4765, 0.197, 0.756), ("Birinci C) doğrudur B) B) şık", 0.58, 0.405, 0.143, 0.667), ("paragraf", 0.66, 0.5215, 0.155, 0.888)], null),
      ([("ve", 0.1, 0.4895, 0.0, 0.979), ("Birinci seçenek C) şık B) ve", 0.18, 0.5, 0.02, 0.98), ("ve Birinci", 0.26, 0.5105, 0.021, 1.0), ("paragraf Birinci A) C) metni seçenek", 0.34, 0.5105, 0.021, 1.0), ("23", 0.42, 0.5105, 0.021, 1.0), ("Birinci hangisi paragraf seçenek 23 Aşağıdakilerden", 0.5, 0.49, 0.0, 0.98), ("Aşağıdakilerden ve", 0.58, 0.5, 0.021, 0.979), ("seçenek Birinci doğrudur Aşağıdakilerden İkinci 23", 0.66, 0.505, 0.01, 1.0)], "overflow"),
      ([("1.", 0.1, 0.462, 0.267, 0.657), ("şık doğrudur ve şık", 0.18, 0.506, 0.092, 0.92), ("paragraf metni İkinci Aşağıdakilerden 1. 23", 0.26, 0.379, 0.137, 0.621)], null),
      ([("paragraf", 0.1, 0.3125, 0.021, 0.604), ("paragraf Aşağıdakilerden 1. 1.", 0.18, 0.4305, 0.021, 0.84), ("hangisi", 0.26, 0.437, 0.0, 0.874)], null),
      ([("metni Aşağıdakilerden A) 1.", 0.1, 0.501, 0.352, 0.65), ("1. 23", 0.18, 0.463, 0.394, 0.532)], null),
      ([("hangisi ve Birinci şık 1. A)", 0.1, 0.424, 0.221, 0.627), ("Birinci", 0.18, 0.379, 0.0, 0.758), ("Birinci 23 şık B) paragraf 1.", 0.26, 0.3585, 0.02, 0.697), ("A) 23 şık seçenek A) doğrudur", 0.34, 0.3745, 0.063, 0.686)], "cut_left"),
      ([("C)", 0.1, 0.4985, 0.203, 0.794), ("Aşağıdakilerden", 0.18, 0.426, 0.102, 0.75), ("metni", 0.26, 0.4545, 0.075, 0.834), ("B) şık Aşağıdakilerden Aşağıdakilerden", 0.34, 0.461, 0.138, 0.784), ("A)", 0.42, 0.506, 0.215, 0.797)], null),
      ([("C) Aşağıdakilerden C) hangisi", 0.1, 0.54, 0.08, 1.0), ("B)", 0.18, 0.5365, 0.083, 0.99), ("ve B) metni şık hangisi 23", 0.26, 0.6495, 0.299, 1.0), ("metni", 0.34, 0.5355, 0.092, 0.979), ("Birinci", 0.42, 0.5815, 0.183, 0.98), ("23 C) seçenek İkinci İkinci seçenek", 0.5, 0.6495, 0.299, 1.0), ("İkinci", 0.58, 0.62, 0.24, 1.0), ("Birinci metni", 0.66, 0.594, 0.188, 1.0)], "cut_right"),
      ([("paragraf şık", 0.1, 0.458, 0.021, 0.895), ("paragraf", 0.18, 0.3355, 0.02, 0.651), ("Birinci seçenek", 0.26, 0.4525, 0.0, 0.905)], "cut_left"),
      ([("doğrudur", 0.1, 0.5515, 0.375, 0.728), ("Aşağıdakilerden hangisi", 0.18, 0.456, 0.392, 0.52), ("doğrudur A)", 0.26, 0.519, 0.442, 0.596), ("Aşağıdakilerden", 0.34, 0.4215, 0.356, 0.487), ("paragraf şık ve B) Birinci 1.", 0.42, 0.504, 0.419, 0.589), ("Aşağıdakilerden", 0.5, 0.417, 0.372, 0.462), ("ve ve", 0.58, 0.4745, 0.374, 0.575), ("Birinci Aşağıdakilerden seçenek şık A) B)", 0.66, 0.4445, 0.411, 0.478)], null),
      ([("paragraf", 0.1, 0.497, 0.279, 0.715), ("C)", 0.18, 0.465, 0.111, 0.819), ("hangisi", 0.26, 0.3435, 0.057, 0.63)], null),
      ([], "no_text"),
      ([("B)", 0.1, 0.3465, 0.065, 0.628), ("C)", 0.18, 0.495, 0.0, 0.99), ("paragraf", 0.26, 0.5695, 0.139, 1.0), ("1. seçenek", 0.34, 0.5005, 0.021, 0.98)], null),
      ([("1.", 0.1, 0.382, 0.021, 0.743), ("ve seçenek Aşağıdakilerden seçenek", 0.18, 0.347, 0.01, 0.684), ("B) paragraf", 0.26, 0.383, 0.02, 0.746), ("1.", 0.34, 0.342, 0.02, 0.664)], null),
      ([], "no_text"),
      ([], "no_text"),
      ([("doğrudur", 0.1, 0.612, 0.245, 0.979), ("C) İkinci seçenek C) 23 1.", 0.18, 0.5365, 0.083, 0.99)], null),
      ([("1. hangisi 23 C) hangisi hangisi", 0.1, 0.4655, 0.388, 0.543), ("B) şık", 0.18, 0.5255, 0.364, 0.687), ("metni 23", 0.26, 0.5415, 0.396, 0.687)], null),
      ([("paragraf B)", 0.1, 0.4435, 0.164, 0.723), ("hangisi 23", 0.18, 0.608, 0.28, 0.936), ("A) C)", 0.26, 0.5595, 0.179, 0.94), ("Birinci B) seçenek Birinci A) C)", 0.34, 0.539, 0.13, 0.948), ("şık doğrudur ve A) ve hangisi", 0.42, 0.454, 0.093, 0.815), ("1. İkinci metni seçenek", 0.5, 0.5085, 0.22, 0.797), ("1. İkinci", 0.58, 0.4445, 0.199, 0.69), ("1. Aşağıdakilerden", 0.66, 0.4345, 0.062, 0.807)], null),
      ([], "no_text"),
      ([("Aşağıdakilerden", 0.1, 0.505, 0.02, 0.99), ("ve Aşağıdakilerden C) B)", 0.18, 0.4995, 0.02, 0.979)], null),
      ([], "no_text"),
      ([("metni paragraf", 0.1, 0.51, 0.02, 1.0)], null),
      ([("şık 23 Birinci 23", 0.1, 0.5545, 0.129, 0.98), ("ve B)", 0.18, 0.5295, 0.069, 0.99), ("Birinci", 0.26, 0.541, 0.092, 0.99)], null),
      ([("paragraf Aşağıdakilerden", 0.1, 0.369, 0.057, 0.681), ("1. doğrudur A) metni A) C)", 0.18, 0.507, 0.163, 0.851), ("metni Birinci", 0.26, 0.583, 0.292, 0.874)], null),
      ([("A) C) C) hangisi Birinci C)", 0.1, 0.498, 0.055, 0.941), ("doğrudur 23", 0.18, 0.4525, 0.198, 0.707), ("paragraf", 0.26, 0.4045, 0.132, 0.677)], null),
      ([], "no_text"),
      ([("B) A)", 0.1, 0.424, 0.021, 0.827), ("İkinci İkinci seçenek doğrudur C) 1.", 0.18, 0.4705, 0.0, 0.941), ("1. 1. şık Aşağıdakilerden seçenek B)", 0.26, 0.37, 0.021, 0.719), ("Birinci B) doğrudur B)", 0.34, 0.424, 0.021, 0.827), ("23", 0.42, 0.3835, 0.0, 0.767)], null),
      ([("ve A) şık B) paragraf 1.", 0.1, 0.5435, 0.403, 0.684), ("1. 23", 0.18, 0.41, 0.372, 0.448), ("A) B) paragraf paragraf", 0.26, 0.4105, 0.368, 0.453), ("İkinci", 0.34, 0.5375, 0.395, 0.68)], null),
      ([], "no_text"),
      ([("metni Aşağıdakilerden paragraf paragraf İkinci İkinci", 0.1, 0.51, 0.02, 1.0), ("paragraf şık", 0.18, 0.5005, 0.021, 0.98), ("Aşağıdakilerden", 0.26, 0.5, 0.0, 1.0), ("1.", 0.34, 0.5055, 0.021, 0.99), ("metni", 0.42, 0.5105, 0.021, 1.0), ("A) A) şık seçenek doğrudur hangisi", 0.5, 0.5005, 0.021, 0.98), ("A)", 0.58, 0.5055, 0.021, 0.99), ("1.", 0.66, 0.4945, 0.01, 0.979)], "cut_right"),
      ([("paragraf", 0.1, 0.5, 0.01, 0.99)], null),
      ([("seçenek doğrudur", 0.1, 0.6215, 0.253, 0.99)], null),
      ([], "no_text"),
      ([("1.", 0.1, 0.5355, 0.071, 1.0), ("paragraf", 0.18, 0.6435, 0.297, 0.99), ("paragraf", 0.26, 0.565, 0.13, 1.0), ("ve metni Birinci şık", 0.34, 0.586, 0.182, 0.99), ("paragraf seçenek", 0.42, 0.538, 0.076, 1.0)], "cut_right"),
      ([("B) seçenek İkinci Aşağıdakilerden", 0.1, 0.6375, 0.295, 0.98), ("Birinci seçenek", 0.18, 0.528, 0.056, 1.0)], null),
      ([("seçenek", 0.1, 0.3285, 0.02, 0.637), ("İkinci seçenek İkinci metni", 0.18, 0.35, 0.02, 0.68)], null),
      ([("1. şık doğrudur hangisi doğrudur 23", 0.1, 0.4205, 0.01, 0.831), ("paragraf", 0.18, 0.402, 0.021, 0.783), ("şık A) C) Aşağıdakilerden", 0.26, 0.315, 0.01, 0.62), ("Aşağıdakilerden", 0.34, 0.372, 0.02, 0.724), ("şık", 0.42, 0.305, 0.01, 0.6)], "cut_left"),
      ([("Aşağıdakilerden", 0.1, 0.4725, 0.01, 0.935), ("hangisi", 0.18, 0.39, 0.0, 0.78), ("A) Birinci 1. İkinci", 0.26, 0.4245, 0.0, 0.849), ("C)", 0.34, 0.342, 0.021, 0.663), ("doğrudur A) B) B)", 0.42, 0.4325, 0.0, 0.865)], "cut_left"),
      ([("seçenek Aşağıdakilerden", 0.1, 0.5055, 0.021, 0.99), ("seçenek", 0.18, 0.5005, 0.021, 0.98)], null),
      ([("Aşağıdakilerden", 0.1, 0.3665, 0.021, 0.712)], null),
      ([("hangisi", 0.1, 0.479, 0.43, 0.528)], "no_text"),
      ([("Aşağıdakilerden Birinci 1. hangisi hangisi Aşağıdakilerden", 0.1, 0.5, 0.021, 0.979), ("İkinci metni İkinci seçenek B) metni", 0.18, 0.5105, 0.021, 1.0), ("1.", 0.26, 0.5, 0.01, 0.99)], null),
      ([("doğrudur", 0.1, 0.6195, 0.26, 0.979), ("ve metni A) ve A) ve", 0.18, 0.6205, 0.261, 0.98), ("hangisi", 0.26, 0.5445, 0.099, 0.99)], "cut_right"),
      ([("C) doğrudur ve 23", 0.1, 0.415, 0.0, 0.83), ("23", 0.18, 0.373, 0.021, 0.725)], null),
      ([("23 C) doğrudur paragraf", 0.1, 0.4945, 0.01, 0.979), ("ve", 0.18, 0.5, 0.02, 0.98), ("paragraf", 0.26, 0.5, 0.021, 0.979), ("paragraf", 0.34, 0.51, 0.02, 1.0)], "cut_left"),
      ([], "no_text"),
      ([("Aşağıdakilerden 23 B) İkinci doğrudur C)", 0.1, 0.505, 0.01, 1.0), ("metni", 0.18, 0.495, 0.0, 0.99)], null),
      ([("Aşağıdakilerden Birinci ve metni", 0.1, 0.496, 0.382, 0.61), ("1.", 0.18, 0.5305, 0.405, 0.656), ("paragraf Birinci metni B) hangisi A)", 0.26, 0.462, 0.366, 0.558), ("metni Birinci hangisi seçenek", 0.34, 0.4885, 0.364, 0.613)], null),
      ([("Birinci", 0.1, 0.4535, 0.021, 0.886), ("İkinci İkinci", 0.18, 0.451, 0.021, 0.881), ("şık", 0.26, 0.455, 0.02, 0.89)], null),
      ([("şık doğrudur B) A) B) Birinci", 0.1, 0.4635, 0.0, 0.927), ("Aşağıdakilerden", 0.18, 0.3655, 0.02, 0.711), ("İkinci", 0.26, 0.345, 0.021, 0.669), ("B)", 0.34, 0.428, 0.01, 0.846), ("paragraf doğrudur metni şık", 0.42, 0.419, 0.02, 0.818), ("şık seçenek", 0.5, 0.395, 0.02, 0.77), ("B) paragraf 1. B)", 0.58, 0.472, 0.021, 0.923), ("C) seçenek hangisi Birinci hangisi şık", 0.66, 0.381, 0.01, 0.752)], "cut_left"),
      ([("A) hangisi", 0.1, 0.4145, 0.157, 0.672), ("Aşağıdakilerden", 0.18, 0.5595, 0.291, 0.828), ("doğrudur hangisi", 0.26, 0.413, 0.142, 0.684), ("B) C) 23 23 1. 1.", 0.34, 0.4105, 0.095, 0.726), ("şık B) paragraf ve", 0.42, 0.509, 0.086, 0.932)], null),
      ([("23", 0.1, 0.597, 0.204, 0.99)], "no_text"),
      ([("Birinci Birinci", 0.1, 0.3965, 0.0, 0.793), ("hangisi C) A) şık", 0.18, 0.5, 0.02, 0.98), ("şık", 0.26, 0.5055, 0.021, 0.99)], null),
      ([("hangisi", 0.1, 0.4945, 0.01, 0.979), ("hangisi hangisi", 0.18, 0.4995, 0.02, 0.979), ("B) doğrudur Aşağıdakilerden Birinci metni paragraf", 0.26, 0.5005, 0.021, 0.98), ("İkinci İkinci C) hangisi şık seçenek", 0.34, 0.495, 0.0, 0.99), ("hangisi", 0.42, 0.505, 0.01, 1.0), ("metni", 0.5, 0.4895, 0.0, 0.979), ("ve", 0.58, 0.5, 0.02, 0.98), ("hangisi", 0.66, 0.4895, 0.0, 0.979)], "cut_left"),
      ([("şık", 0.1, 0.616, 0.253, 0.979)], "no_text"),
      ([("B) paragraf şık 23 C) paragraf", 0.1, 0.48, 0.021, 0.939), ("ve A) İkinci ve A) paragraf", 0.18, 0.3785, 0.021, 0.736), ("1. Aşağıdakilerden şık ve", 0.26, 0.3505, 0.01, 0.691)], null),
      ([("1. ve B) ve 1. seçenek", 0.1, 0.4895, 0.0, 0.979), ("B) B) şık Birinci metni Aşağıdakilerden", 0.18, 0.5, 0.01, 0.99)], null),
      ([("doğrudur paragraf", 0.1, 0.549, 0.45, 0.648)], null),
      ([("ve Birinci 1. şık", 0.1, 0.3645, 0.0, 0.729), ("paragraf", 0.18, 0.4425, 0.02, 0.865)], null),
      ([("C) paragraf hangisi C)", 0.1, 0.584, 0.178, 0.99), ("B)", 0.18, 0.6215, 0.243, 1.0), ("23", 0.26, 0.5655, 0.131, 1.0), ("İkinci Aşağıdakilerden C) İkinci", 0.34, 0.6315, 0.273, 0.99)], null),
      ([("ve doğrudur 1. hangisi B) Aşağıdakilerden", 0.1, 0.6445, 0.289, 1.0), ("paragraf 23 doğrudur Birinci", 0.18, 0.6045, 0.209, 1.0)], null),
      ([("B)", 0.1, 0.495, 0.0, 0.99)], "no_text"),
      ([("ve seçenek Aşağıdakilerden B) A) 1.", 0.1, 0.6085, 0.286, 0.931), ("A) şık ve hangisi hangisi İkinci", 0.18, 0.4145, 0.077, 0.752), ("hangisi ve", 0.26, 0.593, 0.251, 0.935), ("şık", 0.34, 0.5375, 0.185, 0.89)], null),
      ([("A) A) C) A)", 0.1, 0.579, 0.158, 1.0), ("A)", 0.18, 0.524, 0.058, 0.99), ("B) A) B) A) C) A)", 0.26, 0.6225, 0.255, 0.99)], null),
      ([("paragraf doğrudur Birinci metni", 0.1, 0.4995, 0.02, 0.979), ("İkinci", 0.18, 0.4945, 0.01, 0.979)], null),
      ([("İkinci metni", 0.1, 0.315, 0.0, 0.63), ("ve doğrudur ve Birinci paragraf 23", 0.18, 0.463, 0.01, 0.916), ("İkinci İkinci paragraf 23", 0.26, 0.483, 0.021, 0.945), ("paragraf", 0.34, 0.322, 0.02, 0.624), ("Aşağıdakilerden", 0.42, 0.4515, 0.02, 0.883)], "cut_left"),
      ([("Birinci", 0.1, 0.595, 0.19, 1.0)], "no_text"),
      ([("şık", 0.1, 0.5475, 0.399, 0.696), ("Birinci paragraf Aşağıdakilerden paragraf İkinci B)", 0.18, 0.5565, 0.388, 0.725), ("doğrudur Birinci İkinci 23 Birinci hangisi", 0.26, 0.503, 0.424, 0.582), ("metni hangisi Birinci seçenek Aşağıdakilerden ve", 0.34, 0.5315, 0.427, 0.636)], null),
      ([("paragraf", 0.1, 0.5, 0.02, 0.98), ("şık Birinci 23 doğrudur hangisi C)", 0.18, 0.505, 0.02, 0.99), ("1. paragraf", 0.26, 0.5, 0.0, 1.0), ("şık", 0.34, 0.505, 0.02, 0.99), ("1.", 0.42, 0.505, 0.02, 0.99), ("1. C)", 0.5, 0.5055, 0.021, 0.99), ("metni", 0.58, 0.5105, 0.021, 1.0), ("23 Aşağıdakilerden", 0.66, 0.5, 0.021, 0.979)], "overflow"),
      ([("C) şık şık seçenek 1. seçenek", 0.1, 0.313, 0.02, 0.606), ("seçenek Birinci İkinci şık hangisi 1.", 0.18, 0.446, 0.01, 0.882), ("doğrudur A) paragraf İkinci", 0.26, 0.472, 0.021, 0.923), ("1.", 0.34, 0.447, 0.01, 0.884), ("A) 23 A) seçenek", 0.42, 0.3705, 0.021, 0.72), ("Aşağıdakilerden", 0.5, 0.4625, 0.01, 0.915), ("ve B) paragraf ve", 0.58, 0.322, 0.021, 0.623), ("metni A) Aşağıdakilerden hangisi İkinci 23", 0.66, 0.3785, 0.0, 0.757)], "cut_left"),
      ([("şık Aşağıdakilerden ve 23", 0.1, 0.385, 0.157, 0.613)], null),
      ([("Birinci", 0.1, 0.454, 0.021, 0.887), ("Aşağıdakilerden paragraf", 0.18, 0.3485, 0.02, 0.677), ("Aşağıdakilerden", 0.26, 0.3345, 0.02, 0.649), ("C) ve A) doğrudur İkinci paragraf", 0.34, 0.4565, 0.0, 0.913), ("C) B) metni B)", 0.42, 0.3625, 0.01, 0.715)], "cut_left"),
      ([("23", 0.1, 0.5, 0.0, 1.0)], "no_text"),
      ([("paragraf", 0.1, 0.4525, 0.223, 0.682), ("doğrudur C) seçenek şık A) metni", 0.18, 0.4355, 0.191, 0.68), ("A)", 0.26, 0.418, 0.102, 0.734), ("23", 0.34, 0.5265, 0.193, 0.86), ("1. İkinci 23 İkinci", 0.42, 0.448, 0.131, 0.765), ("doğrudur paragraf", 0.5, 0.5155, 0.151, 0.88), ("hangisi metni şık doğrudur hangisi hangisi", 0.58, 0.575, 0.242, 0.908), ("23", 0.66, 0.5295, 0.183, 0.876)], null),
      ([("ve", 0.1, 0.5, 0.02, 0.98), ("Aşağıdakilerden hangisi Birinci A) doğrudur seçenek", 0.18, 0.495, 0.0, 0.99)], null),
      ([], "no_text"),
      ([("Aşağıdakilerden 23", 0.1, 0.3805, 0.01, 0.751)], null),
      ([("hangisi", 0.1, 0.495, 0.0, 0.99), ("1.", 0.18, 0.5, 0.0, 1.0)], null),
      ([("hangisi", 0.1, 0.3585, 0.097, 0.62), ("Birinci ve B) seçenek", 0.18, 0.5065, 0.238, 0.775)], null),
      ([("C)", 0.1, 0.3205, 0.021, 0.62)], "no_text"),
      ([("seçenek Birinci 1. şık", 0.1, 0.505, 0.01, 1.0), ("B)", 0.18, 0.495, 0.0, 0.99), ("Aşağıdakilerden", 0.26, 0.495, 0.0, 0.99), ("metni İkinci 23 hangisi metni B)", 0.34, 0.49, 0.0, 0.98), ("şık", 0.42, 0.5, 0.0, 1.0), ("İkinci", 0.5, 0.5, 0.02, 0.98), ("şık B)", 0.58, 0.495, 0.0, 0.99), ("B)", 0.66, 0.5055, 0.021, 0.99)], "overflow"),
      ([("ve 23 C) paragraf doğrudur B)", 0.1, 0.6405, 0.281, 1.0), ("Birinci Aşağıdakilerden", 0.18, 0.622, 0.265, 0.979), ("İkinci 1. C) hangisi", 0.26, 0.5205, 0.061, 0.98), ("seçenek hangisi", 0.34, 0.607, 0.234, 0.98), ("23", 0.42, 0.608, 0.237, 0.979), ("hangisi paragraf", 0.5, 0.619, 0.238, 1.0), ("doğrudur doğrudur", 0.58, 0.6015, 0.224, 0.979), ("ve", 0.66, 0.574, 0.168, 0.98)], "cut_right"),
      ([("1. paragraf", 0.1, 0.431, 0.194, 0.668)], null),
      ([("metni", 0.1, 0.422, 0.223, 0.621), ("doğrudur", 0.18, 0.4365, 0.198, 0.675), ("Aşağıdakilerden ve", 0.26, 0.595, 0.259, 0.931)], null),
      ([("hangisi paragraf B) B)", 0.1, 0.525, 0.07, 0.98), ("B)", 0.18, 0.5775, 0.155, 1.0), ("B)", 0.26, 0.606, 0.232, 0.98), ("şık ve doğrudur A)", 0.34, 0.521, 0.062, 0.98)], null),
      ([("B) paragraf Birinci A) 1. şık", 0.1, 0.5, 0.01, 0.99), ("1. 1. İkinci ve hangisi doğrudur", 0.18, 0.4995, 0.02, 0.979)], null),
      ([("ve Birinci", 0.1, 0.643, 0.286, 1.0), ("1. 1.", 0.18, 0.596, 0.213, 0.979), ("metni", 0.26, 0.5925, 0.205, 0.98), ("İkinci", 0.34, 0.5935, 0.207, 0.98), ("1. İkinci B) seçenek paragraf ve", 0.42, 0.5315, 0.063, 1.0), ("şık", 0.5, 0.585, 0.19, 0.98), ("Birinci", 0.58, 0.516, 0.053, 0.979), ("İkinci şık İkinci İkinci B) hangisi", 0.66, 0.5285, 0.057, 1.0)], "cut_right"),
      ([("A) hangisi B) 23 B) doğrudur", 0.1, 0.336, 0.02, 0.652), ("metni B) İkinci paragraf şık Aşağıdakilerden", 0.18, 0.372, 0.0, 0.744), ("seçenek", 0.26, 0.3725, 0.021, 0.724), ("paragraf seçenek", 0.34, 0.381, 0.02, 0.742)], "cut_left"),
      ([("C) Birinci 1. şık metni doğrudur", 0.1, 0.4895, 0.0, 0.979), ("Aşağıdakilerden ve 23 paragraf", 0.18, 0.5055, 0.021, 0.99), ("metni", 0.26, 0.5005, 0.021, 0.98), ("23 B) A) hangisi metni seçenek", 0.34, 0.505, 0.02, 0.99), ("şık", 0.42, 0.4895, 0.0, 0.979)], "overflow"),
      ([], "no_text"),
      ([("doğrudur hangisi C) C) A) 1.", 0.1, 0.4705, 0.021, 0.92), ("doğrudur Aşağıdakilerden A) Birinci seçenek seçenek", 0.18, 0.4145, 0.0, 0.829), ("Birinci", 0.26, 0.3375, 0.01, 0.665), ("1. seçenek B) doğrudur metni hangisi", 0.34, 0.329, 0.02, 0.638), ("seçenek", 0.42, 0.478, 0.021, 0.935), ("İkinci 1.", 0.5, 0.468, 0.021, 0.915), ("B)", 0.58, 0.4145, 0.01, 0.819), ("A)", 0.66, 0.3055, 0.01, 0.601)], "cut_left"),
      ([("1. 1. Aşağıdakilerden 1. doğrudur doğrudur", 0.1, 0.4925, 0.432, 0.553), ("metni Aşağıdakilerden A) metni", 0.18, 0.4885, 0.418, 0.559), ("A)", 0.26, 0.5695, 0.43, 0.709), ("A) İkinci Aşağıdakilerden B)", 0.34, 0.412, 0.385, 0.439), ("seçenek", 0.42, 0.4535, 0.35, 0.557)], "small"),
      ([("1.", 0.1, 0.438, 0.19, 0.686), ("23", 0.18, 0.525, 0.206, 0.844), ("seçenek B)", 0.26, 0.6135, 0.282, 0.945), ("paragraf hangisi A) metni", 0.34, 0.357, 0.099, 0.615), ("1.", 0.42, 0.5685, 0.252, 0.885)], null),
      ([("doğrudur", 0.1, 0.4785, 0.134, 0.823), ("B) 23", 0.18, 0.518, 0.253, 0.783), ("şık paragraf", 0.26, 0.4925, 0.057, 0.928), ("1. şık ve metni seçenek 1.", 0.34, 0.4195, 0.065, 0.774), ("A)", 0.42, 0.4615, 0.265, 0.658)], null),
      ([], "no_text"),
      ([("C)", 0.1, 0.6105, 0.242, 0.979), ("metni ve 23 metni", 0.18, 0.5585, 0.117, 1.0), ("Aşağıdakilerden", 0.26, 0.567, 0.155, 0.979), ("23", 0.34, 0.5715, 0.143, 1.0), ("Birinci", 0.42, 0.634, 0.278, 0.99)], "cut_right"),
      ([("Aşağıdakilerden C) 23 şık", 0.1, 0.3745, 0.021, 0.728), ("hangisi", 0.18, 0.338, 0.01, 0.666)], null),
      ([("23", 0.1, 0.5215, 0.064, 0.979), ("23 Birinci B) paragraf", 0.18, 0.597, 0.214, 0.98), ("B) Birinci ve 1.", 0.26, 0.5355, 0.092, 0.979)], null),
      ([("A) Birinci Birinci 1.", 0.1, 0.5, 0.021, 0.979), ("B) hangisi Birinci C)", 0.18, 0.5105, 0.021, 1.0), ("B) C) hangisi Aşağıdakilerden A) ve", 0.26, 0.5, 0.0, 1.0)], "cut_right"),
      ([("Aşağıdakilerden", 0.1, 0.497, 0.101, 0.893), ("A) A) metni Aşağıdakilerden", 0.18, 0.4585, 0.054, 0.863), ("23", 0.26, 0.5885, 0.281, 0.896), ("1.", 0.34, 0.457, 0.244, 0.67), ("Aşağıdakilerden", 0.42, 0.505, 0.195, 0.815)], null),
      ([("şık 1. seçenek İkinci", 0.1, 0.436, 0.17, 0.702), ("şık şık", 0.18, 0.5055, 0.021, 0.99), ("23 1. ve 23", 0.26, 0.3645, 0.021, 0.708), ("ve", 0.34, 0.6245, 0.27, 0.979)], null),
      ([("23 paragraf C) B) hangisi Birinci", 0.1, 0.5315, 0.224, 0.839), ("şık metni", 0.18, 0.452, 0.273, 0.631), ("Birinci", 0.26, 0.3705, 0.129, 0.612), ("İkinci hangisi doğrudur İkinci", 0.34, 0.461, 0.21, 0.712), ("ve", 0.42, 0.4905, 0.192, 0.789), ("doğrudur", 0.5, 0.4605, 0.145, 0.776), ("Birinci", 0.58, 0.458, 0.163, 0.753), ("A) Aşağıdakilerden seçenek A)", 0.66, 0.518, 0.173, 0.863)], null),
      ([("İkinci 23 Birinci B)", 0.1, 0.563, 0.396, 0.73), ("metni", 0.18, 0.4135, 0.361, 0.466), ("şık şık Aşağıdakilerden İkinci metni Birinci", 0.26, 0.5115, 0.442, 0.581)], null),
      ([("A) metni", 0.1, 0.5435, 0.148, 0.939), ("Aşağıdakilerden 23 şık metni şık metni", 0.18, 0.571, 0.195, 0.947)], null),
      ([("B) paragraf", 0.1, 0.4355, 0.385, 0.486), ("metni metni C) B) ve 23", 0.18, 0.5205, 0.363, 0.678), ("C) 1.", 0.26, 0.522, 0.381, 0.663), ("metni hangisi İkinci şık 23 hangisi", 0.34, 0.472, 0.373, 0.571)], null),
      ([], "no_text"),
      ([("İkinci doğrudur B) ve doğrudur İkinci", 0.1, 0.62, 0.24, 1.0), ("seçenek", 0.18, 0.5885, 0.198, 0.979)], null),
      ([("şık paragraf C) seçenek", 0.1, 0.31, 0.0, 0.62), ("hangisi Birinci A) Aşağıdakilerden", 0.18, 0.3905, 0.01, 0.771)], null),
      ([("ve C) Aşağıdakilerden B) Birinci hangisi", 0.1, 0.4205, 0.205, 0.636), ("hangisi C) şık 1. İkinci doğrudur", 0.18, 0.5555, 0.256, 0.855)], null),
      ([("Aşağıdakilerden", 0.1, 0.49, 0.0, 0.98), ("Aşağıdakilerden", 0.18, 0.495, 0.0, 0.99), ("metni B)", 0.26, 0.505, 0.02, 0.99), ("1.", 0.34, 0.4995, 0.02, 0.979)], "overflow"),
      ([("paragraf 23 paragraf Birinci", 0.1, 0.548, 0.096, 1.0), ("doğrudur metni", 0.18, 0.4405, 0.021, 0.86), ("hangisi şık 1. 23", 0.26, 0.505, 0.02, 0.99), ("şık C) B) 1. seçenek hangisi", 0.34, 0.308, 0.0, 0.616), ("paragraf", 0.42, 0.594, 0.198, 0.99), ("Birinci Aşağıdakilerden 23 metni Birinci hangisi", 0.5, 0.389, 0.151, 0.627), ("23 şık", 0.58, 0.5315, 0.157, 0.906), ("1. İkinci seçenek metni ve C)", 0.66, 0.385, 0.062, 0.708)], null),
      ([("Aşağıdakilerden", 0.1, 0.5615, 0.144, 0.979), ("23 Aşağıdakilerden 1. Aşağıdakilerden", 0.18, 0.5265, 0.053, 1.0), ("seçenek", 0.26, 0.551, 0.112, 0.99)], "cut_right"),
      ([("C) doğrudur Birinci seçenek Birinci İkinci", 0.1, 0.4565, 0.379, 0.534), ("hangisi seçenek hangisi C)", 0.18, 0.478, 0.407, 0.549)], null),
      ([], "no_text"),
      ([("İkinci doğrudur metni ve", 0.1, 0.342, 0.0, 0.684), ("İkinci", 0.18, 0.417, 0.021, 0.813), ("ve 1. 1. ve", 0.26, 0.4365, 0.02, 0.853), ("seçenek", 0.34, 0.3925, 0.02, 0.765), ("A)", 0.42, 0.324, 0.01, 0.638), ("metni", 0.5, 0.4635, 0.0, 0.927), ("paragraf ve Aşağıdakilerden doğrudur 23 metni", 0.58, 0.3745, 0.02, 0.729), ("Aşağıdakilerden C) metni Birinci", 0.66, 0.3125, 0.01, 0.615)], "cut_left"),
      ([("şık 1.", 0.1, 0.4915, 0.4, 0.583), ("1. şık ve şık Aşağıdakilerden ve", 0.18, 0.393, 0.358, 0.428)], null),
      ([("Birinci", 0.1, 0.315, 0.021, 0.609)], "no_text"),
      ([("doğrudur A)", 0.1, 0.597, 0.204, 0.99), ("hangisi A) Aşağıdakilerden Birinci", 0.18, 0.637, 0.284, 0.99), ("1.", 0.26, 0.599, 0.218, 0.98), ("Aşağıdakilerden A) şık ve ve A)", 0.34, 0.5415, 0.093, 0.99), ("A)", 0.42, 0.5, 0.02, 0.98)], "cut_right"),
      ([], "no_text"),
    ];
    for (final (lines, want) in cases) {
      final spot = [for (final (text, top, mid, left, right) in lines) SpotLine(text, top, mid, left, right)];
      expect(frameIssue(spot), want, reason: '$lines');
      expect(questionSight(spot).issue, want, reason: '$lines');
    }
  });

  test('kamera pili: süzme ve düşük şarj uyarısı aynı', () {
    Uint8List header(double value) {
      final h = Uint8List(83);
      ByteData.sublistView(h).setFloat32(batteryHeaderOffset, value, Endian.little);
      return h;
    }

    final monitor = BatteryMonitor();
    const feeds = <(double, Object?)>[(4.0, null), (4.0, null), (4.0, null), (4.0, null), (4.0, null), (4.0, null), (4.0, null), (4.0, 3), (4.0, null), (1.0, null), (2.0, null), (2.0, null), (2.0, null), (2.0, null), (2.0, null), (2.0, null), (2.0, null), (2.0, 1), (99.0, null), (99.0, null), (99.0, null), (99.0, null), (99.0, null), (99.0, null), (99.0, null), (3.0, null), (99.0, null), (99.0, null), (99.0, null), (99.0, null), (99.0, null), (99.0, null), (99.0, null), (99.0, "charging"), (99.0, null), (1.0, null), (1.0, null), (1.0, null), (1.0, null), (1.0, null), (1.0, null), (1.0, null), (1.0, 0), (1.0, null), (1.0, null), (1.0, null)];
    for (var i = 0; i < feeds.length; i++) {
      expect(monitor.feed(header(feeds[i].$1), i.toDouble()), feeds[i].$2, reason: 'kare $i');
    }
    expect(monitor.current(45.0), 0);
    expect(monitor.current(106.0), null);
    monitor.reset();
    expect(monitor.current(45.0), isNull);
    final watcher = LowBatteryWatcher();
    const levels = <(Object?, int?)>[(4, null), (3, null), (2, null), (1, 1), (1, null), (0, 0), (0, null), (1, null), ("charging", null), (1, 1), (2, null), (0, 0), (null, null), (0, null), (1, null)];
    for (final (level, want) in levels) {
      expect(watcher.update(level), want, reason: '$level');
    }
  });

  test('yeni komutlar: Windows tablosundaki her söyleniş telefonda da aynı komuta gider', () {
    const cases = <(String, String)>[
      ("ortak paragrafı çek", "capture_passage"),
      ("paragrafı çek", "capture_passage"),
      ("paragraf çek", "capture_passage"),
      ("ortak paragrafı iptal et", "cancel_passage"),
      ("paragrafı iptal et", "cancel_passage"),
      ("paragrafı sil", "cancel_passage"),
      ("bekleyenleri gönder", "resend"),
      ("bekleyen taramaları gönder", "resend"),
      ("taramayı yeniden gönder", "resend"),
      ("yeniden gönder", "resend"),
      ("kadraj kontrolü", "view_check"),
      ("kadrajı kontrol et", "view_check"),
      ("kadraj nasıl", "view_check"),
      ("kadraj iyi mi", "view_check"),
      ("sesle konumlandırmayı aç", "set:guidance:1"),
      ("konumlandırmayı aç", "set:guidance:1"),
      ("yönlendirmeyi aç", "set:guidance:1"),
      ("sesle konumlandırmayı kapat", "set:guidance:0"),
      ("konumlandırmayı kapat", "set:guidance:0"),
      ("yönlendirmeyi kapat", "set:guidance:0"),
      ("kamera pili", "report:camera_battery"),
      ("kamera şarjı", "report:camera_battery"),
      ("kameranın pili", "report:camera_battery"),
      ("kameranın şarjı", "report:camera_battery"),
      ("toplu çekimde konumlandırmayı aç", "set:series_guidance:1"),
      ("konumlandırma desteğini kapat", "set:series_guidance:0"),
      ("kamera durumu", "report:camera"),
      ("pil durumu", "report:battery"),
    ];
    for (final (phrase, name) in cases) {
      expect(examNamedCommand(phrase), name, reason: phrase);
      expect(examCommandOf(phrase), ExamCommand.named, reason: phrase);
    }
    for (final phrase in const ["soruyu çek", "soru oku", "pdf gönder", "taramayı başlat", "yeniden oku", "tekrar oku"]) {
      expect(examNamedCommand(phrase), isNull, reason: phrase);
      expect(examCommandOf(phrase), isNotNull, reason: phrase);
    }
  });

  // ---- akış sınamaları (elle yazılmıştır; tools/kadraj_akis_sinamasi.dart.txt)
  setUp(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const ['egitim/system', 'com.llfbandit.record/messages']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async => null);
    }
    FramingTiming.troubleEvery = 20.0;
    FramingTiming.positionSeconds = 30.0;
  });

  /// Sahte bulut: [replies] sırasındaki cevabı verir; [fail] true iken her istek reddedilir (400: yeniden denenmeden bildirilir;
  /// tek firma sırasında firmanın öteki modelleri de denenir).
  Future<AppServices> services(WidgetTester tester, List<String> replies, List<Map<String, dynamic>> bodies,
      {Map<String, Object> prefs = const {}, List<bool>? fail}) async {
    SharedPreferences.setMockInitialValues({
      'cloudEnabled': true, 'examScanSeconds': 60, 'examCaptureSeconds': 3, 'examAnswerGap': 0, 'examSpokenProgress': false,
      'examGapNarration': false, ...prefs, //
    });
    final s = (await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('ea_kadraj_test');
      return AppServices.createAt(dir.path, libraryRoot: '${dir.path}/kutuphaneler');
    }))!;
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'ANAHTAR')
        .withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Gemini X', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      bodies.add(jsonDecode(body) as Map<String, dynamic>);
      if (fail != null && fail.first) return (status: 400, body: '{"error":{"message":"istek kabul edilmedi"}}');
      final reply = replies.removeAt(0);
      return (
        status: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': reply},
                ],
              },
            },
          ],
        }),
      );
    });
    return s;
  }

  var frameNo = 0;
  Future<FrameMeasure?> measure(Uint8List jpeg) async => FrameMeasure(
        400,
        1.0,
        Float32List(signatureRows * signatureCols)..fillRange(0, signatureRows * signatureCols, (frameNo++ * 5).toDouble()),
        null,
      );
  var grabNo = 0;
  Future<Uint8List?> grab() async {
    await Future<void>.delayed(const Duration(milliseconds: 40));
    return Uint8List.fromList([0xFF, 0xD8, grabNo++ & 0xFF]);
  }

  QuestionSight sight({Set<int> numbers = const {}, bool looks = false, String? cut, String? issue, int chars = 100}) => QuestionSight()
    ..numbers.addAll(numbers)
    ..looks = looks
    ..cut = cut
    ..issue = issue
    ..chars = chars;

  /// Kamera durgun: imza değişmez (sesle konumlandırma ölçer).
  Future<FrameMeasure?> stillMeasure(Uint8List jpeg) async =>
      FrameMeasure(400, 1.0, Float32List(signatureRows * signatureCols), null);

  /// Sahte piksel ölçüsü: yazı kutusu [x0]–[x1] (yatay), netlik 1.
  FrameView pageView(double x0, double x1) {
    final m = gd.PageMetrics()
      ..hasPage = true
      ..hasText = true
      ..x0 = x0
      ..x1 = x1
      ..y0 = 0.2
      ..y1 = 0.8
      ..cells = 600
      ..sharp = 1.0
      ..glyphs = 200
      ..glyphShare = 0.95;
    return FrameView(m, 1.0, null, 1920, 1080);
  }

  int images(Map<String, dynamic> body) =>
      (((body['contents'] as List).first as Map)['parts'] as List).where((p) => (p as Map).containsKey('inlineData')).length;
  String textOf(Map<String, dynamic> body) => ((((body['contents'] as List).first as Map)['parts'] as List).last as Map)['text'] as String;

  testWidgets('cevapsız tarama saklanır; sonraki başarılı gönderimden sonra ve komutla yeniden gönderilir', (tester) async {
    final replies = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final fail = [true];
    final s = await services(tester, replies, bodies, fail: fail);
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_bekleyen'));
    final flow = ExamFlow(s, measure: measure, root: () async => dir);
    final said = <String>[];
    flow.onSay = said.add;

    // Gönderilemeyen tarama saklanır
    await tester.runAsync(() => flow.startCapture(grab));
    expect(flow.session.pending.length, 1);
    final first = flow.session.pending.single;
    expect(first.kind, 'capture');
    expect(first.failures, 1);
    expect(first.paths, isNotEmpty);
    expect(await tester.runAsync(() => File(first.paths.first).exists()), isTrue);
    expect(said.last, endsWith(scanSaved(1)));
    expect(flow.phase, ExamPhase.idle);
    expect(flow.session.answers, isEmpty);
    final sentImages = images(bodies.first);
    expect(first.paths.length, sentImages, reason: 'gönderilen her kare saklanır');

    // Program kapanıp açılınca bekleyenler durur
    final again = ExamSession.decode(flow.session.encode());
    expect(again.pending.single.paths, first.paths);
    expect(again.pending.single.kind, 'capture');
    expect(again.pending.single.text, first.text);

    // Başarılı gönderimden sonra bekleyen kendiliğinden gider
    fail.first = false;
    replies.addAll(['Soru 3, Çorum, x', 'Soru 1, Adana, x']);
    bodies.clear();
    said.clear();
    await tester.runAsync(() => flow.startCapture(grab));
    expect(bodies.length, 2);
    expect(images(bodies[1]), sentImages, reason: 'saklanan taramanın kendi kareleri gider');
    expect(textOf(bodies[1]), first.text);
    expect(flow.session.pending, isEmpty);
    expect(flow.session.answers.keys.toSet(), {1, 3});
    expect(said.where((x) => x == sayCameraPendingSending).length, 1);
    expect(said.last, sayCameraPendingDone);
    expect(flow.phase, ExamPhase.idle);

    // "Bekleyenleri gönder" komutu
    await tester.runAsync(() => flow.resend());
    expect(said.last, sayNothingPending);
    fail.first = true;
    await tester.runAsync(() => flow.startCapture(grab));
    expect(flow.session.pending.length, 1);
    await tester.runAsync(() => flow.resend());
    expect(flow.session.pending.single.failures, 2);
    expect(said, contains(pendingSending(1)));
    expect(said.last, pendingLeft(1));
    await tester.runAsync(() => flow.resend());
    expect(flow.session.pending.single.failures, 3);
    expect(said, contains(sayCameraPendingParked));
    fail.first = false;
    replies.add('Soru 4, Ağrı, x');
    said.clear();
    await tester.runAsync(() => flow.resend());
    expect(flow.session.pending, isEmpty);
    expect(flow.session.answers.containsKey(4), isTrue);
    expect(said.last, sayCameraPendingDone);
    expect(flow.phase, ExamPhase.idle);

    // Kamera raporunda bekleyen çekim; yeni test bekleyenleri bırakır
    fail.first = true;
    await tester.runAsync(() => flow.startCapture(grab));
    await tester.runAsync(() => flow.report('camera'));
    expect(said.last, contains('1 çekim gönderilmeyi bekliyor.'));
    flow.session.clear();
    expect(flow.session.pending, isEmpty);
    flow.dispose();
  });

  testWidgets('kadraj kontrolü ve tek soru çekiminden önce sesle konumlandırma', (tester) async {
    final replies = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final s = await services(tester, replies, bodies, prefs: const {'examGuidance': true});
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_kadraj'));
    final flow = ExamFlow(s, measure: measure, root: () async => dir);
    final said = <String>[];
    flow.onSay = said.add;
    QuestionSight? view = sight(numbers: {4});
    Future<QuestionSight?> sighter(Uint8List jpeg) async => view;

    // Kadraj kontrolü (eski ViewCheck: yazı okunuyor mu, soru yapısı var mı, bulanık mı)
    await tester.runAsync(() => flow.viewCheck(grab: grab, sighter: sighter));
    expect(said.last, sayViewGood);
    view = sight(cut: 'head_above', looks: true);
    await tester.runAsync(() => flow.viewCheck(grab: grab, sighter: sighter));
    expect(said.last, sayViewGood);
    view = sight(issue: 'no_text', chars: 0);
    await tester.runAsync(() => flow.viewCheck(grab: grab, sighter: sighter));
    expect(said.last, sayViewNoText);
    view = sight();
    await tester.runAsync(() => flow.viewCheck(grab: grab, sighter: sighter));
    expect(said.last, sayViewTextOnly);
    await tester.runAsync(() => flow.viewCheck());
    expect(said.last, sayViewNoFrames);
    await tester.runAsync(() => flow.viewCheck(grab: grab));
    expect(said.last, sayViewNoOcr);
    expect(flow.phase, ExamPhase.idle);

    // Sesle ayar: "konumlandırmayı aç / kapat" ikisini birden değiştirir; kadraj, görüntü yönü, iyileştirme
    await tester.runAsync(() => flow.named('set:guidance:0'));
    expect(s.settings.examGuidance, isFalse);
    expect(s.settings.examSeriesGuidance, isFalse);
    expect(said.last, startsWith('Sesle konumlandırma kapatıldı.'));
    await tester.runAsync(() => flow.named('set:guidance:1'));
    expect(s.settings.examGuidance, isTrue);
    expect(s.settings.examSeriesGuidance, isTrue);
    await tester.runAsync(() => flow.named('set:guidance:1'));
    expect(said.last, 'Sesle konumlandırma zaten açık.');
    await tester.runAsync(() => flow.report('camera'));
    expect(said.last, contains('Sesle konumlandırma açık.'));
    await tester.runAsync(() => flow.named('set:guidance_frame:1'));
    expect(s.settings.examImageOrientation, 'right90');
    expect(said.last, 'Kadraj dikey yapıldı. Görüntü yönü doksan derece sağa.');
    await tester.runAsync(() => flow.named('set:image_orientation:rotate180'));
    expect(said.last, cameraOrientationRefused(true));
    await tester.runAsync(() => flow.named('set:guidance_frame:0'));
    expect(s.settings.examImageOrientation, 'normal');
    await tester.runAsync(() => flow.named('set:enhancement:2'));
    expect(s.settings.examEnhancement, 2);
    expect(said.last, 'Fotoğraf iyileştirme güçlü yapıldı.');
    await tester.runAsync(() => flow.named('set:enhancement:1'));
    await tester.runAsync(() => flow.named('set:series_guidance:0'));
    flow.dispose();

    // Konumlandırma (eski GuidanceEngine): önce yazı sol kenarda kesik ("sola"), sonra ortada: "Çekiyorum", çekim başlar
    var current = pageView(0.0, 0.6);
    final guided = ExamFlow(s, measure: stillMeasure, root: () async => dir, view: (jpeg, o, e) async => current);
    guided.onSay = said.add;
    replies.add('Soru 1, Adana, x');
    said.clear();
    await tester.runAsync(() async {
      final done = guided.startCapture(grab, sighter: sighter);
      for (var i = 0; i < 200 && !said.any((x) => x.endsWith('sola.')); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(said, contains(sayCameraReady));
      expect(said.any((x) => x.endsWith('sola.')), isTrue, reason: '$said');
      expect(said, isNot(contains(captureStarted(3))));
      current = pageView(0.2, 0.8);
      await done;
    });
    expect(said, contains(sayShooting));
    expect(said.indexOf(sayShooting), lessThan(said.indexOf(captureStarted(3))));
    expect(guided.session.answers.containsKey(1), isTrue);

    // Süre dolunca yine de çekilir
    FramingTiming.positionSeconds = 1.5;
    current = pageView(0.0, 1.0);
    replies.add('Soru 2, Bursa, x');
    said.clear();
    await tester.runAsync(() => guided.startCapture(grab, sighter: sighter));
    expect(said, contains(sayShootingForced));
    expect(said, contains(captureStarted(3)));
    FramingTiming.positionSeconds = 30.0;

    // Ayar kapalıyken konumlandırma yapılmaz
    await tester.runAsync(() => s.settings.setExamGuidance(false));
    current = pageView(0.0, 0.6);
    replies.add('Soru 3, Çorum, x');
    said.clear();
    await tester.runAsync(() => guided.startCapture(grab, sighter: sighter));
    expect(said.any((x) => x.endsWith('sola.')), isFalse);
    expect(said, contains(captureStarted(3)));
    guided.dispose();
  });

  testWidgets('kamerayla ortak paragraf: çekilir, sorulur, çekilen ve okunan soruyla birlikte gider; kamera pili raporu', (tester) async {
    final replies = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final s = await services(tester, replies, bodies);
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_paragraf'));
    final flow = ExamFlow(s, measure: measure, root: () async => dir)..menuTimeout = const Duration(milliseconds: 250);
    final said = <String>[];
    flow.onSay = said.add;
    final heard = <(String, Uint8List?, String)>[('dört beş tamam', null, 'word')];
    flow.listener = (cancelled) async => heard.removeAt(0);

    await tester.runAsync(() => flow.startPassageCapture(grab));
    expect(said, contains(passageCaptureStarted(3)));
    expect(said, contains(sayPassageTakenCamera));
    expect(said.last, passageReady([4, 5]));
    expect(flow.session.passageJpegs.length, inInclusiveRange(1, passagePages));
    expect(flow.session.passageText, '');
    expect(flow.session.passageAll, [4, 5]);
    expect(flow.session.hasPassage, isTrue);
    expect(bodies, isEmpty, reason: 'paragraf çekimi yapay zekaya gitmez');
    final lead = flow.session.passageJpegs.length;

    // Oturum kaydı
    final again = ExamSession.decode(flow.session.encode());
    expect(again.passageJpegs, flow.session.passageJpegs);
    expect(again.hasPassage, isTrue);

    // Çekilen soruyla aynı istekte gider
    replies.add('Soru 4, Denizli, x');
    await tester.runAsync(() => flow.startCapture(grab));
    expect(images(bodies.last), greaterThan(lead));
    expect(textOf(bodies.last), endsWith(passagePagesForCapture(lead, [4, 5])));
    expect(((bodies.last['systemInstruction'] as Map)['parts'] as List).first['text'], startsWith(captureSystem));
    expect(flow.session.passageRemaining, [5]);

    // Sesle okunan soruyla birlikte gider
    heard.add(('soru beş hangisi doğrudur cevapla', null, 'word'));
    replies.add('Soru 5, Edirne, y');
    await tester.runAsync(() => flow.startDictation());
    expect(images(bodies.last), lead);
    expect(textOf(bodies.last), contains('Ekteki görüntüler kamerayla çekilen ortak paragraftır (4 ve 5 numaralı sorular için ortaktır'));
    expect(flow.session.hasPassage, isFalse, reason: 'bütün soruları cevaplanınca paragraf bırakılır');

    // "Paragrafı iptal et" ve "soruyu atla"
    heard.addAll([('ortak paragraf bir metin paragrafı iptal et', null, 'cancelled')]);
    await tester.runAsync(() => flow.startDictation());
    expect(said.last, sayPassageCancelled);
    expect(flow.session.hasPassage, isFalse);
    heard.addAll([('ortak paragraf bir metin tamam', null, 'word'), ('paragrafı iptal et', null, 'cancelled')]);
    await tester.runAsync(() => flow.startDictation());
    expect(said.last, sayPassageCancelled, reason: 'numaralar sorulurken iptal');
    expect(flow.session.hasPassage, isFalse);
    heard.addAll([('ortak paragraf bir metin tamam', null, 'word'), ('yedi tamam', null, 'word')]);
    await tester.runAsync(() => flow.startDictation());
    expect(flow.session.passageAll, [7]);
    heard.add(('paragrafı iptal et', null, 'cancelled'));
    final calls = bodies.length;
    await tester.runAsync(() => flow.startDictation());
    expect(said.last, sayStoredPassageCancelled);
    expect(flow.session.hasPassage, isFalse);
    await tester.runAsync(() => flow.cancelPassage());
    expect(said.last, sayNoPassageToCancel);
    heard.add(('soru altı yarım kaldı soruyu atla', null, 'cancelled'));
    await tester.runAsync(() => flow.startDictation());
    expect(said.last, sayQuestionSkipped);
    expect(bodies.length, calls, reason: 'vazgeçilen hiçbir şey yapay zekaya gitmez');

    // Mikrofon yokken paragraf sıradaki soruya uygulanır
    flow.listener = null;
    said.clear();
    await tester.runAsync(() => flow.startPassageCapture(grab));
    expect(said, isNot(contains(sayPassageTakenCamera)));
    expect(flow.session.passageAll, [flow.session.expected]);
    expect(said.last, passageFallback(flow.session.expected));

    // Kamera pili raporu
    await tester.runAsync(() => flow.report('camera_battery'));
    expect(said.last, sayCameraBatteryUnknown);
    Object? level = 1;
    flow.cameraBattery = () => level;
    await tester.runAsync(() => flow.report('camera_battery'));
    expect(said.last, 'Kamera şarjı tahminen yüzde 20 ile 40 arasında.');
    await tester.runAsync(() => flow.report('camera'));
    expect(said.last, endsWith('Son çekimde kamera şarjı tahminen yüzde 20 ile 40 arasında görüldü.'));
    level = 'charging';
    await tester.runAsync(() => flow.report('camera_battery'));
    expect(said.last, 'Kamera şarjda.');
    flow.dispose();
  });

  testWidgets('soru videosu Gemini isteğine girer; sesle video ayarı; deneme çekimi video, PDF ve rapor yazar, hiçbir şey göndermez', (tester) async {
    final replies = <String>['Soru 1, Adana, x'];
    final bodies = <Map<String, dynamic>>[];
    final s = await services(tester, replies, bodies, prefs: const {'examScanSeconds': 10});
    final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('ea_video')))!;
    final encoded = <(int, double, int, int)>[]; // (kare sayısı, kare hızı, bit sınırı, uzun kenar)
    Future<int> encode(
        {List<Uint8List>? frames, List<String>? paths, required double fps, required int maxBitrate, required int maxSide, required String out}) async {
      final n = frames?.length ?? paths!.where((p) => File(p).existsSync()).length;
      encoded.add((n, fps, maxBitrate, maxSide));
      final data = Uint8List.fromList([0, 0, 0, 24, 0x66, 0x74, 0x79, 0x70, ...List.filled(200, 7)]);
      await File(out).writeAsBytes(data);
      return data.length;
    }

    final jpeg = Uint8List.fromList(img.encodeJpg(img.Image(width: 64, height: 48)));
    Future<Uint8List?> grabReal() async {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      return jpeg;
    }

    final flow = ExamFlow(s, measure: measure, root: () async => dir, encodeMp4: encode);
    final said = <String>[];
    flow.onSay = said.add;
    await tester.runAsync(() => flow.startCapture(grabReal));
    expect(encoded.single.$2, 2.0);
    expect(encoded.single.$3, 1500000);
    expect(encoded.single.$4, 1920);
    final parts = ((bodies.last['contents'] as List).first as Map)['parts'] as List;
    final clip = parts.whereType<Map>().where((p) => (p['inlineData'] as Map?)?['mimeType'] == 'video/mp4').toList();
    expect(clip, hasLength(1));
    expect(clip.single['videoMetadata'], {'fps': 2.0});
    expect(parts.indexOf(clip.single), parts.length - 2, reason: 'video görüntülerden sonra, metinden önce');
    expect(textOf(bodies.last), contains('ve aynı sürenin kısa videosu var.'));
    expect(dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.mp4')), isNotEmpty);
    // Son fotoğraf (eski lastShot): küçük resim ve bilgi
    expect(flow.lastShot, isNotNull);
    expect(flow.lastShotId, 1);
    expect(flow.lastShotInfo, contains(' · fotoğraf '));
    expect(flow.lastShotInfo, endsWith(' · video var'));

    // Sesle ayar
    await tester.runAsync(() => flow.named('set:video:0'));
    expect(s.settings.examVideoToGemini, isFalse);
    expect(said.last, "Video Gemini'ye gönderilmeyecek; yalnız fotoğraf gider.");
    await tester.runAsync(() => flow.named('set:video:0'));
    expect(said.last, "Video zaten Gemini'ye gönderilmiyor.");
    replies.add('Soru 2, Bursa, x');
    await tester.runAsync(() => flow.startCapture(grabReal));
    expect(textOf(bodies.last), isNot(contains('videosu')));
    expect(encoded, hasLength(1));
    expect(flow.lastShotId, 2);
    expect(flow.lastShotInfo, isNot(contains('video')));
    await tester.runAsync(() => flow.named('set:video:1'));
    expect(said.last, "Video Gemini'ye de gönderilecek.");
    await tester.runAsync(() => flow.named('set:video_seconds:8'));
    expect(s.settings.examCaptureSeconds, 8);
    expect(said.last, 'Soru videosu sayfa başına 8 saniye yapıldı.');
    await tester.runAsync(() => flow.named('set:video_seconds:20'));
    expect(s.settings.examCaptureSeconds, 15);
    expect(said.last, 'Süre 3 ile 15 saniye arasında olabilir. Soru videosu sayfa başına 15 saniye yapıldı.');
    await tester.runAsync(() => s.settings.setExamCaptureSeconds(3));
    expect(examNamedCommand('videoyu gönderme'), 'set:video:0');
    expect(examNamedCommand('video süresini sekiz saniye yap'), 'set:video_seconds:8');
    expect(examNamedCommand('deneme çekimini başlat'), 'trial');

    // Video kodlanamazsa (0 bayt) yalnız fotoğraf gider
    final plain = ExamFlow(s, measure: measure, root: () async => dir, encodeMp4: (
            {List<Uint8List>? frames, List<String>? paths, required double fps, required int maxBitrate, required int maxSide, required String out}) async =>
        0);
    replies.add('Soru 3, Bursa, x');
    await tester.runAsync(() => plain.startCapture(grabReal));
    expect(textOf(bodies.last), isNot(contains('videosu')));
    plain.dispose();

    // Deneme çekimi: gönderim yok; saniyede sekiz karelik video, PDF ve rapor Deneme klasörüne
    final sent = bodies.length;
    await tester.runAsync(() => flow.startTrial(grabReal, sighter: (j) async => sight(numbers: {1, 2}, chars: 120)));
    expect(bodies.length, sent);
    expect(said, contains(trialIntro(10)));
    expect(said.last, startsWith('Deneme bitti.'));
    expect(said.last, endsWith('Video, PDF ve rapor telefonda kayıt klasöründeki Deneme klasörüne yazıldı.'));
    expect(encoded.last.$2, 8.0);
    expect(encoded.last.$3, 2500000);
    expect(encoded.last.$4, 1280);
    expect(encoded.last.$1, greaterThan(40), reason: 'on saniyede saniyede sekiz kare');
    final files = dir.listSync(recursive: true).whereType<File>().where((f) => f.path.contains('/Deneme/')).toList();
    expect([for (final f in files) f.path.split('/').last]..sort(), ['deneme.mp4', 'deneme.pdf', 'rapor.txt'], reason: 'kareler silinir');
    final report = files.firstWhere((f) => f.path.endsWith('rapor.txt')).readAsStringSync();
    expect(report, startsWith('Deneme çekimi raporu'));
    expect(report, contains('Görülen soru numaraları: 1, 2'));
    expect(report, contains('Video: deneme.mp4'));
    expect(flow.phase, ExamPhase.idle);
    await tester.runAsync(() => flow.startTrial(null));
    expect(said.last, sayTrialNotReady);
    expect(flow.lastShotId, 2, reason: 'deneme çekimi son fotoğrafı değiştirmez');
    // "Son fotoğrafı ana ekranda gösterme": çekimde saklanmaz, eskisi silinir
    await tester.runAsync(() => s.settings.setExamLastShotOff(true));
    replies.add('Soru 4, Ceyhan, x');
    await tester.runAsync(() => flow.startCapture(grabReal));
    expect(flow.lastShot, isNull);
    expect(flow.lastShotInfo, '');
    await tester.runAsync(() => s.settings.setExamLastShotOff(false));
    flow.dispose();
  });

  testWidgets('sesle okuma: numara okunmazsa sorulur, cevaptan sonra sonraki soru istenir, kesintiden sonra akıllı devam, İngilizce dikte',
      (tester) async {
    final replies = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final s = await services(tester, replies, bodies, prefs: const {'examReplayGap': 0});
    final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('ea_sesli_g5')))!;
    final flow = ExamFlow(s, measure: measure, root: () async => dir)..menuTimeout = const Duration(milliseconds: 250);
    final said = <String>[];
    flow.onSay = said.add;
    final heard = <(String, Uint8List?, String)>[];
    flow.listener = (cancelled) async => heard.isEmpty ? ('', null, 'nospeech') : heard.removeAt(0);
    Uint8List wav(double seconds) => wavFromPcm(Uint8List((16000 * seconds).round() * 2));

    // Numara okunmadı: sorulur, söylenen numara başa yazılır; "cevaptan sonra sonraki soru" kapalı
    await tester.runAsync(() => s.settings.setExamAskNextQuestion(false));
    heard.addAll([('hangisi doğrudur cevapla', null, 'word'), ('on yedi', null, 'word')]);
    replies.add('Soru 17, Adana, x');
    await tester.runAsync(() => flow.startDictation());
    expect(said, contains(sayAskNumber));
    expect(textOf(bodies.last), contains('Soru 17. hangisi doğrudur'));
    // Anlaşılmazsa ikinci kez; "sıradaki" = beklenen numara
    heard.addAll([('hangisi doğrudur cevapla', null, 'word'), ('bilmem', null, 'word'), ('sıradaki', null, 'word')]);
    replies.add('Soru 18, Adana, x');
    await tester.runAsync(() => flow.startDictation());
    expect(said, contains(sayAskNumberAgain));
    expect(textOf(bodies.last), contains('Soru 18. hangisi doğrudur'));
    // Üç kez alınamazsa numarasız gider
    heard.addAll([('hangisi doğrudur cevapla', null, 'word'), ('a', null, 'word'), ('b', null, 'word'), ('c', null, 'word')]);
    replies.add('Soru 19, Adana, x');
    await tester.runAsync(() => flow.startDictation());
    expect(said, contains(reask(sayAskNumberAgain, 3)));
    expect(textOf(bodies.last), contains('Okunan soru (dikte çıktısı):\nhangisi doğrudur'));
    // Ayar kapalıyken sorulmaz
    await tester.runAsync(() => s.settings.setExamAskMissingNumber(false));
    said.clear();
    heard.add(('hangisi doğrudur cevapla', null, 'word'));
    replies.add('Soru 20, Adana, x');
    await tester.runAsync(() => flow.startDictation());
    expect(said, isNot(contains(sayAskNumber)));
    await tester.runAsync(() => s.settings.setExamAskMissingNumber(true));

    // Cevaptan sonra sonraki soru: "Lütfen sonraki soruyu okuyun" denir ve dinlenir; sessizlikte biter
    await tester.runAsync(() => s.settings.setExamAskNextQuestion(true));
    said.clear();
    final sent = bodies.length;
    heard.addAll([('soru yirmi bir hangisi cevapla', null, 'word'), ('soru yirmi iki hangisi cevapla', null, 'word')]);
    replies.addAll(['Soru 21, Adana, x', 'Soru 22, Bursa, y']);
    await tester.runAsync(() => flow.startDictation());
    expect(bodies.length, sent + 2);
    expect(said.where((t) => t == sayNextQuestion), hasLength(2));
    expect(said.last, sayNoQuestionHeard);
    await tester.runAsync(() => s.settings.setExamAskNextQuestion(false));

    // Kesintiden sonra akıllı devam: en son okunan cümle söylenir, metinler ve ses kayıtları birleşir
    said.clear();
    heard.addAll([("soru üç aşağıdakilerden hangisi. Türkiye'nin başkenti olan şehir", wav(1), 'interrupted'), ('neresidir cevapla', wav(1), 'word')]);
    replies.add('Soru 3, Ankara, x');
    await tester.runAsync(() => flow.startDictation());
    expect(said, contains(continuePartial(passage: false, number: 3, sentence: "Türkiye'nin başkenti olan şehir")));
    expect(textOf(bodies.last), contains("aşağıdakilerden hangisi. Türkiye'nin başkenti olan şehir neresidir"));
    final audio = ((bodies.last['contents'] as List).first as Map)['parts'] as List;
    final wavPart = audio.whereType<Map>().where((p) => (p['inlineData'] as Map?)?['mimeType'] == 'audio/wav').toList();
    expect(wavPart, hasLength(1));
    expect(base64Decode((wavPart.single['inlineData'] as Map)['data'] as String).length, wav(2).length);

    // İngilizce dikte: tanıyıcının İngilizce metni de gider; ayar kapalıyken gitmez
    flow.englishOf = (w) async => 'question one which one is correct';
    heard.add(('soru bir which one is correct cevapla', wav(1), 'word'));
    replies.add('Soru 1, Adana, x');
    await tester.runAsync(() => flow.startDictation());
    expect(textOf(bodies.last), endsWith('Aynı sesin İngilizce tanıyıcıdan geçmiş hâli (İngilizce cümleleri Türkçe metinden daha doğru yazmış '
        'olabilir; Türkçe cümleleri bozuk yazar):\nquestion one which one is correct'));
    await tester.runAsync(() => s.settings.setExamEnglishDictation(false));
    heard.add(('soru iki which one is correct cevapla', wav(1), 'word'));
    replies.add('Soru 2, Adana, x');
    await tester.runAsync(() => flow.startDictation());
    expect(textOf(bodies.last), isNot(contains('İngilizce')));
    flow.dispose();
  });
}
