import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ui/core/app_controller.dart';
import 'ui/core/design_tokens.dart';
import 'ui/features/library/views/library_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: EchoColors.background,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  final controller = AppController();
  await controller.initialize();
  runApp(EchoNoteApp(controller: controller));
}

class EchoNoteApp extends StatelessWidget {
  const EchoNoteApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EchoNote',
      debugShowCheckedModeBanner: false,
      theme: buildEchoTheme(),
      home: LibraryScreen(controller: controller),
    );
  }
}
