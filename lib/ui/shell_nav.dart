import 'package:flutter/material.dart';

/// Eski iPhone "Sesli Kontrol" düzeni: alt menü yok. Her bölümün tek ana ekranı vardır; sağ üstte "Ayarlar", öteki ekranlar
/// (Soru Çöz, Öğrenme, Kitaplarım…) ana ekrandaki satırlardan açılır, sol üstteki geri tuşuyla ana ekrana dönülür.
/// Bölüm ekranları kendi üst çubuklarına bu sınıftan geri tuşunu ve "Ayarlar"ı alır ([leadingOf], [actionsOf]).
class ShellNav extends InheritedWidget {
  const ShellNav({
    super.key,
    required this.current,
    required this.mainId,
    required this.links,
    required this.open,
    required this.back,
    required super.child,
  });

  /// Görünen ekranın kimliği.
  final String current;

  /// Ana ekranın kimliği (sınav, egitim).
  final String mainId;

  /// Ana ekrandan açılan ekranlar (Ayarlar hariç).
  final List<ShellLink> links;

  /// Bir ekranı açar (ayarlar dahil).
  final void Function(String id) open;

  /// Ana ekrana döner.
  final VoidCallback back;

  bool get onMain => current == mainId;

  static ShellNav? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellNav>();

  /// Üst çubuğun sol tuşu: ana ekranda yok (null: sayfa açılarak gelindiyse olağan geri tuşu), öteki ekranlarda ana ekrana dönüş.
  static Widget? leadingOf(BuildContext context) {
    final nav = maybeOf(context);
    if (nav == null || nav.onMain) return null;
    return BackButton(onPressed: nav.back);
  }

  /// Üst çubuğun sağına eklenenler: ana ekranda "Ayarlar".
  static List<Widget> actionsOf(BuildContext context) {
    final nav = maybeOf(context);
    if (nav == null || !nav.onMain) return const [];
    return [
      TextButton(key: const Key('nav-ayarlar'), onPressed: () => nav.open('ayarlar'), child: const Text('Ayarlar')),
    ];
  }

  @override
  bool updateShouldNotify(ShellNav oldWidget) => current != oldWidget.current || links != oldWidget.links;
}

/// Türkçe büyük harf (i -> İ, ı -> I): iOS'taki grup başlıkları gibi.
String trUpper(String text) => text.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

/// Ana ekrandan açılan bir ekran.
class ShellLink {
  const ShellLink(this.id, this.label, this.icon, this.subtitle);
  final String id;
  final String label;
  final IconData icon;
  final String subtitle;
}

/// iOS'un gruplu listesi gibi: başlık (küçük, gri), beyaz yuvarlak köşeli kutu, satırlar arasında ince çizgi, altta açıklama.
class IosGroup extends StatelessWidget {
  const IosGroup({super.key, this.header, this.footer, required this.children, this.margin = const EdgeInsets.only(bottom: 18)});
  final String? header;
  final String? footer;
  final List<Widget> children;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(const Divider(indent: 16, height: 0.5));
      rows.add(children[i]);
    }
    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(trUpper(header!), style: theme.textTheme.bodySmall),
            ),
          Card(clipBehavior: Clip.antiAlias, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows)),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(footer!, style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}

/// Gruplu listenin bir satırı: solda simge, ad, altında kısa açıklama; sağda ok (açılan ekran) ya da hiçbir şey (düğme).
class IosRow extends StatelessWidget {
  const IosRow({super.key, required this.title, this.subtitle, this.icon, this.onTap, this.chevron = true, this.destructive = false});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool chevron;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = destructive ? theme.colorScheme.error : (chevron ? theme.colorScheme.onSurface : theme.colorScheme.primary);
    return ListTile(
      leading: icon == null ? null : Icon(icon, color: destructive ? theme.colorScheme.error : theme.colorScheme.primary),
      title: Text(title, style: theme.textTheme.bodyLarge?.copyWith(color: color)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: chevron ? Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant) : null,
      onTap: onTap,
    );
  }
}

/// Ana ekranın altındaki satırlar: bu bölümün öteki ekranları (Sesli Kontrol'de ana ekrandan açılan sayfalar gibi).
class ShellLinks extends StatelessWidget {
  const ShellLinks({super.key, this.header});
  final String? header;

  @override
  Widget build(BuildContext context) {
    final nav = ShellNav.maybeOf(context);
    if (nav == null || nav.links.isEmpty) return const SizedBox.shrink();
    return IosGroup(
      header: header,
      children: [
        for (final l in nav.links)
          IosRow(key: Key('link-${l.id}'), title: l.label, subtitle: l.subtitle, icon: l.icon, onTap: () => nav.open(l.id)),
      ],
    );
  }
}
