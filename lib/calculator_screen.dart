import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'calculator_engine.dart';

enum _KeyStyle { number, fn, clear, op, equals }

/// Dark/Light dono themes ke colors — web version ke CSS variables ka port.
class Palette {
  final Brightness brightness;
  final Color bg, panel, panelBorder, text, muted, displayBg;
  final List<Color> numGrad, fnGrad, opGrad, eqGrad;
  final Color numBorder, fnColor, fnBorder, clearBg, clearBorder, clearColor;
  final Color ripple, keyShadow, opGlow;

  const Palette({
    required this.brightness,
    required this.bg,
    required this.panel,
    required this.panelBorder,
    required this.text,
    required this.muted,
    required this.displayBg,
    required this.numGrad,
    required this.numBorder,
    required this.fnGrad,
    required this.fnBorder,
    required this.fnColor,
    required this.clearBg,
    required this.clearBorder,
    required this.clearColor,
    required this.opGrad,
    required this.eqGrad,
    required this.ripple,
    required this.keyShadow,
    required this.opGlow,
  });

  static Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  static const dark = Palette(
    brightness: Brightness.dark,
    bg: Color(0xFF0B0D14),
    panel: Color(0x0FFFFFFF),
    panelBorder: Color(0x1FFFFFFF),
    text: Color(0xFFEEF0F7),
    muted: Color(0xFF8B93A9),
    displayBg: Color(0x47000000),
    numGrad: [Color(0x17FFFFFF), Color(0x09FFFFFF)],
    numBorder: Color(0x17FFFFFF),
    fnGrad: [Color(0x38818CB4), Color(0x14818CB4)],
    fnBorder: Color(0x3894A3B8),
    fnColor: Color(0xFFC7D2FE),
    clearBg: Color(0x24F43F5E),
    clearBorder: Color(0x4DF43F5E),
    clearColor: Color(0xFFFDA4AF),
    opGrad: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
    eqGrad: [Color(0xFFD946EF), Color(0xFF6366F1)],
    ripple: Color(0x59FFFFFF),
    keyShadow: Color(0x47000000),
    opGlow: Color(0x666366F1),
  );

  static const light = Palette(
    brightness: Brightness.light,
    bg: Color(0xFFE9EDF5),
    panel: Color(0xB3FFFFFF),
    panelBorder: Color(0xD9FFFFFF),
    text: Color(0xFF1D2433),
    muted: Color(0xFF5B6478),
    displayBg: Color(0x0D000000),
    numGrad: [Color(0xFFFFFFFF), Color(0xFFEEF1F8)],
    numBorder: Color(0x1A0F172A),
    fnGrad: [Color(0xFFE9EDF5), Color(0xFFDDE3EF)],
    fnBorder: Color(0x1A0F172A),
    fnColor: Color(0xFF4356C9),
    clearBg: Color(0x1FF43F5E),
    clearBorder: Color(0x40F43F5E),
    clearColor: Color(0xFFE11D48),
    opGrad: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
    eqGrad: [Color(0xFFD946EF), Color(0xFF6366F1)],
    ripple: Color(0x406366F1),
    keyShadow: Color(0x140F172A),
    opGlow: Color(0x4D6366F1),
  );
}

class CalculatorScreen extends StatefulWidget {
  final ThemeController themeController;

