// lib/screens/sensor-data.dart
// Sensor Data — responsive grid + filters (time range, smoothing, raw toggle)

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

class SensorDataPage extends StatefulWidget {
  const SensorDataPage({super.key});
  @override
  State<SensorDataPage> createState() => _SensorDataPageState();
}

class _SensorDataPageState extends State<SensorDataPage> {
  // ── Filters ────────────────────────────────────────────────────────────────
  final Map<String, int> _rangeToLimit = const {
    '30m': 300,   // ~1 value / 6s (tune for your write rate)
    '1h' : 600,
    '6h' : 1800,
    '24h': 5400,
    '7d' : 35000,
  };
  String _rangeKey = '1h';
  int get _limit => _rangeToLimit[_rangeKey]!;
  int _smoothWindow = 7; // moving average window
  bool _showRaw = true;

  // ── RTDB streams ──────────────────────────────────────────────────────────
  Stream<Map<String, dynamic>?> _latest() =>
      FirebaseDatabase.instance.ref('fishpond-latest_data').onValue.map((e) {
        final v = e.snapshot.value;
        if (v is Map) return v.map((k, v) => MapEntry(k.toString(), v));
        return null;
      });

  Stream<List<Map<String, dynamic>>> _recent(int limit) =>
      FirebaseDatabase.instance
          .ref('fishpond-mgmt-sensor-reading')
          .limitToLast(limit)
          .onValue
          .map((e) {
        final out = <Map<String, dynamic>>[];
        for (final c in e.snapshot.children) {
          final v = c.value;
          if (v is Map) out.add(v.map((k, v) => MapEntry(k.toString(), v)));
        }
        out.sort((a, b) {
          final ta = _parseTs(a['timestamp'])?.millisecondsSinceEpoch ?? 0;
          final tb = _parseTs(b['timestamp'])?.millisecondsSinceEpoch ?? 0;
          return ta.compareTo(tb);
        });
        return out;
      });

  // ── helpers ────────────────────────────────────────────────────────────────
  static DateTime? _parseTs(dynamic ts) {
    DateTime? t;
    if (ts is int) t = DateTime.fromMillisecondsSinceEpoch(ts);
    if (ts is String) {
      t = DateTime.tryParse(ts);
      if (t == null && ts.contains(' ')) {
        final p = ts.split(' ');
        if (p.length == 2) {
          final d = p[0].split('-'), h = p[1].split(':');
          if (d.length >= 3 && h.length >= 2) {
            t = DateTime.tryParse(
                '${d[0]}-${d[1]}-${d[2]}T${h[0]}:${h[1]}:${h.length > 2 ? h[2] : '00'}');
          }
        }
      }
    }
    return t;
  }

