// lib/services/dss_compute.dart
import 'dart:math' as math;

double _num(v, double d) {
  if (v == null) return d;
  final n = (v is num) ? v.toDouble() : double.tryParse(v.toString());
  return n ?? d;
}

double _distToBand(double val, Map<String,double> band) {
  final min = band['min'] ?? 0, max = band['max'] ?? 0;
  if (val >= min && val <= max) return 0;
  if (val < min) return (min - val) / (min == 0 ? 1 : min);
  return (val - max) / (max == 0 ? 1 : max);
}

double _fuzzy(double x) {
  final mild = math.min(1, x/0.15);
  final mod = x<=0.15 ? 0 : math.min(1, (x-0.15)/0.20);
  final sev = x<=0.35 ? 0 : math.min(1, (x-0.35)/0.30);
  return 0.4*mild + 0.35*mod + 0.25*sev;
}

double _slopeFor(List<Map> tail, String key, double slopeNorm) {
  final y = tail.map((h)=> _num(h[key], 0)).toList();
  final m = y.length;
  if (m<3) return 0;
  final xbar = (m-1)/2.0;
  final ybar = y.reduce((a,b)=>a+b)/m;
  double num=0, den=0;
  for (int i=0;i<m;i++) { num += (i-xbar)*(y[i]-ybar); den += (i-xbar)*(i-xbar); }
  final slope = den==0?0:num/den;
  final norm = slopeNorm<=0?0.1:slopeNorm;
  return (slope.abs()/norm).clamp(0,1);
}

Map<String, dynamic> computePreview(
    List<Map> telemetry,
    Map<String,Map<String,double>> safe,
    Map<String,double> weights,
    Map<String,double> coeff,
    Map<String,double> ladder,
    ) {
  if (telemetry.isEmpty) return {'error':'No telemetry'};
  final latest = telemetry.last;
  final n = math.min(30, telemetry.length);
  final tail = telemetry.sublist(telemetry.length - n);

  final slopes = {
    'DO': _slopeFor(tail, 'do_mgL', coeff['slopeNorm'] ?? 0.1),
    'TEMP': _slopeFor(tail, 'temp_c', coeff['slopeNorm'] ?? 0.1),
    'PH': _slopeFor(tail, 'ph', coeff['slopeNorm'] ?? 0.1),
    'TDS': _slopeFor(tail, 'tds_ppm', coeff['slopeNorm'] ?? 0.1),
    'SAL': _slopeFor(tail, 'sal_ppt', coeff['slopeNorm'] ?? 0.1),
    'NH3': _slopeFor(tail, 'nh3_mgL', coeff['slopeNorm'] ?? 0.1),
    'NO2': _slopeFor(tail, 'no2_mgL', coeff['slopeNorm'] ?? 0.1),
    'NO3': _slopeFor(tail, 'no3_mgL', coeff['slopeNorm'] ?? 0.1),
  };

  final params = {
    'DO': _num(latest['do_mgL'], 0),
    'TEMP': _num(latest['temp_c'], 0),
    'PH': _num(latest['ph'], 0),
    'TDS': _num(latest['tds_ppm'], 0),
    'SAL': _num(latest['sal_ppt'], 0),
    'NH3': _num(latest['nh3_mgL'], 0),
    'NO2': _num(latest['no2_mgL'], 0),
    'NO3': _num(latest['no3_mgL'], 0),
  };

  final risks = <String,double>{};
  params.forEach((k,val){
    final d = _distToBand(val, safe[k] ?? {'min':0,'max':0});
    final r = ((coeff['alpha'] ?? 0.7) * _fuzzy(d) +
        (coeff['beta']  ?? 0.2) * (slopes[k] ?? 0) +
        (coeff['gamma'] ?? 0.1) * 0).clamp(0,1);
    risks[k] = r.toDouble();
  });

  final weighted = risks.entries.fold<double>(0, (a,e)=> a + (weights[e.key] ?? 0)*e.value);
  final maxGate = (risks.values.isEmpty?0: risks.values.reduce(math.max)) * (coeff['maxGateK'] ?? 0.4);
  final R = math.max(weighted, maxGate);

  String level = 'GREEN';
  if (R >= (ladder['red'] ?? 0.75)) level = 'RED';
  else if (R >= (ladder['orange'] ?? 0.5)) level = 'ORANGE';
  else if (R >= (ladder['yellow'] ?? 0.25)) level = 'YELLOW';

  final drivers = risks.entries.where((e)=> e.value>0.5).toList()
    ..sort((a,b)=> b.value.compareTo(a.value));

  return {'R': double.parse(R.toStringAsFixed(3)), 'level': level, 'drivers': drivers.map((e)=>e.key).toList(), 'latestTs': latest['ts']};
}
