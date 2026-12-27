import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ek saved calculation (expression + result).
class HistoryEntry {
  final String expr;
  final String result;

  const HistoryEntry({required this.expr, required this.result});

  Map<String, dynamic> toJson() => {'expr': expr, 'result': result};

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
        expr: json['expr']?.toString() ?? '',
        result: json['result']?.toString() ?? '',
      );
}

/* ---------- formatting helpers ---------- */

String formatResult(double n) {
  if (n.isNaN || n.isInfinite) return 'Error';
  if (n.abs() >= 1e15 || (n != 0 && n.abs() < 1e-9)) {
    var s = n.toStringAsExponential(6);
    s = s.replaceFirst(RegExp(r'(\.\d*?)0+e'), r'$1e');
    s = s.replaceAll('.e', 'e');
    return s;
  }
  // 12 significant digits tak round → float noise clean (0.1+0.2 → 0.3)
  final d = double.parse(n.toStringAsPrecision(12));
  if (d == d.truncateToDouble() && d.abs() < 1e15) {
    return d.truncate().toString(); // 5.0 → "5"
  }
  return d.toString();
}

String groupDigits(String str) {
  if (str.contains('e')) return str;
  final neg = str.startsWith('-');
  var s = neg ? str.substring(1) : str;
  final dot = s.indexOf('.');
  var intPart = dot == -1 ? s : s.substring(0, dot);
  final dec = dot == -1 ? '' : s.substring(dot);
  if (intPart.isNotEmpty) {
    final sb = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      sb.write(intPart[i]);
      final remaining = intPart.length - 1 - i;
      if (remaining > 0 && remaining % 3 == 0) sb.write(',');
    }
    intPart = sb.toString();
  }
  return '${neg ? '-' : ''}$intPart$dec';
}

String displayValue(String str) => str == 'Error' ? str : groupDigits(str);
String fmtNum(double n) => displayValue(formatResult(n));

double _compute(double a, double b, String op) {
  switch (op) {
    case '+':
      return a + b;
    case '−':
      return a - b;
    case '×':
      return a * b;
    case '÷':
      return b == 0 ? double.nan : a / b;
  }
  return double.nan;
}

/* ---------- engine ---------- */

class CalculatorEngine extends ChangeNotifier {
  String _current = '0';
  double? _previous;
  String? _operator;
  bool _overwrite = true;
  bool _justEvaluated = false;
  bool _error = false;
  String _lastExpr = '';
  int _equalsCount = 0;
  List<HistoryEntry> _history = [];

  static const int maxDigits = 15;
  static const int maxHistory = 12;

  // ----- getters (UI ke liye) -----
  String get displayText => _error ? 'Error' : displayValue(_current);
  bool get isError => _error;
  bool get hasPending => _operator != null && _previous != null;
  String get operator => _operator ?? '';
  int get equalsCount => _equalsCount;
  List<HistoryEntry> get history => List.unmodifiable(_history);

  String get expressionText {
    if (hasPending) return '${fmtNum(_previous!)} $_operator';
    if (_justEvaluated) return _lastExpr; // "2 + 3 ="
    return '';
  }

  double _parseCurrent() => double.tryParse(_current) ?? 0;

  /// FIX (bonus): Error state ke baad koi bhi key press ho to pehle
  /// reset ho — web version ke dispatcher jaisa behaviour.
  void _recoverIfError() {
    if (!_error) return;
    _current = '0';
    _previous = null;
    _operator = null;
    _overwrite = true;
    _justEvaluated = false;
    _error = false;
  }

  // ----- actions -----
  void inputDigit(String d) {
    _recoverIfError();
    if (_justEvaluated) {
      _previous = null;
      _justEvaluated = false;
    }
    if (_overwrite) {
      _current = d == '.' ? '0.' : d;
      _overwrite = false;
    } else if (d == '.') {
      if (_current.contains('.')) return;
      _current += '.';
    } else {
      if (_current.replaceAll(RegExp(r'[-.]'), '').length >= maxDigits) return;
      if (_current == '0') {
        _current = d;
      } else if (_current == '-0') {
        _current = '-$d';
      } else {
        _current += d;
      }
    }
    notifyListeners();
  }

