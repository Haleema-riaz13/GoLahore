// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — ai_prediction_service.dart
//
//  Purpose:
//  ✅ Loads fare_model.tflite, time_model.tflite, and model_metadata.json
//  ✅ Predicts AI fare and travel time on-device
//  ✅ Keeps app safe with rule-based fallback if model/assets fail
//
//  Place in: lib/services/ai_prediction_service.dart
// ════════════════════════════════════════════════════════════════════════════

import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class AiPredictionResult {
  final double predictedFare;
  final double predictedTimeMinutes;
  final bool fromModel;

  const AiPredictionResult({
    required this.predictedFare,
    required this.predictedTimeMinutes,
    this.fromModel = true,
  });

  int get fareRs => predictedFare.round().clamp(0, 999999).toInt();
  int get timeMin => predictedTimeMinutes.round().clamp(1, 9999).toInt();

  String get timeString {
    final min = timeMin;
    if (min < 60) return '$min min';
    final h = min ~/ 60;
    final m = min % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
}

class AiPredictionService {
  AiPredictionService._internal();

  static final AiPredictionService instance = AiPredictionService._internal();

  Interpreter? _fareInterpreter;
  Interpreter? _timeInterpreter;

  List<String> _modeClasses = <String>[];
  List<String> _weatherClasses = <String>[];
  List<String> _timeClasses = <String>[];
  List<double> _scalerMean = <double>[];
  List<double> _scalerScale = <double>[];

  bool _isLoaded = false;
  bool _isLoading = false;

  bool get isLoaded => _isLoaded;

  Future<void> loadModels() async {
    if (_isLoaded || _isLoading) return;
    _isLoading = true;

    try {
      _fareInterpreter = await _loadInterpreter('assets/models/fare_model.tflite');
      _timeInterpreter = await _loadInterpreter('assets/models/time_model.tflite');

      final metadataString = await rootBundle.loadString(
        'assets/models/model_metadata.json',
      );
      final metadata = jsonDecode(metadataString) as Map<String, dynamic>;

      _modeClasses = List<String>.from(metadata['mode_classes'] as List);
      _weatherClasses = List<String>.from(metadata['weather_classes'] as List);
      _timeClasses = List<String>.from(metadata['time_classes'] as List);

      _scalerMean = (metadata['scaler_mean'] as List)
          .map((e) => (e as num).toDouble())
          .toList();

      _scalerScale = (metadata['scaler_scale'] as List)
          .map((e) => (e as num).toDouble())
          .toList();

      _isLoaded = _fareInterpreter != null &&
          _timeInterpreter != null &&
          _scalerMean.length >= 6 &&
          _scalerScale.length >= 6;
    } catch (e) {
      _isLoaded = false;
      // App must continue working even if AI assets are missing.
      // ignore: avoid_print
      print('AI model loading failed: $e');
    } finally {
      _isLoading = false;
    }
  }

  Future<Interpreter> _loadInterpreter(String assetPath) async {
    try {
      return await Interpreter.fromAsset(assetPath);
    } catch (_) {
      final cleanedPath = assetPath.replaceFirst('assets/', '');
      return Interpreter.fromAsset(cleanedPath);
    }
  }

  Future<AiPredictionResult> predict({
    required double distanceKm,
    required String mode,
    required String weather,
    required String timeOfDay,
    required double headwayMin,
    required double walkTimeMin,
  }) async {
    await loadModels();

    // Current TFLite metadata has public transport classes only. Private modes
    // must use the rule-based estimator, otherwise Bike/Car/Rickshaw get mapped
    // to qingqi_van and fare/time becomes inaccurate.
    if (_isPrivateMode(mode)) {
      return _fallbackPrediction(
        distanceKm: distanceKm,
        mode: mode,
        weather: weather,
        timeOfDay: timeOfDay,
        headwayMin: headwayMin,
        walkTimeMin: walkTimeMin,
      );
    }

    if (!_isLoaded || _fareInterpreter == null || _timeInterpreter == null) {
      return _fallbackPrediction(
        distanceKm: distanceKm,
        mode: mode,
        weather: weather,
        timeOfDay: timeOfDay,
        headwayMin: headwayMin,
        walkTimeMin: walkTimeMin,
      );
    }

    try {
      final modeCode = _encodeValue(_normalizeMode(mode), _modeClasses);
      final weatherCode = _encodeValue(_normalizeWeather(weather), _weatherClasses);
      final timeCode = _encodeValue(_normalizeTimeOfDay(timeOfDay), _timeClasses);

      final rawInput = <double>[
        distanceKm <= 0 ? 1.0 : distanceKm,
        modeCode.toDouble(),
        weatherCode.toDouble(),
        timeCode.toDouble(),
        headwayMin < 0 ? 0.0 : headwayMin,
        walkTimeMin < 0 ? 0.0 : walkTimeMin,
      ];

      final scaledInput = _scaleInput(rawInput);
      final input = <List<double>>[scaledInput];

      final fareOutput = List.generate(1, (_) => List<double>.filled(1, 0.0));
      final timeOutput = List.generate(1, (_) => List<double>.filled(1, 0.0));

      _fareInterpreter!.run(input, fareOutput);
      _timeInterpreter!.run(input, timeOutput);

      var fare = fareOutput[0][0];
      var time = timeOutput[0][0];

      if (fare.isNaN || fare.isInfinite || fare < 0) fare = 0;
      if (time.isNaN || time.isInfinite || time < 1) time = 1;

      return AiPredictionResult(
        predictedFare: fare,
        predictedTimeMinutes: time,
        fromModel: true,
      );
    } catch (e) {
      // ignore: avoid_print
      print('AI prediction failed, fallback used: $e');
      return _fallbackPrediction(
        distanceKm: distanceKm,
        mode: mode,
        weather: weather,
        timeOfDay: timeOfDay,
        headwayMin: headwayMin,
        walkTimeMin: walkTimeMin,
      );
    }
  }

  int _encodeValue(String value, List<String> classes) {
    final cleaned = value.toLowerCase().trim();
    for (int i = 0; i < classes.length; i++) {
      if (classes[i].toLowerCase().trim() == cleaned) return i;
    }
    return 0;
  }

  List<double> _scaleInput(List<double> input) {
    final scaled = <double>[];
    for (int i = 0; i < input.length; i++) {
      final mean = i < _scalerMean.length ? _scalerMean[i] : 0.0;
      final scale = i < _scalerScale.length && _scalerScale[i] != 0
          ? _scalerScale[i]
          : 1.0;
      scaled.add((input[i] - mean) / scale);
    }
    return scaled;
  }

  bool _isPrivateMode(String mode) {
    final m = mode.toLowerCase().trim();
    return m.contains('rickshaw') ||
        m.contains('bike') ||
        m.contains('car') ||
        m.contains('ride') ||
        m.contains('private');
  }

  String _normalizeMode(String mode) {
    final m = mode.toLowerCase().trim();
    if (m.contains('metro')) return 'metro_bus';
    if (m.contains('orange')) return 'orange_line';
    if (m.contains('electric')) return 'electric_bus';
    if (m.contains('speedo')) return 'speedo_bus';
    if (m.contains('feeder')) return 'feeder_bus';
    if (m.contains('qingqi') || m.contains('chingchi') || m.contains('van')) {
      return 'qingqi_van';
    }
    if (m.contains('walk')) return 'feeder_bus';
    if (m.contains('rickshaw') || m.contains('bike') || m.contains('car')) {
      return 'qingqi_van';
    }
    return m.isEmpty ? 'metro_bus' : m;
  }

  String _normalizeWeather(String weather) {
    final w = weather.toLowerCase().trim();
    if (w.contains('rain') || w.contains('storm') || w.contains('drizzle')) {
      return 'rain';
    }
    return 'clear';
  }

  String _normalizeTimeOfDay(String timeOfDay) {
    final t = timeOfDay.toLowerCase().trim();
    if (t.contains('night')) return 'night';
    if (t.contains('evening')) return 'evening';
    if (t.contains('afternoon')) return 'afternoon';
    return 'morning';
  }

  AiPredictionResult _fallbackPrediction({
    required double distanceKm,
    required String mode,
    required String weather,
    required String timeOfDay,
    required double headwayMin,
    required double walkTimeMin,
  }) {
    final m = mode.toLowerCase();
    final w = _normalizeWeather(weather);
    final t = _normalizeTimeOfDay(timeOfDay);
    final km = distanceKm <= 0 ? 1.0 : distanceKm;

    double fare;
    double speedKmph;

    if (m.contains('metro')) {
      fare = 35;
      speedKmph = 22;
    } else if (m.contains('orange')) {
      fare = 25 + (km * 2.0);
      speedKmph = 28;
    } else if (m.contains('electric')) {
      fare = 20;
      speedKmph = 18;
    } else if (m.contains('speedo') || m.contains('feeder')) {
      fare = 20;
      speedKmph = 16;
    } else if (m.contains('qingqi') || m.contains('van')) {
      fare = 35 + (km * 10.0);
      speedKmph = 14;
    } else if (m.contains('rickshaw')) {
      fare = 90 + (km * 45.0);
      if (fare < 180) fare = 180;
      speedKmph = 18;
    } else if (m.contains('bike')) {
      fare = 55 + (km * 28.0);
      if (fare < 120) fare = 120;
      speedKmph = 25;
    } else if (m.contains('car') || m.contains('ride')) {
      fare = 180 + (km * 65.0);
      if (fare < 300) fare = 300;
      speedKmph = 22;
    } else {
      fare = 30 + (km * 8.0);
      speedKmph = 16;
    }

    var time = (km / speedKmph) * 60;
    time += headwayMin > 0 ? headwayMin / 2 : 0;
    time += walkTimeMin > 0 ? walkTimeMin : 0;

    if (w == 'rain') {
      fare *= 1.05;
      time *= 1.20;
    }
    if (t == 'evening') time *= 1.15;
    if (t == 'night') {
      fare *= 1.05;
      time *= 1.10;
    }

    return AiPredictionResult(
      predictedFare: fare,
      predictedTimeMinutes: time < 1 ? 1 : time,
      fromModel: false,
    );
  }

  void close() {
    _fareInterpreter?.close();
    _timeInterpreter?.close();
    _fareInterpreter = null;
    _timeInterpreter = null;
    _isLoaded = false;
  }
}
