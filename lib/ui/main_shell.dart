import 'package:flutter/material.dart';

import '../app_services.dart';
import 'ask_screen.dart';
import 'concepts_screen.dart';
import 'home_screen.dart';
import 'learn_screen.dart';
import 'settings_screen.dart';

/// Ana yapı: alt menüden dört bölüm. Bölümler arasında geçince açık sohbet
/// ve okuma korunur (IndexedStack).
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.services, this.initialIndex = 0});
  final AppServices services;
  final int initialIndex;

  /// Bölüm değişince artar; bölümler kendini tazeler.
  static final ValueNotifier<int> tab = ValueNotifier<int>(0);

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialIndex;

  @override
  void initState() {
    super.initState();
    MainShell.tab.value = _index;
  }

  void _select(int i) {
    setState(() => _index = i);
    MainShell.tab.value = i;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.services;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          AskScreen(services: s),
          LearnScreen(services: s),
          HomeScreen(services: s, onOpenAssistant: () => _select(0)),
          ConceptsScreen(services: s),
          SettingsScreen(services: s),
        ],
      ),
      // Klavye açıkken alt menü gizlenir (yazı alanı daralmasın).
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'Asistan'),
          NavigationDestination(icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school), label: 'Öğrenme'),
          NavigationDestination(
            icon: Icon(Icons.library_books_outlined),
            selectedIcon: Icon(Icons.library_books),
            label: 'Kitaplarım',
          ),
          NavigationDestination(
            icon: Icon(Icons.psychology_outlined),
            selectedIcon: Icon(Icons.psychology),
            label: 'Bilgi Bankası',
          ),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Ayarlar'),
        ],
      ),
    );
  }
}