  void setOperator(String op) {
    _recoverIfError();
    if (_operator != null && !_overwrite) {
      final result = _compute(_previous!, _parseCurrent(), _operator!);
      if (result.isNaN || result.isInfinite) {
        setError();
        return;
      }
      _previous = double.parse(formatResult(result));
      _current = formatResult(result);
    } else if (_previous == null) {
      _previous = _parseCurrent();
    }
    _operator = op;
    _overwrite = true;
    _justEvaluated = false;
    notifyListeners();
  }

  void equals() {
    // Error state me equals = sirf clear (web version jaisa)
    if (_error) {
      clearAll();
      return;
    }
    if (_operator == null || _previous == null) return;

    final a = _previous!;
    final b = _parseCurrent();
    final op = _operator!; // ← operator ABHI pakdo, null karne se pehle
    final result = _compute(a, b, op);
    if (result.isNaN || result.isInfinite) {
      setError();
      return;
    }

    final resultStr = formatResult(result);

    // ★ FIX: expression string EK HI jagah banao, aur wo state reset hone
    // se PEHLE — pehle yahan `_operator` null hone ke baad ban rahi thi,
    // isliye history me "2 null 3 = 5" jaisi entries save ho rahi thi.
    final exprStr = '${fmtNum(a)} $op ${fmtNum(b)} =';

    // (1) pehle answer display karo
    _lastExpr = exprStr;
    _current = resultStr;
    _previous = null;
    _operator = null;
    _overwrite = true;
    _justEvaluated = true;
    _error = false;
    _equalsCount++;
    notifyListeners();

    // (2) phir history me save karo (best-effort, fail ho to bhi answer dikhta rahe)
    _addHistory(HistoryEntry(expr: exprStr, result: resultStr));
  }

  void backspace() {
    _recoverIfError();
    if (_justEvaluated) {
      clearAll();
      return;
    }
    if (_overwrite) return;
    _current = _current.substring(0, _current.length - 1);
    if (_current.isEmpty || _current == '-') _current = '0';
    notifyListeners();
  }

  void toggleSign() {
    _recoverIfError();
    if (_current == '0') return;
    _current =
        _current.startsWith('-') ? _current.substring(1) : '-$_current';
    _overwrite = false;
    _justEvaluated = false;
    notifyListeners();
  }

  void percent() {
    _recoverIfError();
    _current = formatResult(_parseCurrent() / 100);
    _overwrite = true;
    _justEvaluated = false;
    notifyListeners();
  }

  void clearAll() {
    _current = '0';
    _previous = null;
    _operator = null;
    _overwrite = true;
    _justEvaluated = false;
    _error = false;
    notifyListeners();
  }

  void setError() {
    _error = true;
    _current = 'Error';
    _previous = null;
    _operator = null;
    _overwrite = true;
    _justEvaluated = false;
    notifyListeners();
  }

  // ----- history -----
  void useHistoryResult(HistoryEntry entry) {
    _current = entry.result;
    _previous = null;
    _operator = null;
    _overwrite = true;
    _justEvaluated = false;
    _error = false;
    notifyListeners();
  }

  void clearHistory() {
    _history = [];
    _persistHistory();
    notifyListeners();
  }

  void _addHistory(HistoryEntry entry) {
    _history.insert(0, entry);
    if (_history.length > maxHistory) {
      _history = _history.sublist(0, maxHistory);
    }
    _persistHistory();
    notifyListeners();
  }

  Future<void> _persistHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'calc-history',
        jsonEncode(_history.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      // storage fail ho to bhi app chalti rahe
    }
  }

  Future<void> loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('calc-history');
      if (raw != null) {
        final list = jsonDecode(raw) as List;
        _history = list
            .map((j) => HistoryEntry.fromJson(Map<String, dynamic>.from(j)))
            .toList();
        notifyListeners();
      }
    } catch (_) {}
  }
}