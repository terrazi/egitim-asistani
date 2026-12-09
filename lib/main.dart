import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' show MediaKit;
import 'package:pdfrx/pdfrx.dart' show pdfrxFlutterInitialize;

import 'app_services.dart';
import 'ui/app_guard.dart';
import 'ui/app_theme.dart';
import 'ui/setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
      title: 'Eğitim Asistanım',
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
