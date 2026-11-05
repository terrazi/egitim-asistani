import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' show MediaKit;
import 'package:pdfrx/pdfrx.dart' show pdfrxFlutterInitialize;

import 'app_services.dart';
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
    const seed = Color(0xFF2F5D8A);
    return MaterialApp(
      title: 'Eğitim Asistanı',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
        useMaterial3: true,
      ),
      home: SetupScreen(services: services),
    );
  }
}
