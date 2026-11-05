import 'package:flutter/material.dart';

/// Başlıklı bölüm kartı (Ayarlar vb.).
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.icon, required this.title, this.subtitle, required this.children});
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              IconBadge(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    if (subtitle != null)
                      Text(subtitle!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Renkli yuvarlak zemin üzerinde simge.
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, this.size = 40});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, size: size * 0.55, color: scheme.onPrimaryContainer),
    );
  }
}

/// Boş ekranlarda yol gösteren açıklama.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action});
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconBadge(icon: icon, size: 72),
              const SizedBox(height: 20),
              Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              if (action != null) ...[const SizedBox(height: 24), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Üstte gösterilen bilgi şeridi (model eksik, yeniden dizinleme vb.).
class InfoStrip extends StatelessWidget {
  const InfoStrip({super.key, required this.icon, required this.text, this.action, this.onClose});
  final IconData icon;
  final String text;
  final Widget? action;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: scheme.onSecondaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: TextStyle(color: scheme.onSecondaryContainer)),
                if (action != null) Align(alignment: Alignment.centerLeft, child: action!),
              ],
            ),
          ),
          if (onClose != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close, size: 18, color: scheme.onSecondaryContainer),
              onPressed: onClose,
            ),
        ],
      ),
    );
  }
}

/// Teknik hata metnini kullanıcıya gösterilebilir hâle getirir (sınıf adı ve
/// yığın izi atılır, uzun metin kısaltılır).
String friendlyError(Object e) {
  var t = '$e'.replaceFirst(RegExp(r'^[A-Za-z_]*(Exception|Error)[A-Za-z_]*(\([^)]*\))?:?\s*'), '');
  t = t.replaceFirst(RegExp(r'^Bad state:\s*'), '');
  t = t.split('\n').first.trim();
  if (t.length > 160) t = '${t.substring(0, 160)}…';
  return t.isEmpty ? 'beklenmeyen bir hata oluştu' : t;
}
