// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — private_fare_estimator_service.dart
//
//  Purpose:
//  ✅ One shared inDrive-style private fare algorithm
//  ✅ Used by Private Booking, Route Result, and Hybrid screens
//  ✅ Keeps fare realistic for Lahore private rides
// ════════════════════════════════════════════════════════════════════════════

import 'dart:math';

class PrivateFareEstimate {
  final String vehicleType;
  final double distanceKm;
  final int timeMin;
  final int suggestedFare;
  final int minimumUserOffer;
  final int maximumUserOffer;

  const PrivateFareEstimate({
    required this.vehicleType,
    required this.distanceKm,
    required this.timeMin,
    required this.suggestedFare,
    required this.minimumUserOffer,
    required this.maximumUserOffer,
  });

  bool isOfferAllowed(int fare) {
    return fare >= minimumUserOffer && fare <= maximumUserOffer;
  }
}

class PrivateVehicleFareProfile {
  final String key;
  final int baseFare;
  final int perKmFare;
  final double perMinuteFare;
  final int minimumFare;
  final double averageSpeedKmh;

  const PrivateVehicleFareProfile({
    required this.key,
    required this.baseFare,
    required this.perKmFare,
    required this.perMinuteFare,
    required this.minimumFare,
    required this.averageSpeedKmh,
  });
}

class PrivateFareEstimatorService {
  PrivateFareEstimatorService._();

  // Lahore private-market style values.
  // Example: UCP → Iqbal Town Rickshaw usually lands around Rs. 500–600+
  // depending on exact pickup/drop, traffic and negotiation.
  static const Map<String, PrivateVehicleFareProfile> profiles = {
    'bike': PrivateVehicleFareProfile(
      key: 'Bike',
      baseFare: 150,
      perKmFare: 35,
      perMinuteFare: 4.5,
      minimumFare: 220,
      averageSpeedKmh: 30,
    ),
    'rickshaw': PrivateVehicleFareProfile(
      key: 'Rickshaw',
      baseFare: 220,
      perKmFare: 42,
      perMinuteFare: 5.0,
      minimumFare: 300,
      averageSpeedKmh: 20,
    ),
    'car': PrivateVehicleFareProfile(
      key: 'Car',
      baseFare: 320,
      perKmFare: 75,
      perMinuteFare: 6.0,
      minimumFare: 450,
      averageSpeedKmh: 25,
    ),
  };

  static PrivateVehicleFareProfile profileFor(String vehicleType) {
    final key = vehicleType.toLowerCase().trim();
    if (key.contains('bike') || key.contains('motor')) {
      return profiles['bike']!;
    }
    if (key.contains('rickshaw') || key.contains('رکشہ')) {
      return profiles['rickshaw']!;
    }
    if (key.contains('car') || key.contains('ride') || key.contains('گاڑی') || key.contains('کار')) {
      return profiles['car']!;
    }
    return profiles['rickshaw']!;
  }

  static int estimateMinutes({
    required String vehicleType,
    required double distanceKm,
  }) {
    final profile = profileFor(vehicleType);
    final safeKm = distanceKm <= 0 ? 1.0 : distanceKm;
    final minutes = (safeKm / profile.averageSpeedKmh * 60).round();
    return minutes.clamp(4, 120).toInt();
  }

  static PrivateFareEstimate estimate({
    required String vehicleType,
    required double distanceKm,
    int? estimatedMinutes,
    bool inSurgeZone = false,
    bool isPeakHour = false,
    bool isRain = false,
  }) {
    final profile = profileFor(vehicleType);
    final safeKm = distanceKm <= 0 ? 1.0 : distanceKm;
    final minutes = estimatedMinutes ?? estimateMinutes(
      vehicleType: profile.key,
      distanceKm: safeKm,
    );

    double fare = profile.baseFare +
        (safeKm * profile.perKmFare) +
        (minutes * profile.perMinuteFare);

    if (fare < profile.minimumFare) {
      fare = profile.minimumFare.toDouble();
    }

    // inDrive/Careem-like real-world pressure factors.
    if (isPeakHour) fare *= 1.12;
    if (inSurgeZone) fare *= 1.18;
    if (isRain) fare *= 1.10;

    final suggested = _roundToNearest10(fare);

    // User can negotiate like inDrive, but not unrealistically low/high.
    // Around 20–22% below suggested is acceptable; driver can still counter.
    final minOffer = max(profile.minimumFare, _roundToNearest10(suggested * 0.78));
    final maxOffer = _roundToNearest10(suggested * 1.35);

    return PrivateFareEstimate(
      vehicleType: profile.key,
      distanceKm: safeKm,
      timeMin: minutes,
      suggestedFare: suggested,
      minimumUserOffer: minOffer,
      maximumUserOffer: max(maxOffer, suggested),
    );
  }

  static int _roundToNearest10(num value) {
    return ((value / 10).round() * 10).toInt();
  }
}
