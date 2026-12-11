import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/edition.dart';
import 'app_guard.dart';
import 'shell_nav.dart';

/// Eğitim bölümünün ana ekranı (eski iPhone Sesli Kontrol düzeninde): bölümün ekranları gruplu liste satırları hâlinde
/// (Asistan, Öğrenme, Kitaplarım, Bilgi Bankası); sağ üstte "Ayarlar". Tek bölümlü sürümde koruma düğmeleri de buradadır.
class EgitimHome extends StatelessWidget {
  const EgitimHome({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: ShellNav.leadingOf(context),
        title: const Text('Eğitim'),
        actions: ShellNav.actionsOf(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          ModelPackNotice(services: services),
          const ShellLinks(header: 'Eğitim'),
          if (kSingleModule) GuardGroup(services: services),
        ],
      ),
    );
  }
}

/// "Ekranı kilitle" ve "Programı kapat" (tek bölümlü sürümün ana ekranında; tam sürümde bölüm seçimi ekranında).
class GuardGroup extends StatelessWidget {
  const GuardGroup({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) => IosGroup(
        header: 'Koruma',
        children: [
          IosRow(key: const Key('b-lock'), title: 'Ekranı kilitle', icon: Icons.lock_outline, chevron: false, onTap: AppGuard.lock),
          IosRow(
            key: const Key('b-quit'),
            title: 'Programı kapat',
            icon: Icons.power_settings_new,
            chevron: false,
            destructive: true,
            onTap: () => AppGuard.closeApp(services),
          ),
        ],
      );
}

/// Model paketi kurulu değilse kırmızı uyarı kutusu (Sesli Kontrol'ün ana ekranındaki uyarı kutusu gibi) ve kurma yolu.
class ModelPackNotice extends StatelessWidget {
  const ModelPackNotice({super.key, required this.services, this.onOpenSettings});
  final AppServices services;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    if (services.models != null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final nav = ShellNav.maybeOf(context);
    final open = onOpenSettings ?? (nav == null ? null : () => nav.open('ayarlar'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: theme.colorScheme.errorContainer, borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Model paketi kurulu değil',
                style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onErrorContainer)),
            const SizedBox(height: 4),
            Text(
              'Sesli soru, sesli okuma ve telefondaki (internetsiz) yapay zeka bu paketle gelir; paket kurulana kadar bunlar '
              'çalışmaz. Paket dosyasını telefona indir, sonra Ayarlar > Model paketi bölümünden kur.',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onErrorContainer),
            ),
            if (open != null) ...[
              const SizedBox(height: 8),
              FilledButton(onPressed: open, child: const Text('Model paketini kur (Ayarlar)')),
            ],
          ],
        ),
      ),
    );
  }
}
