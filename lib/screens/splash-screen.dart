// lib/pages/splash_page.dart
// Splash with background matched to the logo's light backdrop (uniform).

import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../auths/auth-gate.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  static const String kLogoPath = 'images/logo.png'; // <- set to your logo
  static const Color kFallbackBg = Color(0xFFF6F7FA);

  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  Timer? _timer;
  Color _bg = kFallbackBg;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))
      ..forward();
    _fade  = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
    _scale = Tween<double>(begin: 0.95, end: 1.0)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));

    _sampleLogoBackground(kLogoPath).then((c) {
      if (!mounted) return;
      setState(() => _bg = c ?? kFallbackBg);
    });

    _timer = Timer(const Duration(milliseconds: 1100), _goNext);
  }

  void _goNext() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const AuthGate(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 280),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg, // uniform, matched to the logo backdrop
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  // No extra tile: logo sits directly on the same bg color
                  Padding(
                    padding: EdgeInsets.all(18),
                    child: Image(image: AssetImage(kLogoPath)),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Fishpond Hybrid DSS',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 6),
                  Text('Admin Console', style: TextStyle(color: Colors.black54)),
                  SizedBox(height: 18),
                  SizedBox(height: 28, width: 28, child: CircularProgressIndicator(strokeWidth: 3)),
                  SizedBox(height: 12),
                  Text('loading…', style: TextStyle(color: Colors.black54)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Samples only corners + mid-edges, keeps very light pixels,
  /// then desaturates & lifts lightness for a clean off-white.
  Future<Color?> _sampleLogoBackground(String assetPath) async {
    try {
      final data  = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List();

      // Small decode: fast and plenty for flat backgrounds
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 48, targetHeight: 48);
      final frame = await codec.getNextFrame();
      final img   = frame.image;
      final bd    = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bd == null) return null;

      final w = img.width, h = img.height;
      final px = bd.buffer.asUint8List();

      Color _px(int x, int y) {
        final i = (y * w + x) * 4;
        return Color.fromARGB(px[i + 3], px[i], px[i + 1], px[i + 2]);
      }

      // 8 safe positions: corners + mid-edges, offset a bit inward
      final offs = 2, r = w - 1 - offs, b = h - 1 - offs, cx = w ~/ 2, cy = h ~/ 2;
      final points = <Offset>[
        Offset(offs.toDouble(), offs.toDouble()),
        Offset(r.toDouble(), offs.toDouble()),
        Offset(offs.toDouble(), b.toDouble()),
        Offset(r.toDouble(), b.toDouble()),
        Offset(cx.toDouble(), offs.toDouble()),
        Offset(cx.toDouble(), b.toDouble()),
        Offset(offs.toDouble(), cy.toDouble()),
        Offset(r.toDouble(), cy.toDouble()),
      ];

      final samples = <Color>[];
      for (final p in points) {
        samples.add(_px(p.dx.toInt(), p.dy.toInt()));
      }

      // keep only very light pixels (likely the background)
      List<Color> light = samples.where((c) {
        final hsl = HSLColor.fromColor(c);
        return hsl.lightness >= 0.80; // threshold for "light"
      }).toList();

      if (light.isEmpty) light = samples; // fallback

      // average the kept pixels
      int rSum = 0, gSum = 0, bSum = 0;
      for (final c in light) { rSum += c.red; gSum += c.green; bSum += c.blue; }
      final n = light.length;
      Color avg = Color.fromARGB(0xFF, (rSum / n).round(), (gSum / n).round(), (bSum / n).round());

      // desaturate and lift to a clean off-white (no blue cast)
      final hsl = HSLColor.fromColor(avg);
      final hslFixed = hsl.withSaturation((hsl.saturation * 0.1).clamp(0.0, 0.1))
          .withLightness(hsl.lightness < 0.94 ? 0.94 : hsl.lightness);
      return hslFixed.toColor();
    } catch (_) {
      return null;
    }
  }
}
