// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — rush_predictor_service.dart
//
//  Crowdsourced Traffic & Crowd Density Predictor
//
//  Purpose:
//  ✅ Predicts Lahore route rush/crowd level using a lightweight AI scoring model
//  ✅ Uses time of day, weekday/weekend, mode, rain, route duration, walking,
//     known Lahore busy corridors, and optional community traffic reports
//  ✅ Works fully offline; community reports can be plugged in later
//
//  Place in: lib/services/rush_predictor_service.dart
// ════════════════════════════════════════════════════════════════════════════

import 'dart:math';

class RushPrediction {
  final int rushPercent;
  final String level;
  final String message;
  final bool shouldAvoid;
  final List<String> reasons;

  const RushPrediction({
    required this.rushPercent,
    required this.level,
    required this.message,
    required this.shouldAvoid,
    required this.reasons,
  });

  bool get isHigh => level == 'High';
  bool get isModerate => level == 'Moderate';
  bool get isLow => level == 'Low';
}

class RushPredictorService {
  RushPredictorService._();

  // Lahore-wide local rush/crowd coverage dataset.
  // This is intentionally broad so even custom source/destination names feel real.
  static const List<_RushArea> _busyAreas = [
    _RushArea('Shahdara', ['shahdara', 'shahdra', 'shahdara terminal'], 12),
    _RushArea('Azadi Chowk / Minar-e-Pakistan', ['azadi', 'minar', 'bhatti', 'badami bagh'], 11),
    _RushArea('GPO / Mall Road', ['gpo', 'mall road', 'lahore high court', 'anarkali'], 12),
    _RushArea('Chauburji', ['chauburji', 'chowburji'], 9),
    _RushArea('MAO / Civil Secretariat', ['mao', 'civil secretariat', 'secretariat'], 9),
    _RushArea('Ichra / Muslim Town', ['ichra', 'muslim town', 'canal'], 12),
    _RushArea('Kalma Chowk / Liberty', ['kalma', 'liberty', 'gulberg', 'mm alam'], 14),
    _RushArea('Barkat Market / Garden Town', ['barkat', 'garden town', 'faisal town'], 10),
    _RushArea('Model Town / Township', ['model town', 'township', 'akbar chowk'], 10),
    _RushArea('Thokar / Johar Town', ['thokar', 'johar', 'emporium', 'expo', 'wapda town'], 14),
    _RushArea('UCP / Faisal Town', ['ucp', 'university of central punjab', 'faisal town'], 10),
    _RushArea('DHA / Airport / Cantt', ['dha', 'airport', 'cantt', 'cavalry', 'askari'], 11),
    _RushArea('Raiwind / Adda Plot', ['raiwind', 'adda plot', 'bahria', 'valencia'], 9),
    _RushArea('Gajjumata / Chungi Amar Sidhu', ['gajjumata', 'chungi', 'amar sidhu', 'youhanabad'], 12),
    _RushArea('Canal Road Corridor', ['canal road', 'canal bank', 'campus bridge', 'pu'], 14),
    _RushArea('Orange Line Corridor', ['orange line', 'ali town', 'dera gujran', 'salahuddin road'], 10),
    _RushArea('Metro Bus Corridor', ['metro bus', 'metro station', 'brt'], 10),
  ];

  static RushPrediction predictRush({
    required String mode,
    required String source,
    required String destination,
    required int timeMinutes,
    required int fareRs,
    required double walkKm,
    bool isRain = false,
    int recentTrafficReports = 0,
    String routeText = '',
  }) {
    int score = 12;
    final reasons = <String>[];

    final now = DateTime.now();
    final hour = now.hour;
    final weekday = now.weekday; // 1 = Monday, 7 = Sunday

    final m = mode.toLowerCase();
    final fullText = [
      source,
      destination,
      routeText,
      mode,
    ].join(' ').toLowerCase();

    // Peak hours in Lahore.
    if (hour >= 7 && hour <= 10) {
      score += 30;
      reasons.add('Morning peak hour');
    } else if (hour >= 16 && hour <= 19) {
      score += 35;
      reasons.add('Evening peak hour');
    } else if (hour >= 12 && hour <= 15) {
      score += 10;
      reasons.add('Afternoon city traffic');
    } else if (hour >= 22 || hour <= 5) {
      score -= 8;
      reasons.add('Off-peak time');
    }

    // Weekdays are normally busier than weekends.
    if (weekday >= 1 && weekday <= 5) {
      score += 12;
      reasons.add('Weekday traffic');
    } else {
      score -= 6;
      reasons.add('Weekend usually lighter');
    }

    // Mode-wise crowd/traffic tendency.
    if (m.contains('metro')) {
      score += 18;
      reasons.add('Metro can be crowded');
    } else if (m.contains('orange')) {
      score += 16;
      reasons.add('Orange Line can be crowded');
    } else if (m.contains('speedo') || m.contains('feeder')) {
      score += 12;
      reasons.add('Bus route may be busy');
    } else if (m.contains('electric')) {
      score += 10;
      reasons.add('Electric Bus moderate rush');
    } else if (m.contains('qingqi') || m.contains('van')) {
      score += 14;
      reasons.add('Local connector rush');
    } else if (m.contains('rickshaw') || m.contains('car') || m.contains('bike')) {
      score += 8;
      reasons.add('Road traffic affected');
    }

    // Lahore area/corridor dataset.
    _RushArea? matchedArea;
    for (final area in _busyAreas) {
      if (area.matches(fullText)) {
        matchedArea = area;
        break;
      }
    }
    if (matchedArea != null) {
      score += matchedArea.weight;
      reasons.add('${matchedArea.name} rush zone');
    }

    // Rain increases both road delay and public crowding.
    if (isRain) {
      score += 15;
      reasons.add('Rain impact');
    }

    // Plug community report counts here when report querying is available.
    if (recentTrafficReports > 0) {
      final reportScore = min(recentTrafficReports * 10, 30);
      score += reportScore;
      reasons.add('$recentTrafficReports recent report(s)');
    }

    if (timeMinutes >= 65) {
      score += 8;
      reasons.add('Long travel time');
    } else if (timeMinutes <= 20) {
      score -= 4;
    }

    if (walkKm >= 1.2) {
      score -= 5;
      reasons.add('Walking avoids crowd');
    }

    score = score.clamp(0, 100);

    if (score >= 70) {
      return RushPrediction(
        rushPercent: score,
        level: 'High',
        message: 'High rush expected. Consider alternate or hybrid route.',
        shouldAvoid: true,
        reasons: reasons.take(3).toList(),
      );
    }

    if (score >= 40) {
      return RushPrediction(
        rushPercent: score,
        level: 'Moderate',
        message: 'Moderate rush expected. Route is usable but may be busy.',
        shouldAvoid: false,
        reasons: reasons.take(3).toList(),
      );
    }

    return RushPrediction(
      rushPercent: score,
      level: 'Low',
      message: 'Low rush expected. Good route right now.',
      shouldAvoid: false,
      reasons: reasons.take(3).toList(),
    );
  }
}

class _RushArea {
  final String name;
  final List<String> keywords;
  final int weight;

  const _RushArea(this.name, this.keywords, this.weight);

  bool matches(String text) {
    for (final k in keywords) {
      if (text.contains(k)) return true;
    }
    return false;
  }
}
