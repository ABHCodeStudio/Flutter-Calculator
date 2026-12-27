import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'calculator_screen.dart';

void main() {
  runApp(const ModernCalculatorApp());
}

/// Dark/Light theme — shared_preferences me persist hoti hai.
class ThemeController extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.dark;
  ThemeMode get mode => _mode;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _mode =
          prefs.getString('calc-theme') == ThemeMode.light.name
              ? ThemeMode.light
              : ThemeMode.dark;
      notifyListeners();
    } catch (_) {}
  }

  void toggle() {
    _mode = _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('calc-theme', _mode.name);
    } catch (_) {}
  }
}

class ModernCalculatorApp extends StatefulWidget {
  const ModernCalculatorApp({super.key});

  @override
  State<ModernCalculatorApp> createState() => _ModernCalculatorAppState();
}

class _ModernCalculatorAppState extends State<ModernCalculatorApp> {
  final ThemeController _themeController = ThemeController();

  @override
  void initState() {
    super.initState();
    _themeController.load();
  }

  ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6366F1),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          brightness == Brightness.dark
              ? const Color(0xFF0B0D14)
              : const Color(0xFFE9EDF5),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _themeController,
      builder:
          (context, _) => MaterialApp(
            title: 'Modern Calculator',
            debugShowCheckedModeBanner: false,
            theme: _theme(Brightness.light),
            darkTheme: _theme(Brightness.dark),
            themeMode: _themeController.mode,
            home: CalculatorScreen(themeController: _themeController),
          ),
    );
  }
}
