import 'package:flutter/material.dart';

import '../app_services.dart';
import 'main_shell.dart';
import 'settings_screen.dart';

/// "Eğitim Asistanım" ana ekranı: kullanıcı iki modülden birini seçer.
///  - Sınav: soruyu kameradan, sesle ya da yazıyla ver; yapay zeka çözsün.
///  - Eğitim: yapay zeka sana soru sorar, açıklar; kitapların ve bilgi bankan.
/// Eğitim modülü YALNIZ buradan, elle açılır. Zamanlayıcı ([startIn]) yalnız
/// Sınav modülünü doğrudan açabilir.
class ModuleHome extends StatefulWidget {
  const ModuleHome({super.key, required this.services, this.startIn, this.openSettings = false});
  final AppServices services;

  /// Dolu ise ekran açılır açılmaz o modüle girilir (zamanlayıcı: yalnız Sınav).
  final ShellMode? startIn;

  /// İlk kurulumdan sonra Ayarlar açılsın mı (ör. kurulmayı bekleyen kütüphane paketi).
  final bool openSettings;

  @override
  State<ModuleHome> createState() => _ModuleHomeState();
}

class _ModuleHomeState extends State<ModuleHome> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Güvenlik: otomatik açılış yalnız Sınav içindir; Eğitim hiçbir zaman kendiliğinden açılmaz.
      if (widget.startIn == ShellMode.sinav) {
        _open(ShellMode.sinav);
      } else if (widget.openSettings) {
        _openSettings();
      }
    });
  }

  void _open(ShellMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MainShell(services: widget.services, mode: mode)),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SettingsScreen(services: widget.services)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(tooltip: 'Ayarlar', icon: const Icon(Icons.settings_outlined), onPressed: _openSettings),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.school, size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: 12),
                  Text('Eğitim Asistanım', textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text('Hangi bölüme girmek istersin?', textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 28),
                  _ModuleCard(
                    icon: Icons.fact_check_outlined,
                    title: 'Sınav',
                    subtitle: 'Soruyu kameradan okut, söyle ya da yaz; yapay zeka çözsün ve cevabı okusun.',
                    background: theme.colorScheme.primaryContainer,
                    foreground: theme.colorScheme.onPrimaryContainer,
                    onTap: () => _open(ShellMode.sinav),
                  ),
                  const SizedBox(height: 16),
                  _ModuleCard(
                    icon: Icons.school_outlined,
                    title: 'Eğitim',
                    subtitle: 'Yapay zeka sana soru sorsun, yanlışını açıklasın; kitaplarını ve bilgi bankanı çalış.',
                    background: theme.colorScheme.tertiaryContainer,
                    foreground: theme.colorScheme.onTertiaryContainer,
                    onTap: () => _open(ShellMode.egitim),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.background,
    required this.foreground,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(icon, size: 44, color: foreground),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.headlineSmall?.copyWith(color: foreground)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: foreground)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: foreground),
            ],
          ),
        ),
      ),
    );
  }
}
