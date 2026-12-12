import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' show MediaKit;
import 'package:path_provider/path_provider.dart' show getApplicationDocumentsDirectory;
import 'package:pdfrx/pdfrx.dart' show pdfrxFlutterInitialize;

import 'app_services.dart';
import 'core/app_log.dart';
import 'core/edition.dart' show kAppName;
import 'ui/app_guard.dart';
import 'ui/app_theme.dart';
import 'ui/setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Günlük ve kapanma kayıtları: program kendiliğinden kapanırsa nedenini bulmak için (Ayarlar'dan kopyalanır)
  try {
    AppLog.init((await getApplicationDocumentsDirectory()).path);
    final exits = await AppLog.exitReasons();
    if (exits.isNotEmpty) debugPrint('Android son kapanma: ${exits.first}');
    final opened = await AppLog.launchSource();
    if (opened != null) debugPrint('[açılış] $opened');
  } catch (_) {}
  MediaKit.ensureInitialized();
  await pdfrxFlutterInitialize();
  final services = await AppServices.create();
  runApp(EgitimAsistaniApp(services: services));
}

class EgitimAsistaniApp extends StatelessWidget {
  const EgitimAsistaniApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      // Koruma katmanı: dokunma kilidi ve kapanınca yeniden açma bayrağı (bütün ekranların üstünde).
      builder: (context, child) => AppGuardLayer(services: services, child: child ?? const SizedBox.shrink()),
      home: SetupScreen(services: services),
    );
  }
}
