import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/edition.dart';
import 'app_theme.dart';
import 'ask_screen.dart';
import 'concepts_screen.dart';
import 'exam_screen.dart';
import 'home_screen.dart';
import 'learn_screen.dart';
import 'settings_screen.dart';

/// "Eğitim Asistanım"ın iki ayrı modülü. Ana ekrandan (ModuleHome) seçilir.
enum ShellMode { sinav, egitim }

/// Bir modülün içi: alt menüden o modülün bölümleri. Bölümler arasında geçince
/// açık sohbet ve okuma korunur (IndexedStack). Son düğme ("Ana ekran") bölüm
/// seçimine döner. Her bölüm kendi rengiyle görünür (Sınav mavi, Eğitim yeşil).
///  - Sınav : Sınav (seri tarama) · Soru Çöz · Ayarlar
///  - Eğitim: Öğrenme · Kitaplarım · Bilgi Bankası · Ayarlar
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.services, this.mode = ShellMode.egitim, this.initialIndex = 0});
  final AppServices services;
  final ShellMode mode;
  final int initialIndex;

  /// Görünen bölümün kimliği (ask / learn / kitaplar / kavram / ayarlar).
  /// Bölümler kendi kimliği görününce kendini tazeler.
  static final ValueNotifier<String> active = ValueNotifier<String>('');

  /// Şu an açık olan Sınav modülü sayısı (zamanlayıcı, Sınav zaten açıksa yeniden açmaz).
  static int openExams = 0;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _Section {
  const _Section(this.id, this.icon, this.selectedIcon, this.label, this.child);
  final String id;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final Widget child;
}

class _MainShellState extends State<MainShell> {
  late final List<_Section> _sections = _build();
  late int _index = widget.initialIndex.clamp(0, _sections.length - 1).toInt();

  List<_Section> _build() {
    final s = widget.services;
    final settings = _Section('ayarlar', Icons.tune_outlined, Icons.tune, 'Ayarlar', SettingsScreen(services: s));
    // Sürüm (lib/core/edition.dart): yalnız Eğitim sürümünde Sınav ekranı derlemeye hiç girmez, yalnız Sınav sürümünde Eğitim
    // ekranları girmez (koşullar sabit).
    if (kSinav && (widget.mode == ShellMode.sinav || !kEgitim)) {
      return [
        _Section('sinav', Icons.document_scanner_outlined, Icons.document_scanner, 'Sınav', ExamScreen(services: s)),
        _Section('ask', Icons.fact_check_outlined, Icons.fact_check, 'Soru Çöz', AskScreen(services: s)),
        settings,
      ];
    }
    if (kEgitim && !kSinav) {
      // Yalnız Eğitim sürümü: eski Eğitim Asistanı'nın düzeni (Asistan, Kitaplarım, Bilgi Bankası) ve Öğrenme
      return [
        _Section('ask', Icons.forum_outlined, Icons.forum, 'Asistan', AskScreen(services: s)),
        _Section('learn', Icons.school_outlined, Icons.school, 'Öğrenme', LearnScreen(services: s)),
        _Section(
          'kitaplar',
          Icons.library_books_outlined,
          Icons.library_books,
          'Kitaplarım',
          HomeScreen(services: s, onOpenAssistant: () => _select(0)),
        ),
        _Section('kavram', Icons.psychology_outlined, Icons.psychology, 'Bilgi Bankası', ConceptsScreen(services: s)),
        settings,
      ];
    }
    if (kEgitim) {
      return [
        _Section('learn', Icons.school_outlined, Icons.school, 'Öğrenme', LearnScreen(services: s)),
        _Section(
          'kitaplar',
          Icons.library_books_outlined,
          Icons.library_books,
          'Kitaplarım',
          HomeScreen(services: s, onOpenAssistant: _openExam),
        ),
        _Section('kavram', Icons.psychology_outlined, Icons.psychology, 'Bilgi Bankası', ConceptsScreen(services: s)),
        settings,
      ];
    }
    return [settings];
  }

  @override
  void initState() {
    super.initState();
    MainShell.active.value = _sections[_index].id;
    if (kSinav && widget.mode == ShellMode.sinav) MainShell.openExams++;
  }

  @override
  void dispose() {
    if (widget.mode == ShellMode.sinav && MainShell.openExams > 0) MainShell.openExams--;
    super.dispose();
  }

  /// Eğitim modülünden "asistana sor": Sınav modülü (Soru Çöz) açılır (tam sürüm; yalnız Eğitim sürümünde Asistan sekmesi açılır).
  void _openExam() {
    if (!kSinav) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MainShell(services: widget.services, mode: ShellMode.sinav)),
    );
  }

  void _select(int i) {
    if (i >= _sections.length) {
      // "Ana ekran": bölüm seçimine dön.
      Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }
    setState(() => _index = i);
    MainShell.active.value = _sections[i].id;
  }

  @override
  Widget build(BuildContext context) {
    final color = kSinav && (widget.mode == ShellMode.sinav || !kEgitim) ? AppTheme.sinav : AppTheme.egitim;
    return Theme(
      data: AppTheme.module(Theme.of(context).brightness, color),
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [for (final t in _sections) t.child],
        ),
        // Klavye açıkken alt menü gizlenir (yazı alanı daralmasın).
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _select,
                destinations: [
                  for (final t in _sections)
                    NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.selectedIcon), label: t.label),
                  const NavigationDestination(icon: Icon(Icons.grid_view_outlined), label: 'Ana ekran'),
                ],
              ),
      ),
    );
  }
}
