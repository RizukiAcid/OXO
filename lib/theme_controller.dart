import 'package:flutter/material.dart';
import 'score_storage_stub.dart'
    if (dart.library.js_interop) 'score_storage_web.dart' as platform_storage;
import 'theme_dom_stub.dart'
    if (dart.library.js_interop) 'theme_dom_web.dart' as platform_dom;

class OxoThemePalette {
  final bool isDark;
  final Color bgColor;
  final Color surfaceColor;
  final Color lineColor;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textSubtle;
  final Color hintText;
  final Color accentX;
  final Color accentO;
  final Color accentOnline;
  final Color accentUltimate;
  final Color activeBoardColor;
  final Color badgeBg;
  final Color badgeBorder;
  final Color drawBannerBg;
  final Color drawBannerBorder;
  final Color shadowColor;
  final Color overlayBg;
  final Color buttonFgOnOnline;
  final Color toggleIconColor;

  const OxoThemePalette({
    required this.isDark,
    required this.bgColor,
    required this.surfaceColor,
    required this.lineColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textSubtle,
    required this.hintText,
    required this.accentX,
    required this.accentO,
    required this.accentOnline,
    required this.accentUltimate,
    required this.activeBoardColor,
    required this.badgeBg,
    required this.badgeBorder,
    required this.drawBannerBg,
    required this.drawBannerBorder,
    required this.shadowColor,
    required this.overlayBg,
    required this.buttonFgOnOnline,
    required this.toggleIconColor,
  });

  static const OxoThemePalette light = OxoThemePalette(
    isDark: false,
    bgColor: Color(0xFFF4F6FB),
    surfaceColor: Color(0xFFFFFFFF),
    lineColor: Color(0xFFD8DFEE),
    textPrimary: Color(0xFF14162B),
    textSecondary: Color(0xFF4B516E),
    textMuted: Color(0xFF6B728E),
    textSubtle: Color(0xFF7D85A1),
    hintText: Color(0xFFA4ABC2),
    accentX: Color(0xFF5548E8),
    accentO: Color(0xFFE03E65),
    accentOnline: Color(0xFF008BA3),
    accentUltimate: Color(0xFF16A34A),
    activeBoardColor: Color(0xFF16A34A),
    badgeBg: Color(0xFFE9EDF7),
    badgeBorder: Color(0xFFD0D8EA),
    drawBannerBg: Color(0xFFE9EDF7),
    drawBannerBorder: Color(0xFFC8D0E4),
    shadowColor: Color(0x1414162B),
    overlayBg: Color(0xEBF4F6FB),
    buttonFgOnOnline: Color(0xFFFFFFFF),
    toggleIconColor: Color(0xFF3A3F5C),
  );

  static const OxoThemePalette dark = OxoThemePalette(
    isDark: true,
    bgColor: Color(0xFF12121F),
    surfaceColor: Color(0xFF1E1E30),
    lineColor: Color(0xFF2E2E45),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Colors.white70,
    textMuted: Colors.white54,
    textSubtle: Colors.white38,
    hintText: Colors.white24,
    accentX: Color(0xFF6C63FF),
    accentO: Color(0xFFFF6584),
    accentOnline: Color(0xFF00E5FF),
    accentUltimate: Color(0xFF00E676),
    activeBoardColor: Color(0xFF4CAF50),
    badgeBg: Color(0x0CFFFFFF),
    badgeBorder: Colors.white12,
    drawBannerBg: Color(0x0CFFFFFF),
    drawBannerBorder: Colors.white24,
    shadowColor: Color(0x78000000),
    overlayBg: Color(0xDC12121F),
    buttonFgOnOnline: Color(0xFF12121F),
    toggleIconColor: Color(0xFFFFD54F),
  );
}

class OxoThemeController extends ChangeNotifier {
  static const String storageKey = 'oxo_theme_mode';

  OxoThemeController._() {
    _loadInitial();
  }

  static final OxoThemeController instance = OxoThemeController._();

  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;
  bool get isLight => _themeMode == ThemeMode.light;
  OxoThemePalette get palette =>
      isDark ? OxoThemePalette.dark : OxoThemePalette.light;

  void _loadInitial() {
    final saved = platform_storage.readItem(storageKey);
    _themeMode = saved == 'dark' ? ThemeMode.dark : ThemeMode.light;
    platform_dom.syncDomTheme(isDark);
  }

  void toggleTheme() {
    setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    platform_storage.writeItem(storageKey, isDark ? 'dark' : 'light');
    platform_dom.syncDomTheme(isDark);
    notifyListeners();
  }

  void reloadFromStorageForTest() {
    _loadInitial();
    notifyListeners();
  }

  void resetForTest() {
    platform_storage.removeItem(storageKey);
    _themeMode = ThemeMode.light;
    platform_dom.syncDomTheme(false);
    notifyListeners();
  }
}

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: OxoThemeController.instance,
      builder: (context, _) {
        final controller = OxoThemeController.instance;
        final palette = controller.palette;
        return Tooltip(
          message: controller.isDark
              ? 'Switch to Light Mode'
              : 'Switch to Dark Mode',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const ValueKey('theme_toggle_button'),
              onTap: controller.toggleTheme,
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: palette.surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.lineColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: palette.shadowColor,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    controller.isDark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                    key: ValueKey<bool>(controller.isDark),
                    color: palette.toggleIconColor,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
