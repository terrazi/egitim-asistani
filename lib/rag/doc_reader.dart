import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart' show ZipDecoder;

import '../core/turkish_text.dart';
import 'chunker.dart';

/// Word (.docx) ve düz metin (.txt) dosyalarını "sayfa" metinlerine çevirir.
/// Saf Dart'tır; `Isolate.run` içinde çağrılır (arayüz donmaz).
///
/// Word dosyasında gerçek sayfa bilgisi yoktur; Word'ün kaydettiği sayfa
/// sonu işaretleri kullanılır, yoksa yaklaşık 450 kelime bir sayfa sayılır.

List<PageText> readDocxPages(String path) {
  final bytes = File(path).readAsBytesSync();
  final archive = ZipDecoder().decodeBytes(bytes);
  final doc = archive.findFile('word/document.xml');
  if (doc == null) {
    throw const FormatException('Bu dosya geçerli bir Word (.docx) belgesi değil. Eski .doc biçimindeyse Word\'de .docx olarak kaydet.');
  }
  return docxXmlToPages(utf8.decode(doc.content, allowMalformed: true));
}

final RegExp _paragraph = RegExp(r'<w:p(?:\s[^>]*)?>.*?</w:p>', dotAll: true);
final RegExp _runPart = RegExp(r'<w:t(?:\s[^>]*)?>(.*?)</w:t>|<w:tab/>|<w:br(?:\s[^>]*)?/>|<w:cr/>', dotAll: true);
final RegExp _headingStyle = RegExp(r'<w:pStyle w:val="(?:Heading|Title|Baslik|Başlık|KonuBa)', caseSensitive: false);
final RegExp _pageBreak = RegExp(r'<w:br [^>]*w:type="page"|<w:lastRenderedPageBreak');

List<PageText> docxXmlToPages(String xml, {int wordsPerPage = 450}) {
  final pages = <PageText>[];
  final lines = <String>[];
  var page = 1;
  var words = 0;

  void flush() {
    if (lines.isEmpty) return;
    pages.add(PageText(page, lines.join('\n')));
    lines.clear();
    words = 0;
    page++;
  }

  for (final m in _paragraph.allMatches(xml)) {
    final p = m.group(0)!;
    if (_pageBreak.hasMatch(p) && lines.isNotEmpty) flush();
    final buf = StringBuffer();
    for (final r in _runPart.allMatches(p)) {
      final t = r.group(1);
      buf.write(t == null ? ' ' : decodeXmlEntities(t));
    }
    final text = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) continue;
    final isHeading = _headingStyle.hasMatch(p) && text.length <= 90;
    // Başlıklar büyük harfe çevrilir; parçalayıcı onları başlık olarak tanır.
    lines.add(isHeading ? trUpper(text) : text);
    words += text.split(' ').length;
    if (words >= wordsPerPage) flush();
  }
  flush();
  return pages;
}

String decodeXmlEntities(String s) => s.replaceAllMapped(
      RegExp(r'&(#x[0-9a-fA-F]+|#\d+|amp|lt|gt|quot|apos);'),
      (m) {
        final e = m.group(1)!;
        switch (e) {
          case 'amp':
            return '&';
          case 'lt':
            return '<';
          case 'gt':
            return '>';
          case 'quot':
            return '"';
          case 'apos':
            return "'";
        }
        final code = e.startsWith('#x') ? int.parse(e.substring(2), radix: 16) : int.parse(e.substring(1));
        return String.fromCharCode(code);
      },
    );

/// Düz metin dosyası: UTF-8, değilse Türkçe Windows (1254) kodlaması.
List<PageText> readTextPages(String path, {int wordsPerPage = 450}) {
  final text = decodeTurkishText(File(path).readAsBytesSync());
  return textToPages(text, wordsPerPage: wordsPerPage);
}

List<PageText> textToPages(String text, {int wordsPerPage = 450}) {
  final pages = <PageText>[];
  final lines = <String>[];
  var page = 1;
  var words = 0;
  for (final raw in text.replaceAll('\r\n', '\n').split('\n')) {
    final line = raw.trimRight();
    if (line.contains('\f')) {
      // Sayfa sonu karakteri
      if (lines.isNotEmpty) {
        pages.add(PageText(page++, lines.join('\n')));
        lines.clear();
        words = 0;
      }
      continue;
    }
    lines.add(line);
    words += line.split(' ').where((w) => w.isNotEmpty).length;
    if (words >= wordsPerPage && line.trim().isEmpty) {
      pages.add(PageText(page++, lines.join('\n')));
      lines.clear();
      words = 0;
    }
  }
  if (lines.any((l) => l.trim().isNotEmpty)) pages.add(PageText(page, lines.join('\n')));
  return pages;
}

String decodeTurkishText(List<int> bytes) {
  var start = 0;
  if (bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) start = 3; // BOM
  final body = bytes.sublist(start);
  try {
    return utf8.decode(body);
  } on FormatException {
    const cp1254 = {0xD0: 'Ğ', 0xF0: 'ğ', 0xDD: 'İ', 0xFD: 'ı', 0xDE: 'Ş', 0xFE: 'ş'};
    final buf = StringBuffer();
    for (final b in body) {
      buf.write(cp1254[b] ?? String.fromCharCode(b));
    }
    return buf.toString();
  }
}