  String _since(dynamic ts) {
    final t = _parseTs(ts);
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 60) return '${d.inSeconds}s ago';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }

  String _asNum(dynamic v, {int frac = 2}) {
    final d = double.tryParse('${v ?? ''}');
    return d == null ? '—' : d.toStringAsFixed(frac);
  }

  List<double> _smooth(List<double> v, int window) {
    if (window <= 1 || v.length <= 2) return v;
    final out = <double>[];
    for (int i = 0; i < v.length; i++) {
      final a = (i - window + 1).clamp(0, i);
      final b = i;
      double sum = 0;
      int n = 0;
      for (int j = a; j <= b; j++) {
        sum += v[j];
        n++;
      }
      out.add(sum / n);
    }
    return out;
  }

  String _titleCase(String s) {
    if (s.isEmpty) return '—';
    final low = s.toLowerCase();
    return low[0].toUpperCase() + low.substring(1);
  }

  (Color, Color, IconData) _statusStyle(String s) {
    final k = s.toUpperCase();
    if (k.contains('ALERT')) {
      return (const Color(0xFFFF6B6B), const Color(0xFFFF8D8D), Icons.error_rounded);
    } else if (k.contains('WARN')) {
      return (const Color(0xFFFFA43A), const Color(0xFFFFC073), Icons.warning_amber_rounded);
    } else if (k.contains('SAFE') || k == 'OK') {
      return (const Color(0xFF22C55E), const Color(0xFF86EFAC), Icons.verified_rounded);
    }
    return (const Color(0xFF94A3B8), const Color(0xFFCBD5E1), Icons.help_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
      children: [
        // Title
        Text('Sensor Data',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Live status, safe bands & historical logs',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: Colors.black54)),
        const SizedBox(height: 10),

        // ── Filter bar ───────────────────────────────────────────────────────
        _Card(
          child: LayoutBuilder(builder: (context, c) {
            final narrow = c.maxWidth < 760;
            final rangeDrop = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.timeline_rounded, size: 18, color: Colors.black54),
                const SizedBox(width: 8),
                const Text('Range: ', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 6),
                DropdownButton<String>(
                  value: _rangeKey,
                  isDense: true,
                  items: _rangeToLimit.keys
                      .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                      .toList(),
                  onChanged: (v) => setState(() => _rangeKey = v ?? _rangeKey),
                ),
              ],
            );

            final smoothCtl = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.ssid_chart_rounded, size: 18, color: Colors.black54),
                const SizedBox(width: 8),
                const Text('Smoothing: ', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 6),
                SizedBox(
                  width: 160,
                  child: Slider(
                    min: 1,
                    max: 21,
                    divisions: 10,
                    value: _smoothWindow.toDouble(),
                    label: _smoothWindow <= 1 ? 'off' : 'w=$_smoothWindow',
                    onChanged: (v) => setState(() => _smoothWindow = v.round()),
                  ),
                ),
              ],
            );

            final rawToggle = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Show raw'),
                Switch(
                  value: _showRaw,
                  onChanged: (v) => setState(() => _showRaw = v),
                ),
              ],
            );

            if (!narrow) {
              return Row(
                children: [
                  rangeDrop,
                  const SizedBox(width: 18),
                  smoothCtl,
                  const Spacer(),
                  rawToggle,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                rangeDrop,
                const SizedBox(height: 8),
                smoothCtl,
                const SizedBox(height: 8),
                rawToggle,
              ],
            );
          }),
        ),

        const SizedBox(height: 14),

        // ── Live strip ───────────────────────────────────────────────────────
        _Card(
          child: StreamBuilder<Map<String, dynamic>?>(
            stream: _latest(),
            builder: (context, snap) {
              final m = snap.data;

              final header = Row(
                children: [
                  Text('Live telemetry',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(width: 10),
                  const _RtdbConnectionDot(),
                  const Spacer(),
                  if (m != null)
                    Text('Updated ${_since(m['timestamp'])}',
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(color: Colors.black54)),
                ],
              );

              if (m == null) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    header,
                    const SizedBox(height: 10),
                    Container(
                      height: 120,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: const Text('No live data yet.'),
                    ),
                  ],
                );
              }

              final temp = _asNum(m['temperature'] ?? m['water_temp']);
              final ph = _asNum(m['pHValue'] ?? m['phValue']);
              final doVal = _asNum(m['doValue']);
              final tds = _asNum(m['tdsValue']);
              final envTemp = _asNum(m['env_temp']);
              final envHum = _asNum(m['env_hum']);
              final nh3 = _asNum(m['ammoniaPPM'], frac: 0);
              final statusRaw = '${m['dss_status'] ?? ''}';
              final status = _titleCase(statusRaw);
              final (w1, w2, _) = _statusStyle(statusRaw);

              Widget chip(String label, String value, IconData ic) =>
                  _MetricChip(label: label, value: value, icon: ic);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  header,
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      chip('Water °C', temp, Icons.thermostat_rounded),
                      chip('pH', ph, Icons.science_rounded),
                      chip('DO', doVal, Icons.bubble_chart_rounded),
                      chip('TDS', tds, Icons.waves_rounded),
                      chip('Env °C', envTemp, Icons.device_thermostat_rounded),
                      chip('Humidity', envHum, Icons.air_rounded),
                      chip('NH₃ (ppm)', nh3, Icons.coronavirus_rounded),
                      _StatusPill(status: status, c1: w1, c2: w2),
                    ],
                  ),
                ],
              );
            },
          ),
        ),

        const SizedBox(height: 14),

        // ── Charts grid (uses filters) ───────────────────────────────────────
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _recent(_limit),
          builder: (context, snap) {
            final rows = snap.data ?? const [];

            List<double> _series(String a, [String? b]) {
              final out = <double>[];
              for (final r in rows) {
                final v = double.tryParse('${r[a] ?? (b != null ? r[b] : '') ?? ''}');
                if (v != null && v.isFinite) out.add(v);
              }
              return out;
            }

            final water = _series('temperature', 'water_temp');
            final ph = _series('pHValue', 'phValue');
            final dox = _series('doValue');
            final tds = _series('tdsValue');
            final envT = _series('env_temp');
            final hum = _series('env_hum');
            final nh3 = _series('ammoniaPPM');

            // smoothing based on filter
            List<double> s(List<double> v) => _smooth(v, _smoothWindow);

            return LayoutBuilder(
              builder: (context, c) {
                final maxW = c.maxWidth;
                final cols = maxW >= 1200 ? 2 : 1;
                final cardW = (maxW - (cols - 1) * 14) / cols;

                Widget tile(String title, List<double> raw, Color color,
                    {String unit = '',
                      double? safeMin,
                      double? safeMax}) =>
                    SizedBox(
                      width: cardW,
                      child: _ChartCard(
                        title: title,
                        series: raw,
                        smoothSeries: _smoothWindow <= 1 ? null : s(raw),
                        color: color,
                        unit: unit,
                        safeMin: safeMin,
                        safeMax: safeMax,
                        showRawGhost: _showRaw,
                      ),
                    );

                return Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    tile('Water temperature (°C)', water, const Color(0xFF2563EB),
                        unit: '°C', safeMin: 22, safeMax: 30),
                    tile('pH', ph, const Color(0xFF7C3AED), unit: '', safeMin: 7, safeMax: 9),
                    tile('Dissolved Oxygen', dox, const Color(0xFF0EA5E9)),
                    tile('TDS', tds, const Color(0xFF22C55E)),
                    tile('Env temperature (°C)', envT, const Color(0xFFFFA43A), unit: '°C'),
                    tile('Humidity (%)', hum, const Color(0xFF06B6D4), unit: '%'),
                    tile('NH₃ (ppm)', nh3, const Color(0xFFEF4444), unit: ''),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }
}

/*───────────────────────── Small building blocks ─────────────────────────*/

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.66),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(.04), blurRadius: 12, offset: const Offset(0, 8)),
          ],
        ),
        padding: const EdgeInsets.all(14),
        child: child,
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _MetricChip({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8E0F5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Colors.black54),
          const SizedBox(width: 8),
          Text('$label: ', style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String status;
  final Color c1;
  final Color c2;
  const _StatusPill({required this.status, required this.c1, required this.c2});

  @override
  Widget build(BuildContext context) {
    final s = status.isEmpty ? '—' : status;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [c1.withOpacity(.18), c2.withOpacity(.18)]),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c2.withOpacity(.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.shield_rounded, size: 18),
          const SizedBox(width: 8),
          const Text('Status: ', style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
          Text(s, style: const TextStyle(fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

/// Light RTDB status pill using `.info/connected`
class _RtdbConnectionDot extends StatelessWidget {
  const _RtdbConnectionDot();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref('.info/connected').onValue,
      builder: (context, snap) {
        final connected = snap.data?.snapshot.value == true;
        final c = connected ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
        final label = connected ? 'Live' : 'Offline';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: c.withOpacity(.10),
            border: Border.all(color: c.withOpacity(.55)),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.circle, size: 8, color: c),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w800)),
          ]),
        );
      },
    );
  }
}

