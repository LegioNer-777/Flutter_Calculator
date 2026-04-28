import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;

void main() {
  runApp(const CalculatorApp());
}

class CalculatorApp extends StatelessWidget {
  const CalculatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
      darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
      home: const CalculatorScreen(),
    );
  }
}

// --- VIEWMODEL ---

class CalculatorViewModel extends ChangeNotifier {
  String _expression = "0";
  List<String> _history = [];
  final int _maxInputLength = 30;
  final List<String> _operators = ['+', '-', '×', '÷'];
  SharedPreferences? _prefs;

  String get expression => _expression;
  List<String> get history => _history;

  CalculatorViewModel() {
    _initPrefs();
  }

  Future<void> _initPrefs() async {
    _prefs = await SharedPreferences.getInstance();
    _expression = _prefs?.getString('last_expr') ?? "0";
    _history = _prefs?.getStringList('history') ?? [];
    notifyListeners();
  }

  void _saveData() {
    _prefs?.setString('last_expr', _expression);
    _prefs?.setStringList('history', _history);
  }

  // Метод для подстановки из истории
  void selectFromHistory(String historyItem) {
    // Извлекаем часть до знака "="
    final parts = historyItem.split('=');
    if (parts.isNotEmpty) {
      _expression = parts[0].trim();
      _saveData();
      notifyListeners();
      developer.log("Подстановка из истории: $_expression", name: "Calculator");
    }
  }

  void onSymbolClick(String symbol, VoidCallback onResult) {
    switch (symbol) {
      case "AC":
        _expression = "0";
        _history.clear();
        break;
      case "⌫":
        if (_expression.length > 1 && !_isMessageOnScreen()) {
          _expression = _expression.substring(0, _expression.length - 1);
        } else {
          _expression = "0";
        }
        break;
      case ".":
        final lastPart = _expression.split(RegExp(r'[+\-×÷()]')).last;
        if (_isMessageOnScreen()) {
          _expression = "0.";
        } else if (!lastPart.contains(".") && _expression.length < _maxInputLength) {
          _expression += ".";
        }
        break;
      case "=":
        _evaluate(onResult);
        break;
      default:
        _appendSymbol(symbol);
    }
    _saveData();
    notifyListeners();
  }

  void _appendSymbol(String symbol) {
    final bool isNewOp = _operators.contains(symbol);
    final bool isLastOp = _expression.isNotEmpty && _operators.contains(_expression[_expression.length - 1]);

    if (_expression == "0" || _isMessageOnScreen()) {
      _expression = isNewOp ? "0$symbol" : symbol;
    } else if (isNewOp && isLastOp) {
      _expression = _expression.substring(0, _expression.length - 1) + symbol;
    } else if (_expression.length < _maxInputLength) {
      _expression += symbol;
    }
  }

  void _evaluate(VoidCallback onResult) {
    if (_expression == "0" || _expression.isEmpty || _isMessageOnScreen()) {
      _expression = "Введите выражение";
      return;
    }

    try {
      final cleanExpr = _expression.replaceAll('×', '*').replaceAll('÷', '/');
      final resultValue = _Parser().parse(cleanExpr);

      String resStr;

      // ПРОВЕРКА НА INFINITY (Деление на ноль)
      if (resultValue.isInfinite) {
        resStr = "Infinity";
      } else if (resultValue % 1 == 0) {
        resStr = resultValue.toInt().toString();
      } else {
        resStr = resultValue.toString();
      }

      if (_expression != resStr) {
        _history.insert(0, "$_expression = $resStr");
        _expression = resStr;
        onResult();
      }
    } catch (e, stackTrace) {
      developer.log("Error: $_expression", name: "Calculator", error: e, stackTrace: stackTrace);
      _expression = "Некорректное выражение";
    }
  }

  bool _isMessageOnScreen() =>
      _expression == "Некорректное выражение" || _expression == "Введите выражение" || _expression == "Infinity";
}

// --- VIEW ---

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  late CalculatorViewModel _viewModel;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _viewModel = CalculatorViewModel();
    _viewModel.addListener(_updateUI);
  }

  void _updateUI() { if (mounted) setState(() {}); }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : const Color(0xFFF1F3F4),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  itemCount: _viewModel.history.length,
                  itemBuilder: (context, index) {
                    final item = _viewModel.history[index];
                    return InkWell( // ИНТЕРАКТИВНОСТЬ ИСТОРИИ
                      onTap: () => _viewModel.selectFromHistory(item),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                        child: Text(
                          item,
                          textAlign: TextAlign.end,
                          style: const TextStyle(color: Colors.grey, fontSize: 16),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Container(
                alignment: Alignment.bottomRight,
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  _viewModel.expression,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black,
                    fontSize: _viewModel.expression.length > 12 ? 32 : 48,
                    fontWeight: FontWeight.w300,
                  ),
                  textAlign: TextAlign.end,
                ),
              ),
              _buildButtonGrid(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildButtonGrid() {
    final List<List<String>> buttons = [
      ["AC", "(", ")", "÷"],
      ["7", "8", "9", "×"],
      ["4", "5", "6", "-"],
      ["1", "2", "3", "+"],
      ["0", ".", "⌫", "="],
    ];
    return Column(children: buttons.map((row) => Row(children: row.map((s) => _buildButton(s)).toList())).toList());
  }

  Widget _buildButton(String symbol) {
    bool isOperator = ["÷", "×", "-", "+", "="].contains(symbol);
    bool isAction = ["AC", "(", ")", "⌫"].contains(symbol);
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    Color bgColor = isOperator ? Colors.orange : (isAction ? (isDark ? Colors.grey[600]! : Colors.grey[300]!) : (isDark ? Colors.grey[850]! : Colors.white));
    Color textColor = isOperator ? Colors.white : (isAction ? Colors.black : (isDark ? Colors.white : Colors.black));

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(6.0),
        child: AspectRatio(
          aspectRatio: 1,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: bgColor, elevation: 0, shape: const CircleBorder(), padding: EdgeInsets.zero),
            onPressed: () => _viewModel.onSymbolClick(symbol, _scrollToTop),
            child: Text(symbol, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w500, color: textColor)),
          ),
        ),
      ),
    );
  }
}

// --- MODEL (PARSER) ---
class _Parser {
  int pos = -1, ch = 0;
  late String expr;
  void nextChar() => ch = (++pos < expr.length) ? expr.codeUnitAt(pos) : -1;
  bool eat(int c) { while (ch == 32) nextChar(); if (ch == c) { nextChar(); return true; } return false; }
  double parse(String s) { expr = s; nextChar(); double x = parseExpr(); if (pos < expr.length) throw ""; return x; }
  double parseExpr() { double x = parseTerm(); for (;;) { if (eat(43)) x += parseTerm(); else if (eat(45)) x -= parseTerm(); else return x; } }
  double parseTerm() { double x = parseFactor(); for (;;) { if (eat(42)) x *= parseFactor(); else if (eat(47)) x /= parseFactor(); else return x; } }
  double parseFactor() {
    if (eat(43)) return parseFactor();
    if (eat(45)) return -parseFactor();
    double x; int start = pos;
    if (eat(40)) { x = parseExpr(); eat(41); }
    else if ((ch >= 48 && ch <= 57) || ch == 46) { while ((ch >= 48 && ch <= 57) || ch == 46) nextChar(); x = double.parse(expr.substring(start, pos)); }
    else throw "";
    return x;
  }
}