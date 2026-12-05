import 'package:flutter/material.dart';

const Color cardioBlue = Color(0xFF087CF0);
const Color cardioTeal = Color(0xFF079A9A);
const Color cardioNavy = Color(0xFF142844);
const Color cardioInk = Color(0xFF23364F);
const Color cardioMuted = Color(0xFF657B92);
const Color cardioBorder = Color(0xFFDCEAF2);

/// Changes the soft background motif when the user moves between screens.
final ValueNotifier<int> cardioCarePattern = ValueNotifier<int>(0);

class CardioCareRouteObserver extends NavigatorObserver {
  void _nextPattern() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      cardioCarePattern.value = (cardioCarePattern.value + 1) % 4;
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _nextPattern();
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _nextPattern();
    super.didPop(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _nextPattern();
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}

final CardioCareRouteObserver cardioCareRouteObserver =
    CardioCareRouteObserver();

class CardioCareTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: cardioBlue,
      brightness: Brightness.light,
    ).copyWith(
      primary: cardioBlue,
      secondary: cardioTeal,
      surface: Colors.white,
      error: const Color(0xFFD9485F),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: cardioNavy,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: cardioNavy,
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: cardioBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: const TextStyle(color: Color(0xFF9AAABD), fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: cardioBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: cardioBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: cardioBlue, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFD9485F)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFD9485F), width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: cardioBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: cardioBlue,
          side: const BorderSide(color: Color(0xFFB8D8F3)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: cardioBlue,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE3EDF3),
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class CardioCarePatternBackground extends StatelessWidget {
  const CardioCarePatternBackground({super.key, required this.pattern});

  final int pattern;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CardioCarePatternPainter(pattern: pattern % 4),
      child: const SizedBox.expand(),
    );
  }
}

class _CardioCarePatternPainter extends CustomPainter {
  const _CardioCarePatternPainter({required this.pattern});

  final int pattern;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final base = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEAF6FF), Color(0xFFF7FCFF), Color(0xFFE9FAF8)],
      ).createShader(bounds);
    canvas.drawRect(bounds, base);

    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (pattern) {
      case 0:
        _drawWaves(canvas, size, fill);
        break;
      case 1:
        fill.color = const Color(0x3342B9EF);
        canvas.drawCircle(Offset(size.width * 0.98, size.height * 0.08),
            size.width * 0.34, fill);
        fill.color = const Color(0x3343D4C8);
        canvas.drawCircle(Offset(size.width * 0.02, size.height * 0.96),
            size.width * 0.32, fill);
        line.color = const Color(0x554BAFCF);
        canvas.drawArc(
          Rect.fromCircle(
              center: Offset(size.width * 0.94, size.height * 0.76),
              radius: size.width * 0.20),
          3.8,
          2.0,
          false,
          line,
        );
        break;
      case 2:
        _drawWaves(canvas, size, fill);
        line.color = const Color(0x7761D1CF);
        final ecg = Path()
          ..moveTo(0, size.height * 0.19)
          ..lineTo(size.width * 0.25, size.height * 0.19)
          ..lineTo(size.width * 0.29, size.height * 0.17)
          ..lineTo(size.width * 0.33, size.height * 0.22)
          ..lineTo(size.width * 0.38, size.height * 0.10)
          ..lineTo(size.width * 0.43, size.height * 0.25)
          ..lineTo(size.width * 0.48, size.height * 0.19)
          ..lineTo(size.width, size.height * 0.19);
        canvas.drawPath(ecg, line);
        break;
      default:
        for (var i = 0; i < 5; i++) {
          line.color = i.isEven
              ? const Color(0x2349B8E4)
              : const Color(0x2241C6B8);
          canvas.drawCircle(
            Offset(size.width * (i.isEven ? 0.98 : 0.02),
                size.height * (0.13 + i * 0.17)),
            size.width * (0.20 + (i % 3) * 0.025),
            line,
          );
        }
        fill.color = const Color(0x224ABDE5);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(size.width * 0.84, size.height * 0.91),
            width: size.width * 0.72,
            height: size.height * 0.13,
          ),
          fill,
        );
    }
  }

  void _drawWaves(Canvas canvas, Size size, Paint paint) {
    final top = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.62, 0)
      ..cubicTo(size.width * 0.34, size.height * 0.04,
          size.width * 0.20, size.height * 0.11, 0, size.height * 0.15)
      ..close();
    paint.color = const Color(0x445DBCF0);
    canvas.drawPath(top, paint);

    final lower = Path()
      ..moveTo(0, size.height * 0.91)
      ..cubicTo(size.width * 0.21, size.height * 0.87,
          size.width * 0.35, size.height * 0.98, size.width * 0.60, size.height)
      ..lineTo(0, size.height)
      ..close();
    paint.color = const Color(0x555BB9F1);
    canvas.drawPath(lower, paint);

    final lowerRight = Path()
      ..moveTo(size.width * 0.47, size.height)
      ..cubicTo(size.width * 0.70, size.height * 0.96,
          size.width * 0.83, size.height * 0.90, size.width, size.height * 0.88)
      ..lineTo(size.width, size.height)
      ..close();
    paint.color = const Color(0x554AE1D1);
    canvas.drawPath(lowerRight, paint);
  }

  @override
  bool shouldRepaint(covariant _CardioCarePatternPainter oldDelegate) =>
      oldDelegate.pattern != pattern;
}
