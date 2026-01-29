// lib/widgets/telemetry_chart.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

class TelemetryChart extends StatelessWidget {
  final List<Map> telemetry;
  const TelemetryChart({super.key, required this.telemetry});

  @override
  Widget build(BuildContext context) {
    final data = telemetry.map((t)=> ({
      'x': DateTime.fromMillisecondsSinceEpoch((t['ts'] as num).toInt()),
      'do': _n(t['do_mgL']),
      'temp': _n(t['temp_c']),
      'ph': _n(t['ph']),
    })).toList();

    return SizedBox(
      height: 260,
      child: LineChart(
        LineChartData(
          gridData: FlGridData(show: true),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true, interval: 5,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i<0 || i>=data.length) return const SizedBox.shrink();
                  return Text(DateFormat.Hm().format(data[i]['x'] as DateTime), style: const TextStyle(fontSize: 10));
                },
              ),
            ),
            leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true)),
            rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          lineTouchData: LineTouchData(enabled: true),
          borderData: FlBorderData(show: true),
          minX: 0, maxX: (data.isEmpty?0:data.length-1).toDouble(),
          lineBarsData: [
            _line(data.map((e)=> e['do'] as double).toList()),
            _line(data.map((e)=> e['temp'] as double).toList()),
            _line(data.map((e)=> e['ph'] as double).toList()),
          ],
        ),
      ),
    );
  }

  static double _n(v) {
    if (v == null) return double.nan;
    final n = (v is num) ? v.toDouble() : double.tryParse(v.toString());
    return n ?? double.nan;
  }

  LineChartBarData _line(List<double> series) {
    final spots = <FlSpot>[];
    for (int i=0;i<series.length;i++) {
      final y = series[i];
      if (y.isNaN) continue;
      spots.add(FlSpot(i.toDouble(), y));
    }
    return LineChartBarData(spots: spots, isCurved: true, barWidth: 2, dotData: FlDotData(show: false));
  }
}
