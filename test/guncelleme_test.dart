import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/core/tar_extract.dart';
import 'package:egitim_asistani/core/user_data.dart';
import 'package:egitim_asistani/core/voice_commands.dart';
import 'package:egitim_asistani/rag/answerer.dart';
import 'package:egitim_asistani/rag/passages.dart';
import 'package:egitim_asistani/rag/scan_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sesli komutlar tanınır; sorular komut sayılmaz', () {
    expect(parseCommand('Ayarları aç')?.action, CommandAction.openSettings);
    expect(parseCommand('hata defterini göster')?.action, CommandAction.openMistakes);
    expect(parseCommand('kamerayı aç')?.action, CommandAction.openScan);
    expect(parseCommand('sorulara bak')?.action, CommandAction.openScan);
    expect(parseCommand('çekim bitti')?.action, CommandAction.finishScan);
    expect(parseCommand('soruları cevaplamaya başla')?.action, CommandAction.finishScan);
    expect(parseCommand('hızlı çözümü kapat')?.action, CommandAction.setFull);
    expect(parseCommand('derin düşünmeyi aç')?.action, CommandAction.deepOn);
    expect(parseCommand('daha yavaş oku')?.action, CommandAction.speakSlower);
    expect(parseCommand('tekrar söyle')?.action, CommandAction.repeat);
    expect(parseCommand('Ayarlar nedir?'), isNull);
    expect(parseCommand('Fotosentez nedir'), isNull);
    expect(parseCommand('Galip\'in şiirlerinden örnekler ver'), isNull);
  });

  test('okuma parçası saklanır ve parçaya dayanan soruya eklenir', () {
    final store = PassageStore();
    final passage = List.filled(60, 'kelime').join(' ');
    store.add('31-34. soruları aşağıdaki parçaya göre cevaplayınız.\n$passage');
    expect(store.items.single.from, 31);
    expect(store.items.single.to, 34);
    final q = '32. Bu parçada asıl anlatılmak istenen nedir?\nA) a\nB) b\nC) c\nD) d\nE) e';
    expect(store.attach(q), startsWith('kelime'));
    expect(store.attach('Fotosentez nedir?'), 'Fotosentez nedir?');
    expect(needsPassage('According to the passage, the author'), isTrue);
  });

  test('içindekiler satırı cevap kaynağı sayılmaz', () {
    expect(Answerer.isTocLike("99 Şeyh Galib'in şiirlerinden örnekler", ''), isTrue);
    expect(Answerer.isTocLike('Giriş ........ 1\nDivan şiiri ........ 12\nŞeyh Galib ........ 99', ''), isTrue);
    expect(Answerer.isTocLike('Şeyh Galib, Hüsn ü Aşk mesnevisiyle tanınan divan şairidir. Şiirlerinde ince hayaller vardır.', ''), isFalse);
  });

  test('çözülen soru hatırlanır; aynı soru toplu taramaya iki kez girmez', () {
    final s = ScanSession();
    const q = '12. Bir sayının üç katının beş fazlası yirmi ise bu sayı kaçtır?\nA) 3\nB) 4\nC) 5\nD) 6\nE) 7';
    expect(s.add(q, 12), isTrue);
    expect(s.add('$q ', 12), isFalse);
    s.markAnswered(q, 'Cevap: C) 5');
    expect(s.answerFor(q), 'Cevap: C) 5');
  });

  test('yedek dosyası (tar) yazılır ve geri açılır', () {
    final tmp = Directory.systemTemp.createTempSync('yedek');
    final tar = File('${tmp.path}/y.tar')
      ..writeAsBytesSync(writeTar({'a.txt': utf8.encode('merhaba'), 'b.json': utf8.encode('{"x":1}')}));
    final out = Directory('${tmp.path}/out')..createSync();
    extractTarFiles([tar.path], out.path);
    expect(File('${out.path}/a.txt').readAsStringSync(), 'merhaba');
    expect(File('${out.path}/b.json').readAsStringSync(), '{"x":1}');
  });
}
