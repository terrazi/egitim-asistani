import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/edition.dart';
import 'ask_screen.dart';
import 'concepts_screen.dart';
import 'egitim_home.dart';
import 'exam_screen.dart';
import 'home_screen.dart';
import 'learn_screen.dart';
import 'settings_screen.dart';
import 'shell_nav.dart';

/// "Eğitim Asistanım"ın iki ayrı modülü. Tam sürümde ana ekrandan (ModuleHome) seçilir.
enum ShellMode { sinav, egitim }

/// Bir modülün içi, eski iPhone "Sesli Kontrol" düzeninde: alt menü yok; modülün tek ana ekranı vardır, sağ üstte "Ayarlar".
/// Öteki ekranlar ana ekrandaki satırlardan açılır, sol üstteki geri tuşu (ya da telefonun geri hareketi) ana ekrana döndürür.
/// Ekranlar arasında geçince açık sohbet ve okuma korunur (IndexedStack); bir ekran ilk açılışında kurulur.
///  - Sınav : Sınav (ana ekran: Sesli Kontrol) · Soru Çöz · Ayarlar
///  - Eğitim: Eğitim (ana ekran: liste) · Öğrenme · Kitaplarım · Bilgi Bankası · Ayarlar
///  - Yalnız Eğitim sürümü: Eğitim (ana ekran) · Asistan · Öğrenme · Kitaplarım · Bilgi Bankası · Ayarlar
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.services, this.mode = ShellMode.egitim, this.initialIndex = 0});
  final AppServices services;
  final ShellMode mode;

  /// Açılışta gösterilecek ekranın sırası (0: ana ekran).
  final int initialIndex;

  /// Görünen ekranın kimliği (sinav / ask / egitim / learn / kitaplar / kavram / ayarlar).
  /// Ekranlar kendi kimliği görününce kendini tazeler.
  static final ValueNotifier<String> active = ValueNotifier<String>('');

  /// Şu an açık olan Sınav modülü sayısı (zamanlayıcı, Sınav zaten açıksa yeniden açmaz).
  static int openExams = 0;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _Section {
  const _Section(this.id, this.icon, this.label, this.subtitle, this.build);
  final String id;
  final IconData icon;
  final String label;
  final String subtitle;
  final Widget Function() build;
}

class _MainShellState extends State<MainShell> {
  late final List<_Section> _sections = _build();
  late final List<Widget?> _built = List<Widget?>.filled(_sections.length, null);
  late int _index = widget.initialIndex.clamp(0, _sections.length - 1).toInt();
  late final List<ShellLink> _links = [
    for (final t in _sections.skip(1))
      if (t.id != 'ayarlar') ShellLink(t.id, t.label, t.icon, t.subtitle),
  ];

  bool get _exam => kSinav && (widget.mode == ShellMode.sinav || !kEgitim);

  List<_Section> _build() {
    final s = widget.services;
    final settings = _Section('ayarlar', Icons.tune_outlined, 'Ayarlar', '', () => SettingsScreen(services: s));
    // Sürüm (lib/core/edition.dart): yalnız Eğitim sürümünde Sınav ekranı derlemeye hiç girmez, yalnız Sınav sürümünde Eğitim
    // ekranları girmez (koşullar sabit).
    if (_exam) {
      return [
        _Section('sinav', Icons.document_scanner_outlined, 'Sınav', '', () => ExamScreen(services: s)),
        _Section('ask', Icons.fact_check_outlined, 'Soru Çöz', 'Soruyu yaz, söyle ya da fotoğrafını çek; yapay zeka çözsün',
            () => AskScreen(services: s)),
        settings,
      ];
    }
    if (kEgitim && !kSinav) {
      // Yalnız Eğitim sürümü: eski Eğitim Asistanı'nın bölümleri (Asistan, Kitaplarım, Bilgi Bankası) ve Öğrenme
      return [
        _Section('egitim', Icons.school_outlined, 'Eğitim', '', () => EgitimHome(services: s)),
        _Section('ask', Icons.forum_outlined, 'Asistan', 'Soru sor; kitaplarından ve yapay zekadan cevap al', () => AskScreen(services: s)),
        _Section('learn', Icons.school_outlined, 'Öğrenme', 'Yapay zeka sana soru sorsun, yanlışını açıklasın',
            () => LearnScreen(services: s)),
        _Section('kitaplar', Icons.library_books_outlined, 'Kitaplarım', 'Kitap ve notlarını ekle, oku',
            () => HomeScreen(services: s, onOpenAssistant: () => _open('ask'))),
        _Section('kavram', Icons.psychology_outlined, 'Bilgi Bankası', 'Öğrettiğin bilgiler', () => ConceptsScreen(services: s)),
        settings,
      ];
    }
    if (kEgitim) {
      return [
        _Section('egitim', Icons.school_outlined, 'Eğitim', '', () => EgitimHome(services: s)),
        _Section('learn', Icons.school_outlined, 'Öğrenme', 'Yapay zeka sana soru sorsun, yanlışını açıklasın',
            () => LearnScreen(services: s)),
        _Section('kitaplar', Icons.library_books_outlined, 'Kitaplarım', 'Kitap ve notlarını ekle, oku',
            () => HomeScreen(services: s, onOpenAssistant: _openExam)),
        _Section('kavram', Icons.psychology_outlined, 'Bilgi Bankası', 'Öğrettiğin bilgiler', () => ConceptsScreen(services: s)),
        settings,
      ];
    }
    return [settings];
  }

  @override
  void initState() {
    super.initState();
    MainShell.active.value = _sections[_index].id;
    if (widget.mode == ShellMode.sinav && _exam) MainShell.openExams++;
    _stack.add(this);
    _syncContext();
  }

  @override
  void dispose() {
    if (widget.mode == ShellMode.sinav && _exam && MainShell.openExams > 0) MainShell.openExams--;
    _stack.remove(this);
    _syncContext();
    super.dispose();
  }

  /// Açık bölümler (üst üste açılabilir: Eğitim'den "asistana sor" Sınav'ı açar). En üstteki hangi bölümse
  /// sesin "yalnız kulaklık" kuralı onun ayarından okunur.
  static final List<_MainShellState> _stack = [];

  void _syncContext() {
    widget.services.examContext = _stack.isNotEmpty && _stack.last._exam;
  }

  /// Eğitim modülünden "asistana sor": Sınav modülü (Soru Çöz) açılır (tam sürüm; yalnız Eğitim sürümünde Asistan ekranı açılır).
  void _openExam() {
    if (!kSinav) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MainShell(services: widget.services, mode: ShellMode.sinav, initialIndex: 1)),
    );
  }

  void _open(String id) {
    final i = _sections.indexWhere((t) => t.id == id);
    if (i < 0) return;
    setState(() => _index = i);
    MainShell.active.value = _sections[i].id;
  }

  void _back() => _open(_sections.first.id);

  @override
  Widget build(BuildContext context) {
    final current = _sections[_index].id;
    _built[_index] ??= _sections[_index].build();
    return PopScope(
      // Ana ekran dışındayken telefonun geri hareketi ana ekrana döndürür
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: ShellNav(
        current: current,
        mainId: _sections.first.id,
        links: _links,
        open: _open,
        back: _back,
        child: IndexedStack(
          index: _index,
          children: [for (final w in _built) w ?? const SizedBox.shrink()],
        ),
      ),
    );
  }
}
