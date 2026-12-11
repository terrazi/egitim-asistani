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

/// "Ekranı kilitle" ve "Programı kapat" (tek bölümlü sürümün ana ekranında; tam sürümde bölüm seçimi ekranında): eski Sesli
/// Kontrol'deki gibi yuvarlak düğmeler. Kilit hemen kilitler (açmak için kilit ekranındaki yuvarlak düğmeye 3 sn basılı tutulur);
/// "Programı kapat" yuvarlak kırmızı düğmeyi açar, ona 3 saniye basılı tutulunca (halka dolar, geri sayılır) program kapanır.
class GuardGroup extends StatelessWidget {
  const GuardGroup({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final red = theme.colorScheme.error;
    final blue = theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 18),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _RoundAction(
            key: const Key('b-lock'),
            icon: Icons.lock,
            label: 'Ekranı kilitle',
            color: Colors.white,
            fill: blue,
            onTap: AppGuard.lock,
          ),
          _RoundAction(
            key: const Key('b-quit'),
            icon: Icons.power_settings_new,
            label: 'Programı kapat',
            color: red,
            fill: red.withValues(alpha: 0.12),
            ring: red.withValues(alpha: 0.35),
            labelColor: red,
            onTap: () => AppGuard.confirmClose(context, services),
          ),
        ],
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.fill,
    required this.onTap,
    this.ring,
    this.labelColor,
  });
  final IconData icon;
  final String label;
  final Color color;
  final Color fill;
  final Color? ring;
  final Color? labelColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: ring == null ? null : Border.all(color: ring!, width: 5),
              ),
              child: Icon(icon, size: 30, color: color),
            ),
            const SizedBox(height: 8),
            Text(label, style: theme.textTheme.titleSmall?.copyWith(color: labelColor ?? theme.colorScheme.primary)),
          ]),
        ),
      ),
    );
  }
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
