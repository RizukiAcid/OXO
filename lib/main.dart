import 'package:flutter/material.dart';
import 'menu_screen.dart';
import 'theme_controller.dart';

void main() {
  runApp(const OXOApp());
}

class OXOApp extends StatelessWidget {
  const OXOApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: OxoThemeController.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'OXO',
          debugShowCheckedModeBanner: false,
          themeMode: OxoThemeController.instance.themeMode,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF5548E8),
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: OxoThemePalette.light.bgColor,
            useMaterial3: true,
            fontFamily: 'Roboto',
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF6C63FF),
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: OxoThemePalette.dark.bgColor,
            useMaterial3: true,
            fontFamily: 'Roboto',
          ),
          home: const MenuScreen(),
        );
      },
    );
  }
}