  const CalculatorScreen({super.key, required this.themeController});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen>
    with TickerProviderStateMixin {
  final CalculatorEngine _engine = CalculatorEngine();

  late final AnimationController _popCtrl; // equals par result pop
  late final Animation<double> _popScale;
  late final AnimationController _floatCtrl; // background blobs ka float
  int _lastEqualsCount = 0;

  @override
  void initState() {
    super.initState();
    _engine.addListener(_onEngineChanged);
    _engine.loadHistory();
    HardwareKeyboard.instance.addHandler(_handleKey); // desktop/web keyboard

    _popCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _popScale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.85), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 1.08), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 1.08, end: 1.0), weight: 40),
    ]).animate(CurvedAnimation(parent: _popCtrl, curve: Curves.easeOut));

    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  void _onEngineChanged() {
    if (!mounted) return;
    if (_engine.equalsCount != _lastEqualsCount) {
      _lastEqualsCount = _engine.equalsCount;
      _popCtrl.forward(from: 0);
    }
    setState(() {});
  }

  // Web version wali keyboard mapping ka port
  bool _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    final key = event.logicalKey;
    final label = key.keyLabel;

    if (label.length == 1) {
      final c = label;
      if (RegExp(r'^\d$').hasMatch(c)) {
        _engine.inputDigit(c);
        return true;
      }
      switch (c) {
        case '.':
          _engine.inputDigit('.');
          return true;
        case '+':
          _engine.setOperator('+');
          return true;
        case '-':
          _engine.setOperator('−');
          return true;
        case 'x':
        case 'X':
        case '*':
          _engine.setOperator('×');
          return true;
        case '/':
          _engine.setOperator('÷');
          return true;
        case '%':
          _engine.percent();
          return true;
        case '=':
          _engine.equals();
          return true;
        case 'c':
        case 'C':
          _engine.clearAll();
          return true;
      }
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _engine.equals();
      return true;
    }
    if (key == LogicalKeyboardKey.backspace) {
      _engine.backspace();
      return true;
    }
    if (key == LogicalKeyboardKey.escape) {
      _engine.clearAll();
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    _engine.removeListener(_onEngineChanged);
    _engine.dispose();
    _popCtrl.dispose();
    _floatCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: p.bg),
          // floating background blobs (web version jaise)
          AnimatedBuilder(
            animation: _floatCtrl,
            builder:
                (_, __) => Positioned.fill(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _blob(
                        420,
                        const Color(0xFF6366F1),
                        left: -100,
                        top: -120,
                        dx: 40,
                        dy: 50,
                        phase: 0,
                      ),
                      _blob(
                        380,
                        const Color(0xFFD946EF),
                        right: -80,
                        bottom: -120,
                        dx: 50,
                        dy: 40,
                        phase: 2.1,
                      ),
                      _blob(
                        260,
                        const Color(0xFF22D3EE),
                        right: 60,
                        top: 120,
                        dx: 30,
                        dy: 40,
                        phase: 4.2,
                      ),
                    ],
                  ),
                ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildCalculator(p, isDark),
                      const SizedBox(height: 14),
                      // Text(
                      //   '0–9  + − × ÷  %  ⌫  Enter =  Esc AC',
                      //   textAlign: TextAlign.center,
                      //   style: TextStyle(color: p.muted, fontSize: 12),
                      // ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blob(
    double size,
    Color color, {
    double? left,
    double? top,
    double? right,
    double? bottom,
    required double dx,
    required double dy,
    required double phase,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t = _floatCtrl.value * 2 * math.pi + phase;
    return Positioned(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      child: Transform.translate(
        offset: Offset(math.sin(t) * dx, math.cos(t) * dy),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color.withOpacity(isDark ? 0.55 : 0.35),
                color.withOpacity(0),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /* ---------- glass calculator panel ---------- */

  Widget _buildCalculator(Palette p, bool isDark) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: p.panel,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: p.panelBorder),
            boxShadow: [
              BoxShadow(
                color: p.keyShadow,
                blurRadius: 60,
                offset: const Offset(0, 30),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTopBar(p, isDark),
              const SizedBox(height: 12),
              _buildDisplay(p),
              const SizedBox(height: 16),
              _buildKeypad(p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(Palette p, bool isDark) {
    return Row(
      children: [
        _circleIcon(p, Icons.history, () => _openHistory(p)),
        Expanded(
          child: Center(
            child: Text(
              'CALCULATOR',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
                color: p.muted,
              ),
            ),
          ),
        ),
        _circleIcon(
          p,
          isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          widget.themeController.toggle,
        ),
      ],
    );
  }

  Widget _circleIcon(Palette p, IconData icon, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: onTap,
        child: Ink(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color:
                isDark
                    ? Colors.white.withOpacity(0.12)
                    : Colors.black.withOpacity(0.06),
            border: Border.all(color: p.panelBorder),
          ),
          child: Icon(icon, size: 18, color: p.text),
        ),
      ),
    );
  }

  /* ---------- display ---------- */

  Widget _buildDisplay(Palette p) {
    return Container(
      constraints: const BoxConstraints(minHeight: 118),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: p.displayBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.panelBorder),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // expression line: "1,234 +" ya "2 + 3 ="
          Container(
            height: 20,
            alignment: Alignment.centerRight,
            child: Text(
              _engine.expressionText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.muted, fontSize: 15),
            ),
          ),
          const SizedBox(height: 2),
          // result: pop animation + FittedBox se auto-shrink (web jaisa)
          ScaleTransition(
            scale: _popScale,
            alignment: Alignment.bottomRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                _engine.displayText,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                  letterSpacing: 0.5,
                  color: _engine.isError ? const Color(0xFFFB7185) : p.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /* ---------- keypad ---------- */

  Widget _buildKeypad(Palette p) {
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.15,
      children: [
        _key(
          p,
          label: 'AC',
          style: _KeyStyle.clear,
          onTap: _engine.clearAll,
          fontSize: 17,
        ),
        _key(
          p,
          label: '⌫',
          style: _KeyStyle.fn,
          onTap: _engine.backspace,
          fontSize: 18,
        ),
        _key(
          p,
          label: '%',
          style: _KeyStyle.fn,
          onTap: _engine.percent,
          fontSize: 17,
        ),
        _key(
          p,
          label: '÷',
          style: _KeyStyle.op,
          op: '÷',
          onTap: () => _engine.setOperator('÷'),
          fontSize: 22,
        ),

        _key(p, label: '7', onTap: () => _engine.inputDigit('7')),
        _key(p, label: '8', onTap: () => _engine.inputDigit('8')),
        _key(p, label: '9', onTap: () => _engine.inputDigit('9')),
        _key(
          p,
          label: '×',
          style: _KeyStyle.op,
          op: '×',
          onTap: () => _engine.setOperator('×'),
          fontSize: 22,
        ),

        _key(p, label: '4', onTap: () => _engine.inputDigit('4')),
        _key(p, label: '5', onTap: () => _engine.inputDigit('5')),
        _key(p, label: '6', onTap: () => _engine.inputDigit('6')),
        _key(
          p,
          label: '−',
          style: _KeyStyle.op,
          op: '−',
          onTap: () => _engine.setOperator('−'),
          fontSize: 22,
        ),

        _key(p, label: '1', onTap: () => _engine.inputDigit('1')),
        _key(p, label: '2', onTap: () => _engine.inputDigit('2')),
        _key(p, label: '3', onTap: () => _engine.inputDigit('3')),
        _key(
          p,
          label: '+',
          style: _KeyStyle.op,
          op: '+',
          onTap: () => _engine.setOperator('+'),
          fontSize: 22,
        ),

        _key(
          p,
          label: '±',
          style: _KeyStyle.fn,
          onTap: _engine.toggleSign,
          fontSize: 17,
        ),
        _key(p, label: '0', onTap: () => _engine.inputDigit('0')),
        _key(p, label: '.', onTap: () => _engine.inputDigit('.')),
        _key(
          p,
          label: '=',
          style: _KeyStyle.equals,
          onTap: _engine.equals,
          fontSize: 24,
        ),
      ],
    );
  }

  Widget _key(
    Palette p, {
    required String label,
    _KeyStyle style = _KeyStyle.number,
    String? op,
    required VoidCallback onTap,
    double fontSize = 20,
  }) {
    final active =
        style == _KeyStyle.op && op == _engine.operator && _engine.hasPending;
    const radius = BorderRadius.all(Radius.circular(16));

    Color textColor = p.text;
    BoxDecoration deco;

    switch (style) {
      case _KeyStyle.number:
        deco = BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: p.numGrad,
          ),
          border: Border.all(color: p.numBorder),
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: p.keyShadow,
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        );
        break;
      case _KeyStyle.fn:
        textColor = p.fnColor;
        deco = BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: p.fnGrad,
          ),
          border: Border.all(color: p.fnBorder),
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: p.keyShadow,
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        );
        break;
      case _KeyStyle.clear:
        textColor = p.clearColor;
        deco = BoxDecoration(
          color: p.clearBg,
          border: Border.all(color: p.clearBorder),
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: p.keyShadow,
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        );
        break;
      case _KeyStyle.op:
      case _KeyStyle.equals:
        textColor = Colors.white;
        deco = BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: style == _KeyStyle.op ? p.opGrad : p.eqGrad,
          ),
          border: Border.all(
            color: Colors.white.withOpacity(active ? 0.5 : 0.18),
            width: active ? 2 : 1,
          ),
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: p.opGlow,
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        );
        break;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: () {
          HapticFeedback.selectionClick(); // mobile par haptic feedback
          onTap();
        },
        child: Ink(
          decoration: deco,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /* ---------- history bottom sheet ---------- */

  void _openHistory(Palette p) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _HistorySheet(engine: _engine),
    );
  }
}

class _HistorySheet extends StatelessWidget {
  final CalculatorEngine engine;

  const _HistorySheet({required this.engine});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      child: AnimatedBuilder(
        animation: engine,
        builder: (context, _) {
          final items = engine.history;
          return Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF151A24) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.panelBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: p.muted.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Row(
                  children: [
                    Text(
                      'HISTORY',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                        color: p.muted,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: items.isEmpty ? null : engine.clearHistory,
                      child: Text(
                        'Clear',
                        style: TextStyle(color: p.clearColor),
                      ),
                    ),
                  ],
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 380),
                  child:
                      items.isEmpty
                          ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              'No calculations yet',
                              style: TextStyle(color: p.muted, fontSize: 13),
                            ),
                          )
                          : ListView.builder(
                            shrinkWrap: true,
                            itemCount: items.length,
                            itemBuilder: (context, i) {
                              final item = items[i];
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  engine.useHistoryResult(item);
                                  Navigator.of(context).pop();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.expr,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.muted,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        displayValue(item.result),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                          color: p.text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
