// lib/models/defaults.dart
class Defaults {
  static Map<String, Map<String, double>> safe = {
    'DO': {'min': 5.0, 'max': 9.0},
    'TEMP': {'min': 26, 'max': 32},
    'PH': {'min': 6.5, 'max': 8.5},
    'TDS': {'min': 50, 'max': 1000},
    'SAL': {'min': 0, 'max': 5},
    'NH3': {'min': 0, 'max': 0.02},
    'NO2': {'min': 0, 'max': 0.2},
    'NO3': {'min': 0, 'max': 50},
  };

  static Map<String, double> weights = {
    'DO': 0.30, 'NH3': 0.20, 'TEMP': 0.15, 'PH': 0.15,
    'SAL': 0.10, 'NO2': 0.05, 'NO3': 0.05, 'TDS': 0.05,
  };

  static Map<String, double> coeff = {
    'alpha': 0.7, 'beta': 0.2, 'gamma': 0.1, 'slopeNorm': 0.1, 'maxGateK': 0.4,
  };

  static Map<String, double> ladder = {
    'yellow': 0.25, 'orange': 0.50, 'red': 0.75,
  };

  static Map<String, int> hyst = {
    'yellowDebounceSec': 180, 'orangeDebounceSec': 120, 'orangeLatchSec': 300, 'redLatchSec': 600,
  };
}