/*──────────────────────────── Polished charts ───────────────────────────*/

class _ChartCard extends StatelessWidget {
  final String title;
  final List<double> series;
  final List<double>? smoothSeries;
  final Color color;
  final String unit;
  final double? safeMin;
  final double? safeMax;
  final bool showRawGhost;

  const _ChartCard({
    required this.title,
    required this.series,
    required this.color,
    required this.unit,
    this.smoothSeries,
    this.safeMin,
    this.safeMax,
    this.showRawGhost = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final primary = smoothSeries ?? series;
    final has = primary.isNotEmpty;

    final minVal = has ? primary.reduce((a, b) => a < b ? a : b) : 0;
    final maxVal = has ? primary.reduce((a, b) => a > b ? a : b) : 0;
    final avgVal = has ? (primary.reduce((a, b) => a + b) / primary.length) : 0;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 180,
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  colors: [Colors.white, Colors.white.withOpacity(.94)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: has
                  ? _Sparkline(
                values: series,
                smooth: smoothSeries,
                stroke: color,
                bandMin: safeMin,
                bandMax: safeMax,
                trimPct: 0.02,
                showRaw: showRawGhost,
              )
                  : const Center(child: Text('No data')),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              _Stat(label: 'min', value: '${minVal.toStringAsFixed(2)}$unit'),
              _Stat(label: 'avg', value: '${avgVal.toStringAsFixed(2)}$unit'),
              _Stat(label: 'max', value: '${maxVal.toStringAsFixed(2)}$unit'),
              if (safeMin != null && safeMax != null)
                _Stat(label: 'safe', value: '${safeMin!.toStringAsFixed(0)}–${safeMax!.toStringAsFixed(0)}$unit'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8E0F5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ', style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _Sparkline extends StatelessWidget {
  final List<double> values;   // raw series (ghost if smooth provided)
  final List<double>? smooth;  // smoothed series (main line)
  final Color stroke;
  final double? bandMin;
  final double? bandMax;
  final double trimPct;
  final bool showRaw;

  const _Sparkline({
    super.key,
    required this.values,
    required this.stroke,
    this.smooth,
    this.bandMin,
    this.bandMax,
    this.trimPct = 0.02,
    this.showRaw = true,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SparkPainter(
        raw: values,
        primary: smooth ?? values,
        ghost: (smooth != null && showRaw) ? values : null,
        color: stroke,
        safeMin: bandMin,
        safeMax: bandMax,
        trimPct: trimPct,
      ),
      size: Size.infinite,
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> raw;
  final List<double> primary;     // main line
  final List<double>? ghost;      // faint underlay (raw)
  final Color color;
  final double? safeMin;
  final double? safeMax;
  final double trimPct;

  _SparkPainter({
    required this.raw,
    required this.primary,
    required this.color,
    this.ghost,
    this.safeMin,
    this.safeMax,
    this.trimPct = 0.02,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (primary.isEmpty || size.width <= 0 || size.height <= 0) return;

    // Downsample for clean stroke (≈ one point / 2px)
    List<double> _sample(List<double> src, int target) {
      if (src.length <= target) return src;
      final step = src.length / target;
      final out = <double>[];
      for (int i = 0; i < target; i++) {
        final a = (i * step).floor();
        final b = (((i + 1) * step).ceil()).clamp(a + 1, src.length);
        double sum = 0;
        for (int j = a; j < b; j++) sum += src[j];
        out.add(sum / (b - a));
      }
      return out;
    }

    final maxPoints = math.max(25, (size.width / 2).floor());
    final pSeries = _sample(primary, maxPoints);
    final gSeries = ghost == null ? null : _sample(ghost!, maxPoints);

    // Trim extremes and add headroom
    double _percentile(List<double> v, double p) {
      if (v.isEmpty) return 0;
      final s = [...v]..sort();
      final i = (p * (s.length - 1)).clamp(0.0, (s.length - 1).toDouble());
      final lo = i.floor(), hi = i.ceil();
      if (lo == hi) return s[lo];
      final t = i - lo;
      return s[lo] * (1 - t) + s[hi] * t;
    }

    final trim = trimPct.clamp(0.0, 0.2);
    double ymin = _percentile(pSeries, trim);
    double ymax = _percentile(pSeries, 1 - trim);
    if ((ymax - ymin).abs() < 1e-6) {
      ymin -= 0.5;
      ymax += 0.5;
    }
    final pad = (ymax - ymin) * 0.10;
    ymin -= pad;
    ymax += pad;

    double mapY(double v) {
      final h = size.height;
      final r = (ymax - ymin) == 0 ? 1.0 : (ymax - ymin);
      return h - ((v - ymin) / r) * (h * .92);
    }

    // Background bands & grid
    final bandA = Paint()..color = const Color(0xFFEEF2FF);
    final bandB = Paint()..color = const Color(0xFFF7F9FF);
    for (int i = 0; i < 6; i++) {
      final top = size.height * (i / 6);
      final rect = Rect.fromLTWH(0, top, size.width, size.height / 6);
      canvas.drawRect(rect, i.isEven ? bandA : bandB);
    }
    final grid = Paint()
      ..color = const Color(0xFFDDE6FF)
      ..strokeWidth = 1;
    for (int i = 1; i <= 3; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // Safe band
    if (safeMin != null && safeMax != null) {
      final yMin = mapY(safeMin!);
      final yMax = mapY(safeMax!);
      final rect = Rect.fromLTRB(0, yMax, size.width, yMin);
      final band = Paint()..color = const Color(0xFF10B981).withOpacity(.10);
      canvas.drawRect(rect, band);
    }

    Path _path(List<double> v) {
      final step = size.width / (v.length - 1);
      final p = Path()..moveTo(0, mapY(v.first));
      for (int i = 1; i < v.length; i++) {
        p.lineTo(i * step, mapY(v[i]));
      }
      return p;
    }

    // Ghost (raw)
    if (gSeries != null) {
      final gp = _path(gSeries);
      final gpPaint = Paint()
        ..color = color.withOpacity(.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..isAntiAlias = true;
      canvas.drawPath(gp, gpPaint);
    }

    // Main line
    final path = _path(pSeries);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..isAntiAlias = true;
    canvas.drawPath(path, stroke);

    // Fill
    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fill = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x29000000), Color(0x0A000000)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fill);

    // Latest dot
    final lastX = size.width;
    final lastY = mapY(pSeries.last);
    final dot = Paint()..color = color;
    canvas.drawCircle(Offset(lastX, lastY), 2.8, dot);
    canvas.drawCircle(Offset(lastX, lastY), 5.0, Paint()..color = color.withOpacity(.18));
  }

  @override
  bool shouldRepaint(covariant _SparkPainter other) =>
      other.raw != raw ||
          other.primary != primary ||
          other.color != color ||
          other.safeMin != safeMin ||
          other.safeMax != safeMax ||
          other.trimPct != trimPct ||
          other.ghost != ghost;
}
