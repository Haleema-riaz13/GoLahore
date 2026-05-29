// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — search_routes_screen.dart  [COMPLETE UPDATED]
//
//  ✅ Use My Current Location now uses real GPS + Haversine nearest stop
//  ✅ Firebase sync auto-adds ALL transport collections:
//     Metro, Orange Line, Electric Bus, Feeder Bus, Qingqi/Van, Speedo Bus
//  ✅ Speedo terminals are added from Firebase automatically
//  ✅ Missing lat/lng are auto-geocoded once and cached locally
//  ✅ Best-effort Firestore write-back for missing coordinates
//     (works only if your Firestore rules allow client update)
//  ✅ Autocomplete uses merged _allLocations, so all Firebase stops appear
//  ✅ RouteResultScreen receives real GPS lat/lng when using current location
// ════════════════════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/weather_service.dart';
import '../services/ai_shield_service.dart';
import 'community_report_screen.dart';
import 'help_support_screen.dart';
import 'hybrid_transport_routes_screen.dart';
import 'map_screen.dart';
import 'private_transport_booking_screen.dart';
import 'public_transport_routes_screen.dart';
import 'route_result_screen.dart';
import 'safety_mode_screen.dart';
import 'saved_routes_screen.dart';
import 'transport_mode_screen.dart';
import 'travel_history_screen.dart';

// ══════════════════════════════════════════════════════════════════════
//  LOCATION MODEL
// ══════════════════════════════════════════════════════════════════════

class _Location {
  final String name;
  final List<String> aliases;
  final double? lat;
  final double? lng;
  final List<String> modes;

  const _Location({
    required this.name,
    required this.aliases,
    this.lat,
    this.lng,
    required this.modes,
  });

  _Location copyWith({
    String? name,
    List<String>? aliases,
    double? lat,
    double? lng,
    List<String>? modes,
  }) {
    return _Location(
      name: name ?? this.name,
      aliases: aliases ?? this.aliases,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      modes: modes ?? this.modes,
    );
  }
}

class _PendingFirestoreCoordinateUpdate {
  final String collection;
  final String docId;
  final String latField;
  final String lngField;
  final double lat;
  final double lng;

  const _PendingFirestoreCoordinateUpdate({
    required this.collection,
    required this.docId,
    required this.latField,
    required this.lngField,
    required this.lat,
    required this.lng,
  });
}

// ══════════════════════════════════════════════════════════════════════
//  BUILT-IN OFFLINE LOCATIONS — FULL LAHORE COVERAGE
//
//  185 stops covering ALL transport modes across Lahore:
//  ✅ Metro Bus — 27 stations (Shahdara ↔ Gajjumata)
//  ✅ Orange Line — 26 stations (Ali Town ↔ Dera Gujran)
//  ✅ Electric Bus — 77 stops (6 routes: Green Town, Raiwind, DHA, etc.)
//  ✅ Feeder Bus — 22 routes (major hubs: Shahdara, Thokar, Gajjumata, etc.)
//  ✅ Speedo Bus — 40 routes (inter-city Lahore coverage)
//  ✅ Qingqi/Van — 182 routes (local lanes and University routes)
//
//  Coverage: North (Shahdara, Kala Shah Kaku) ↔ South (Raiwind, Valencia)
//            East (Wagah, Dera Gujran) ↔ West (Green Town, Bahria Town)
//  This is BOTH the offline fallback AND merged with Firebase on startup.
// ══════════════════════════════════════════════════════════════════════

const List<_Location> _kAllLocations = [
  _Location(name: 'Abid Market', lat: 31.5368, lng: 74.2938, modes: ['Electric Bus'], aliases: ['Abid Market Stop']),
  _Location(name: 'Adda Plot (Thokar Bypass)', lat: 31.3698, lng: 74.2688, modes: ['Electric Bus'], aliases: ['Adda Plot Stop', 'Thokar Bypass']),
  _Location(name: 'Akbar Chowk', lat: 31.4888, lng: 74.2458, modes: ['Electric Bus'], aliases: ['Akbar Chowk Township', 'Township Entry']),
  _Location(name: 'Ali Town Terminal', lat: 31.4455, lng: 74.2735, modes: ['Orange Line'], aliases: ['Ali Town', 'Ali Town OLMT', 'Southern Terminus']),
  _Location(name: 'Allama Iqbal International Airport', lat: 31.5218, lng: 74.4038, modes: ['Speedo Bus', 'Qingqi/Van'], aliases: ['Airport', 'AIIAP', 'Lahore Airport']),
  _Location(name: 'Anarkali', lat: 31.5682, lng: 74.3582, modes: ['Orange Line', 'Qingqi/Van'], aliases: ['Anarkali Bazaar', 'Anarkali OL Station']),
  _Location(name: 'Anarkali Bazaar', lat: 31.57, lng: 74.358, modes: ['Qingqi/Van'], aliases: ['Anarkali Market', 'Hall Road nearby']),
  _Location(name: 'Askari 10', lat: 31.509, lng: 74.422, modes: ['Qingqi/Van'], aliases: ['Askari 10 Colony']),
  _Location(name: 'Atari Saroba', lat: 31.4845, lng: 74.347, modes: ['Metro Bus'], aliases: ['Atari Saroba Metro']),
  _Location(name: 'Awan Town', lat: 31.494, lng: 74.3175, modes: ['Orange Line'], aliases: ['Awan Town Station', 'Awan Town Colony']),
  _Location(name: 'Azadi Chowk', lat: 31.5998, lng: 74.3188, modes: ['Metro Bus', 'Feeder Bus'], aliases: ['Azadi Chowk Metro', 'Minar-e-Pakistan area']),
  _Location(name: 'Babu Sabu Interchange', lat: 31.628, lng: 74.328, modes: ['Feeder Bus'], aliases: ['Babu Sabu', 'Ring Road Babu Sabu']),
  _Location(name: 'Badami Bagh Bus Terminal', lat: 31.584, lng: 74.36, modes: ['Feeder Bus'], aliases: ['Badami Bagh', 'Badami Bagh Terminal']),
  _Location(name: 'Bagh-e-Jinnah (Lawrence Garden)', lat: 31.5518, lng: 74.3088, modes: ['Electric Bus'], aliases: ['Bagh-e-Jinnah', 'Lawrence Garden']),
  _Location(name: 'Baghbanpura', lat: 31.5888, lng: 74.3958, modes: ['Electric Bus', 'Orange Line'], aliases: ['Bagh Ban Pura', 'Baghbanpura Station']),
  _Location(name: 'Baghbanpura Station', lat: 31.595, lng: 74.398, modes: ['Speedo Bus', 'Feeder Bus'], aliases: ['Baghbanpura Speedo']),
  _Location(name: 'Bahria Town Gate', lat: 31.4378, lng: 74.2698, modes: ['Electric Bus', 'Feeder Bus'], aliases: ['Bahria Town Entry', 'Bahria Town Main Gate', 'Bahria Town']),
  _Location(name: 'Barkat Market', lat: 31.5178, lng: 74.3288, modes: ['Feeder Bus', 'Qingqi/Van'], aliases: ['Barkat Market Stop']),
  _Location(name: 'Bedian Road Chowk', lat: 31.4458, lng: 74.2848, modes: ['Electric Bus'], aliases: ['Bedian Chowk', 'Bedian Road Chowk Stop']),
  _Location(name: 'Bhatti Chowk', lat: 31.5935, lng: 74.3205, modes: ['Metro Bus', 'Feeder Bus', 'Qingqi/Van'], aliases: ['Bhatti Gate', 'Bhatti Chowk BRT']),
  _Location(name: 'Bund Road', lat: 31.5228, lng: 74.3418, modes: ['Orange Line'], aliases: ['Bund Road OL Station']),
  _Location(name: 'Campus Bridge (PU)', lat: 31.5098, lng: 74.2668, modes: ['Electric Bus'], aliases: ['PU Campus Bridge', 'Punjab University Bridge']),
  _Location(name: 'Canal', lat: 31.549, lng: 74.328, modes: ['Metro Bus', 'Feeder Bus'], aliases: ['Canal Station', 'Canal Metro']),
  _Location(name: 'Canal Bank (Model Town Link)', lat: 31.5168, lng: 74.3468, modes: ['Electric Bus'], aliases: ['Canal Bank Model Town', 'Model Town Link Canal']),
  _Location(name: 'Canal Bank Road', lat: 31.4538, lng: 74.2948, modes: ['Electric Bus'], aliases: ['Canal Bank', 'Canal Bank Road Stop']),
  _Location(name: 'Canal Road (Bund Road Chowk)', lat: 31.5538, lng: 74.3808, modes: ['Electric Bus'], aliases: ['Bund Road Chowk Canal', 'Bund Road Intersection']),
  _Location(name: 'Canal Road (Hussain Chowk)', lat: 31.5358, lng: 74.3628, modes: ['Electric Bus'], aliases: ['Hussain Chowk Canal Road', 'Hussain Chowk']),
  _Location(name: 'Canal Road (Thokar)', lat: 31.4608, lng: 74.2898, modes: ['Electric Bus'], aliases: ['Canal Road Thokar Stop']),
  _Location(name: 'Canal View', lat: 31.4655, lng: 74.2932, modes: ['Orange Line'], aliases: ['Canal View OLMT']),
  _Location(name: 'Cavalry Ground', lat: 31.525, lng: 74.385, modes: ['Qingqi/Van'], aliases: ['Cavalry Ground Cantt']),
  _Location(name: 'Charing Cross', lat: 31.5458, lng: 74.3028, modes: ['Electric Bus'], aliases: ['CC Stop', 'Charing Cross Mall Road']),
  _Location(name: 'Chauburji', lat: 31.5495, lng: 74.3635, modes: ['Orange Line'], aliases: ['Chauburji Station', 'Chauburji OL']),
  _Location(name: 'Chungi Amar Sidhu', lat: 31.4975, lng: 74.344, modes: ['Electric Bus', 'Metro Bus', 'Feeder Bus'], aliases: ['Amar Sidhu Chungi', 'Chungi Amar Sidhu Metro']),
  _Location(name: 'Civil Secretariat', lat: 31.5828, lng: 74.3225, modes: ['Metro Bus', 'Qingqi/Van'], aliases: ['Civil Secretariat Metro']),
  _Location(name: 'Club Chowk', lat: 31.5578, lng: 74.3148, modes: ['Electric Bus'], aliases: ['Club Road Stop', 'Gymkhana Chowk']),
  _Location(name: 'Cooper Store', lat: 31.592, lng: 74.372, modes: ['Speedo Bus'], aliases: ['Cooper Store Stop']),
  _Location(name: 'DHA Phase 1 Chowk', lat: 31.4698, lng: 74.3058, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['DHA Phase 1', 'Defence Phase 1']),
  _Location(name: 'DHA Phase 2', lat: 31.482, lng: 74.312, modes: ['Qingqi/Van'], aliases: ['Defence Phase 2']),
  _Location(name: 'DHA Phase 3', lat: 31.472, lng: 74.305, modes: ['Qingqi/Van'], aliases: ['Defence Phase 3']),
  _Location(name: 'DHA Phase 4', lat: 31.465, lng: 74.298, modes: ['Qingqi/Van'], aliases: ['Defence Phase 4']),
  _Location(name: 'DHA Phase 7', lat: 31.44, lng: 74.282, modes: ['Qingqi/Van'], aliases: ['Defence Phase 7']),
  _Location(name: 'DHA Phase 8', lat: 31.432, lng: 74.275, modes: ['Qingqi/Van'], aliases: ['Defence Phase 8']),
  _Location(name: 'Daroghawala', lat: 31.628, lng: 74.38, modes: ['Speedo Bus'], aliases: ['Daroghawala Terminal', 'Daroghawala Bus Stand']),
  _Location(name: 'Data Darbar', lat: 31.5658, lng: 74.3312, modes: ['Qingqi/Van', 'Feeder Bus'], aliases: ['Data Ganj Bakhsh', 'Data Darbar Shrine']),
  _Location(name: 'Defence Mor', lat: 31.495, lng: 74.348, modes: ['Speedo Bus'], aliases: ['Defence Mor Stop']),
  _Location(name: 'Defence Phase 5', lat: 31.4618, lng: 74.2988, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['DHA Phase 5', 'DHA Phase 5 Stop']),
  _Location(name: 'Defence Phase 6', lat: 31.4538, lng: 74.2918, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['DHA Phase 6 Stop', 'DHA Phase 6']),
  _Location(name: 'Depot Chowk', lat: 31.558, lng: 74.418, modes: ['Speedo Bus'], aliases: ['Depot Chowk Baghbanpura']),
  _Location(name: 'Dera Gujran Terminal', lat: 31.6192, lng: 74.4258, modes: ['Orange Line'], aliases: ['Dera Gujran', 'Northern Terminus']),
  _Location(name: 'Dharampura', lat: 31.565, lng: 74.402, modes: ['Feeder Bus', 'Speedo Bus'], aliases: ['Dharampura Stop']),
  _Location(name: 'Dullu Khurd', lat: 31.4645, lng: 74.3515, modes: ['Metro Bus'], aliases: ['Dullu Khurd Metro']),
  _Location(name: 'Emporium Mall', lat: 31.4882, lng: 74.3178, modes: ['Qingqi/Van'], aliases: ['Emporium Lahore']),
  _Location(name: 'Expo Centre Lahore', lat: 31.4868, lng: 74.3168, modes: ['Electric Bus', 'Feeder Bus'], aliases: ['Expo Centre', 'Lahore Expo Centre']),
  _Location(name: 'Faisal Town', lat: 31.516, lng: 74.352, modes: ['Qingqi/Van'], aliases: ['Faisal Town Market']),
  _Location(name: 'Fazlia Colony', lat: 31.5248, lng: 74.2818, modes: ['Electric Bus'], aliases: ['Fazlia Colony Stop']),
  _Location(name: 'Firdous Market', lat: 31.4988, lng: 74.3298, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Firdaus Market', 'Firdous Market Stop']),
  _Location(name: 'GPO', lat: 31.5622, lng: 74.374, modes: ['Orange Line'], aliases: ['GPO Station OL', 'Post Office Chowk']),
  _Location(name: 'Gajjumata Terminal', lat: 31.4578, lng: 74.353, modes: ['Metro Bus', 'Feeder Bus'], aliases: ['Gajjumata', 'Gaju Mata', 'Southern BRT Terminus']),
  _Location(name: 'Ganga Ram Hospital', lat: 31.5428, lng: 74.2998, modes: ['Electric Bus'], aliases: ['Ganga Ram Stop', 'Sir Ganga Ram Hospital']),
  _Location(name: 'Garden Town', lat: 31.508, lng: 74.342, modes: ['Qingqi/Van'], aliases: ['Garden Town Market']),
  _Location(name: 'Gawalmandi', lat: 31.555, lng: 74.338, modes: ['Qingqi/Van'], aliases: ['Gawalmandi Food Street']),
  _Location(name: 'Ghazi Chowk', lat: 31.5042, lng: 74.3425, modes: ['Metro Bus', 'Qingqi/Van'], aliases: ['Ghazi Chowk Metro', 'Faisal Town feeder']),
  _Location(name: 'Girja Chowk', lat: 31.512, lng: 74.365, modes: ['Speedo Bus'], aliases: ['Girja Chowk Stop']),
  _Location(name: 'Government Employees Society', lat: 31.4738, lng: 74.2308, modes: ['Electric Bus'], aliases: ['GES Stop', 'Govt Employees Society']),
  _Location(name: 'Governor House', lat: 31.5548, lng: 74.3118, modes: ['Electric Bus'], aliases: ['Aiwan-e-Sadr', 'Governor House Stop']),
  _Location(name: 'Gulberg III', lat: 31.512, lng: 74.348, modes: ['Qingqi/Van'], aliases: ['Gulberg 3', 'M.M. Alam Road']),
  _Location(name: 'Gulberg Main Boulevard', lat: 31.5298, lng: 74.3578, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Gulberg Boulevard Stop', 'Main Gulberg', 'Gulberg']),
  _Location(name: 'Gulshan-e-Ravi', lat: 31.542, lng: 74.3578, modes: ['Orange Line'], aliases: ['Gulshan-e-Ravi Station', 'Gulshan Ravi OL']),
  _Location(name: 'Hailey College', lat: 31.5038, lng: 74.2608, modes: ['Electric Bus'], aliases: ['Hailey College of Commerce Stop']),
  _Location(name: 'Hall Road', lat: 31.5648, lng: 74.3658, modes: ['Qingqi/Van'], aliases: ['Hall Road Electronics']),
  _Location(name: 'Hamdard Chowk (Green Town Depot)', lat: 31.4618, lng: 74.2188, modes: ['Electric Bus'], aliases: ['Electric Bus Depot', 'Green Town Depot']),
  _Location(name: 'Hanjarwal', lat: 31.475, lng: 74.301, modes: ['Orange Line'], aliases: ['Hanjarwal Station']),
  _Location(name: 'Harbanspura', lat: 31.5778, lng: 74.4048, modes: ['Electric Bus'], aliases: ['Harban Spura Terminal', 'Harbanspura Terminal']),
  _Location(name: 'Honda Mor', lat: 31.4768, lng: 74.2338, modes: ['Electric Bus'], aliases: ['Honda Chowk', 'Honda Mor Green Town']),
  _Location(name: 'IBA Stop', lat: 31.5008, lng: 74.2578, modes: ['Electric Bus'], aliases: ['IBA Lahore Stop']),
  _Location(name: 'Ichhra', lat: 31.5278, lng: 74.2848, modes: ['Electric Bus'], aliases: ['Ichhra Bazaar', 'Ichra Stop']),
  _Location(name: 'Ichhra Bridge', lat: 31.5188, lng: 74.2758, modes: ['Electric Bus'], aliases: ['Ichhra Canal Bridge', 'Ichra Bridge']),
  _Location(name: 'Ichra', lat: 31.5545, lng: 74.3272, modes: ['Metro Bus'], aliases: ['Ichhra', 'Ichra Metro', 'Ichra Bazaar']),
  _Location(name: 'Ichra Canal Bridge', lat: 31.5228, lng: 74.3518, modes: ['Electric Bus'], aliases: ['Ichhra Bridge Stop']),
  _Location(name: 'Iqbal Town', lat: 31.5025, lng: 74.3195, modes: ['Qingqi/Van', 'Feeder Bus'], aliases: ['Allama Iqbal Town']),
  _Location(name: 'Islam Park', lat: 31.6092, lng: 74.4158, modes: ['Orange Line'], aliases: ['Islam Park Station']),
  _Location(name: 'Ittefaq Hospital', lat: 31.5172, lng: 74.3392, modes: ['Metro Bus'], aliases: ['Ittefaq Colony Metro']),
  _Location(name: 'Jallo Mor', lat: 31.638, lng: 74.396, modes: ['Qingqi/Van'], aliases: ['Jallo Morr Stop', 'Jallo Park entry']),
  _Location(name: 'Janazgah', lat: 31.5718, lng: 74.3248, modes: ['Metro Bus'], aliases: ['Janazgah Metro']),
  _Location(name: 'Jinnah Terminal (Thokar Niaz Baig)', lat: 31.4548, lng: 74.2808, modes: ['Electric Bus'], aliases: ['Daewoo Thokar', 'Thokar Bus Terminal']),
  _Location(name: 'Johar Town Chowk', lat: 31.4818, lng: 74.3108, modes: ['Electric Bus', 'Qingqi/Van', 'Feeder Bus'], aliases: ['Johar Town Intersection', 'Johar Town Main Chowk', 'Johar Town']),
  _Location(name: 'Johar Town G1 Market', lat: 31.489, lng: 74.318, modes: ['Qingqi/Van'], aliases: ['G1 Market Johar Town', 'Emporium Mall area']),
  _Location(name: 'Johar Town Phase 2', lat: 31.4748, lng: 74.3038, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Johar Town P2', 'Johar Town Phase 2 Stop']),
  _Location(name: 'Kala Shah Kaku', lat: 31.682, lng: 74.368, modes: ['Qingqi/Van'], aliases: ['Kala Shah Kaku Stop']),
  _Location(name: 'Kalma Chowk', lat: 31.537, lng: 74.333, modes: ['Electric Bus', 'Metro Bus', 'Qingqi/Van'], aliases: ['Kalma Chowk Metro', 'Kalma Flyover']),
  _Location(name: 'Kamahan', lat: 31.491, lng: 74.3455, modes: ['Electric Bus', 'Metro Bus'], aliases: ['Kamahan BRT Stop', 'Kamahan Metro']),
  _Location(name: 'Katchery', lat: 31.588, lng: 74.3215, modes: ['Metro Bus'], aliases: ['District Courts', 'Kachehri Metro']),
  _Location(name: 'Khatam-e-Nabuwat', lat: 31.508, lng: 74.3295, modes: ['Orange Line'], aliases: ['Khatam e Nabuwat Station']),
  _Location(name: 'Kot Khawaja Saeed', lat: 31.585, lng: 74.418, modes: ['Feeder Bus', 'Qingqi/Van'], aliases: ['Kot Khawaja Saeed Stop']),
  _Location(name: 'Kot Lakhpat', lat: 31.4838, lng: 74.3148, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Kot Lakhpat Industrial Area', 'Kot Lakhpat Stop']),
  _Location(name: 'Kot Radha Kishan Road', lat: 31.318, lng: 74.2588, modes: ['Qingqi/Van'], aliases: ['Kot Radha Kishan Stop']),
  _Location(name: 'Lahore Cantt Station', lat: 31.5488, lng: 74.3878, modes: ['Qingqi/Van', 'Speedo Bus'], aliases: ['Cantt Station', 'Lahore Cantonment Railway']),
  _Location(name: 'Lahore Railway Station (Haji Camp)', lat: 31.5728, lng: 74.3298, modes: ['Electric Bus', 'Orange Line'], aliases: ['City Railway Station', 'Haji Camp', 'Lahore Station']),
  _Location(name: 'Lahore Zoo', lat: 31.5488, lng: 74.3058, modes: ['Electric Bus'], aliases: ['Lahore Zoo Bus Stop', 'Zoo Stop']),
  _Location(name: 'Lake City Chowk', lat: 31.4158, lng: 74.2788, modes: ['Electric Bus'], aliases: ['Lake City Chowk Stop', 'Lake City Entry']),
  _Location(name: 'Lakshmi Chowk', lat: 31.5678, lng: 74.3778, modes: ['Orange Line'], aliases: ['Lakshmi', 'Laxmi Chowk']),
  _Location(name: 'Lari Adda', lat: 31.5782, lng: 74.375, modes: ['Speedo Bus', 'Feeder Bus'], aliases: ['Lari Ada', 'Inter City Bus Terminal']),
  _Location(name: 'Liberty Chowk', lat: 31.5048, lng: 74.3358, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Liberty Chowk Stop', 'Liberty Market']),
  _Location(name: 'MAO College', lat: 31.5772, lng: 74.3235, modes: ['Metro Bus'], aliases: ['MAO College Metro', 'MAO Anarkali interchange']),
  _Location(name: 'Mahmood Booti', lat: 31.6042, lng: 74.4108, modes: ['Orange Line'], aliases: ['Mehmood Booti', 'Mahmood Booti Station']),
  _Location(name: 'Manga Mandi', lat: 31.2985, lng: 74.2418, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Manga Stop', 'Manga Mandi Stop']),
  _Location(name: 'Mehmood Booti', lat: 31.6042, lng: 74.4108, modes: ['Feeder Bus'], aliases: ['Mahmood Booti Area']),
  _Location(name: 'Minar-e-Pakistan', lat: 31.5925, lng: 74.3108, modes: ['Feeder Bus'], aliases: ['Minar e Pakistan', 'Iqbal Park']),
  _Location(name: 'Minhaj University', lat: 31.4588, lng: 74.2158, modes: ['Electric Bus'], aliases: ['MUL Stop', 'Minhaj-ul-Quran University']),
  _Location(name: 'Mochi Pura', lat: 31.4828, lng: 74.2398, modes: ['Electric Bus'], aliases: ['Mochi Pura Stop', 'Mochipura']),
  _Location(name: 'Model Town', lat: 31.53, lng: 74.3355, modes: ['Metro Bus', 'Feeder Bus', 'Qingqi/Van'], aliases: ['Model Town Metro']),
  _Location(name: 'Model Town Society', lat: 31.5258, lng: 74.3308, modes: ['Qingqi/Van', 'Feeder Bus'], aliases: ['Model Town Internal']),
  _Location(name: 'Mori Gate', lat: 31.572, lng: 74.364, modes: ['Speedo Bus', 'Qingqi/Van'], aliases: ['Mori Gate Walled City']),
  _Location(name: 'Mozang', lat: 31.5338, lng: 74.2908, modes: ['Electric Bus'], aliases: ['Mozang Chungi', 'Mozang Stop']),
  _Location(name: 'Mughalpura', lat: 31.5718, lng: 74.3988, modes: ['Electric Bus', 'Speedo Bus'], aliases: ['Mughal Pura Stop', 'Mughalpura Stop']),
  _Location(name: 'Multan Chungi', lat: 31.4808, lng: 74.3208, modes: ['Feeder Bus', 'Qingqi/Van'], aliases: ['Multan Road Chungi', 'Multan Chungi Stop']),
  _Location(name: 'Multan Road Chungi', lat: 31.4798, lng: 74.3228, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Multan Chungi', 'Multan Road Stop']),
  _Location(name: 'Muslim League House', lat: 31.5608, lng: 74.3178, modes: ['Electric Bus'], aliases: ['ML House', 'Muslim League Stop']),
  _Location(name: 'NFC Avenue', lat: 31.4278, lng: 74.2818, modes: ['Electric Bus'], aliases: ['NFC Avenue Stop', 'NFC Housing']),
  _Location(name: 'Naseerabad', lat: 31.5235, lng: 74.3375, modes: ['Metro Bus'], aliases: ['Naseerabad Metro']),
  _Location(name: 'New Garden Town', lat: 31.5128, lng: 74.2698, modes: ['Electric Bus'], aliases: ['Garden Town', 'New Garden Town Stop']),
  _Location(name: 'Niazi Chowk', lat: 31.612, lng: 74.316, modes: ['Metro Bus'], aliases: ['Niazi Chowk Metro']),
  _Location(name: 'Niazi Interchange', lat: 31.638, lng: 74.32, modes: ['Speedo Bus'], aliases: ['Niazi Interchange Stop']),
  _Location(name: 'Nishtar Colony', lat: 31.4778, lng: 74.3485, modes: ['Metro Bus', 'Feeder Bus'], aliases: ['Nishtar Colony Metro']),
  _Location(name: 'Nishtar Colony Area', lat: 31.485, lng: 74.34, modes: ['Feeder Bus'], aliases: ['Nishtar Colony feeder']),
  _Location(name: 'Nursery Bus Stop', lat: 31.4648, lng: 74.2218, modes: ['Electric Bus'], aliases: ['Nursery Stop Green Town']),
  _Location(name: 'PIA Housing Society', lat: 31.532, lng: 74.438, modes: ['Qingqi/Van'], aliases: ['PIA Housing']),
  _Location(name: 'Pakistan Mint', lat: 31.5992, lng: 74.4058, modes: ['Orange Line'], aliases: ['Pakistan Mint Station']),
  _Location(name: 'Pindi Stop', lat: 31.4708, lng: 74.2278, modes: ['Electric Bus'], aliases: ['Pindi Stop Ferozepur Road']),
  _Location(name: 'Police Lines', lat: 31.5698, lng: 74.3268, modes: ['Electric Bus'], aliases: ['Police Headquarters Stop']),
  _Location(name: 'Punjab College', lat: 31.5158, lng: 74.2728, modes: ['Electric Bus'], aliases: ['PC Ferozepur Road', 'Punjab College Stop']),
  _Location(name: 'Punjab University Gate No. 4', lat: 31.5068, lng: 74.2638, modes: ['Electric Bus'], aliases: ['PU Gate 4', 'Punjab University Gate 4']),
  _Location(name: 'Qaddafi Stadium', lat: 31.543, lng: 74.33, modes: ['Electric Bus', 'Metro Bus'], aliases: ['Cricket Stadium BRT', 'Gaddafi Stadium Metro']),
  _Location(name: 'Qainchi', lat: 31.5108, lng: 74.3408, modes: ['Metro Bus', 'Feeder Bus', 'Qingqi/Van'], aliases: ['Qainchi Morr', 'Qainchi Metro']),
  _Location(name: 'Qartaba Chowk', lat: 31.5665, lng: 74.3258, modes: ['Metro Bus'], aliases: ['Qartaba', 'Qartaba Chowk Metro']),
  _Location(name: 'R.A. Bazaar', lat: 31.548, lng: 74.405, modes: ['Feeder Bus', 'Speedo Bus'], aliases: ['RA Bazar', 'R.A. Bazaar Cantt']),
  _Location(name: 'Rahman Pura', lat: 31.5218, lng: 74.2788, modes: ['Electric Bus'], aliases: ['Rahmanpura', 'Rehman Pura']),
  _Location(name: 'Railway Station', lat: 31.5728, lng: 74.3818, modes: ['Orange Line', 'Electric Bus'], aliases: ['Lahore Railway Station', 'Lahore Junction OL']),
  _Location(name: 'Raiwind', lat: 31.249, lng: 74.207, modes: ['Qingqi/Van'], aliases: ['Raiwind City', 'Raiwind Tablighi Markaz']),
  _Location(name: 'Raiwind Markaz (Daewoo Terminal)', lat: 31.2475, lng: 74.2168, modes: ['Electric Bus'], aliases: ['Raiwind Bus Terminal', 'Raiwind Daewoo', 'Raiwind Markaz']),
  _Location(name: 'Raiwind Road Chowk', lat: 31.2672, lng: 74.2278, modes: ['Electric Bus'], aliases: ['Raiwind Road Chowk Stop']),
  _Location(name: 'Raj Garh', lat: 31.582, lng: 74.355, modes: ['Feeder Bus'], aliases: ['Raj Garh Stop']),
  _Location(name: 'Rana Town', lat: 31.518, lng: 74.356, modes: ['Feeder Bus'], aliases: ['Rana Town Stop']),
  _Location(name: 'Ravi Chowk', lat: 31.4948, lng: 74.2518, modes: ['Electric Bus'], aliases: ['Ravi Chowk Stop']),
  _Location(name: 'Rehmat Chowk', lat: 31.562, lng: 74.422, modes: ['Speedo Bus'], aliases: ['Rehmat Chowk Stop']),
  _Location(name: 'Riphah University', lat: 31.4678, lng: 74.2248, modes: ['Electric Bus'], aliases: ['Riphah International University']),
  _Location(name: 'Roznama Jang', lat: 31.5638, lng: 74.3208, modes: ['Electric Bus'], aliases: ['Jang Office Stop']),
  _Location(name: 'Sabzazar', lat: 31.5038, lng: 74.3258, modes: ['Orange Line'], aliases: ['Sabzazar Station', 'Sabzazar Colony']),
  _Location(name: 'Saddar Bazar', lat: 31.548, lng: 74.398, modes: ['Speedo Bus'], aliases: ['Saddar', 'Saddar Bazaar Cantt']),
  _Location(name: 'Saggian Bridge', lat: 31.638, lng: 74.358, modes: ['Speedo Bus'], aliases: ['Saggian Stop', 'Saggian Wala Bridge']),
  _Location(name: 'Salahudin Road', lat: 31.5132, lng: 74.3338, modes: ['Orange Line'], aliases: ['Salahudin OL Station', 'Kot Lakhpat Industrial feeder']),
  _Location(name: 'Salamatpura', lat: 31.6142, lng: 74.4208, modes: ['Orange Line'], aliases: ['Salamatpura Station']),
  _Location(name: 'Samanabad', lat: 31.5325, lng: 74.3498, modes: ['Orange Line'], aliases: ['Samanabad Station', 'Samanabad OL']),
  _Location(name: 'Samanabad Chowk', lat: 31.5418, lng: 74.3688, modes: ['Electric Bus'], aliases: ['Samanabad Chowk Stop', 'Samanabad Intersection']),
  _Location(name: 'Sanda', lat: 31.562, lng: 74.328, modes: ['Qingqi/Van'], aliases: ['Sanda Kalan']),
  _Location(name: 'Sarwar Road Cantt', lat: 31.5408, lng: 74.3958, modes: ['Speedo Bus'], aliases: ['Sarwar Road', 'Cantt Internal']),
  _Location(name: 'Scheme Morr', lat: 31.523, lng: 74.349, modes: ['Feeder Bus', 'Speedo Bus'], aliases: ['Scheme Mor', 'Scheme More']),
  _Location(name: 'Shadbagh', lat: 31.585, lng: 74.375, modes: ['Qingqi/Van'], aliases: ['Shah Dara Gate', 'Shadbagh Stop']),
  _Location(name: 'Shadman', lat: 31.538, lng: 74.322, modes: ['Qingqi/Van'], aliases: ['Shadman Colony', 'Shadman Chowk']),
  _Location(name: 'Shah Di Khoi', lat: 31.4978, lng: 74.2548, modes: ['Electric Bus'], aliases: ['Shah Di Khui Stop']),
  _Location(name: 'Shahdara Lari Adda', lat: 31.615, lng: 74.313, modes: ['Feeder Bus'], aliases: ['Lari Adda Shahdara', 'Shahdara Lari Adda Terminal']),
  _Location(name: 'Shahdara Terminal', lat: 31.618, lng: 74.3142, modes: ['Metro Bus', 'Feeder Bus'], aliases: ['Shahdara Bus Terminal', 'Shahdara BRT', 'Shahdara Metro']),
  _Location(name: 'Shahdara Town', lat: 31.625, lng: 74.325, modes: ['Qingqi/Van'], aliases: ['Shahdara Town Colony']),
  _Location(name: 'Shalimar Garden', lat: 31.594, lng: 74.401, modes: ['Electric Bus', 'Orange Line'], aliases: ['Shalimar Bagh', 'Shalimar Garden Station']),
  _Location(name: 'Sham Nagar', lat: 31.505, lng: 74.355, modes: ['Speedo Bus'], aliases: ['Sham Nagar Stop']),
  _Location(name: 'Shama', lat: 31.5605, lng: 74.3265, modes: ['Electric Bus', 'Metro Bus'], aliases: ['Shama Chowk', 'Shama Stop']),
  _Location(name: 'Sherpao Bridge', lat: 31.565, lng: 74.392, modes: ['Speedo Bus'], aliases: ['Sherpao Bridge Stop']),
  _Location(name: 'Shimla Pahari', lat: 31.5668, lng: 74.3238, modes: ['Electric Bus'], aliases: ['Shimla Hill', 'Shimla Pahari Stop']),
  _Location(name: 'Shouq Chowk', lat: 31.4918, lng: 74.2488, modes: ['Electric Bus'], aliases: ['Shouq Chowk Stop']),
  _Location(name: 'Singhpura', lat: 31.575, lng: 74.375, modes: ['Feeder Bus', 'Speedo Bus'], aliases: ['Singh Pura Stop']),
  _Location(name: 'Sultanpura', lat: 31.5782, lng: 74.3862, modes: ['Orange Line'], aliases: ['Sultanpura Station']),
  _Location(name: 'Sundar', lat: 31.418, lng: 74.402, modes: ['Qingqi/Van'], aliases: ['Sundar Industrial Estate', 'Sundar Stop']),
  _Location(name: 'Thokar Niaz Baig', lat: 31.4558, lng: 74.2832, modes: ['Orange Line', 'Electric Bus', 'Feeder Bus'], aliases: ['Thokar', 'Thokar Station', 'Thokar Niaz Baig OL']),
  _Location(name: 'Timber Market', lat: 31.6065, lng: 74.317, modes: ['Metro Bus'], aliases: ['Timber Market BRT']),
  _Location(name: 'Township', lat: 31.4848, lng: 74.2388, modes: ['Qingqi/Van', 'Metro Bus', 'Electric Bus'], aliases: ['Township Lahore', 'Township Main']),
  _Location(name: 'Township Bazaar', lat: 31.4858, lng: 74.2428, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Township Bazaar Stop', 'Township Market']),
  _Location(name: 'UCP (Khayaban-e-Jinnah)', lat: 31.5018, lng: 74.3278, modes: ['Qingqi/Van'], aliases: ['UCP Gate', 'University of Central Punjab']),
  _Location(name: 'UET', lat: 31.5835, lng: 74.3908, modes: ['Orange Line'], aliases: ['UET Station', 'University of Engineering Technology']),
  _Location(name: 'Valencia Society', lat: 31.3978, lng: 74.2748, modes: ['Electric Bus', 'Feeder Bus'], aliases: ['Valencia Society Gate', 'Valencia Town Stop', 'Valencia Town']),
  _Location(name: 'Wagah', lat: 31.6042, lng: 74.5752, modes: ['Qingqi/Van'], aliases: ['Wagah Border', 'Wagah Stop']),
  _Location(name: 'Wahdat Road', lat: 31.4845, lng: 74.3092, modes: ['Orange Line'], aliases: ['Wahdat Road OLMT', 'Wahdat Colony']),
  _Location(name: 'Walton Road', lat: 31.4748, lng: 74.3148, modes: ['Electric Bus', 'Feeder Bus'], aliases: ['Walton Airport Road', 'Walton Road Stop']),
  _Location(name: 'Wapda Town Chowk', lat: 31.4678, lng: 74.2968, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Wapda Town Chowk Stop', 'Wapda Town']),
  _Location(name: 'Waris Road', lat: 31.5398, lng: 74.2968, modes: ['Electric Bus'], aliases: ['Waris Road Stop']),
  _Location(name: 'Youhanabad', lat: 31.471, lng: 74.35, modes: ['Metro Bus', 'Qingqi/Van'], aliases: ['Youhanabad Colony', 'Township Metro']),
];

// ══════════════════════════════════════════════════════════════════════
//  MAIN SCREEN
// ══════════════════════════════════════════════════════════════════════

class SearchRoutesScreen extends StatefulWidget {
  final String language;

  const SearchRoutesScreen({super.key, this.language = 'English'});

  @override
  State<SearchRoutesScreen> createState() => _SearchRoutesScreenState();
}

class _SearchRoutesScreenState extends State<SearchRoutesScreen>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final MapController _mapController = MapController();
  late TransformationController _transformationController;
  late AnimationController _searchPulseController;
  late Animation<double> _searchPulse;

  static const LatLng _lahoreCenter = LatLng(31.5204, 74.3587);
  static const double _lahoreLatMin = 31.20;
  static const double _lahoreLatMax = 31.75;
  static const double _lahoreLngMin = 74.00;
  static const double _lahoreLngMax = 74.75;
  static const double _nearestAcceptableKm = 12.0;

  String? selectedFilter;
  bool _isSaving = false;
  bool isDarkMode = true;
  bool _isSearching = false;
  bool _locationsLoading = false;
  bool _gettingLocation = false;
  bool _mapLocating = false;
  bool _preferAiShieldSafeRoute = true;
  Timer? _aiShieldSaveDebounce;

  LatLng? _liveUserLocation;
  String _liveLocationAccuracy = '';
  StreamSubscription<Position>? _positionStream;

  String _lastSource = '';
  String _lastDestination = '';
  String _lastType = '';
  bool _currentRouteSaved = false;

  double? _currentGpsLat;
  double? _currentGpsLng;
  String? _currentGpsNearestStop;

  late String displaySearchText;
  late String rainAdvisoryText;

  List<_Location> _allLocations = List.from(_kAllLocations);
  final Set<String> _geocodingNow = {};

  final TextEditingController _sourceController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _reportNoteController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passController = TextEditingController();

  String _displayName = '';
  String _displayEmail = '';
  bool _profileLoading = true;

  WeatherInfo _weather = WeatherInfo.defaultLahore();
  bool _weatherLoading = false;

  static const Color _orange = Color(0xFFE28A2B);
  static const Color _orangeLight = Color(0xFFF5A623);
  static const Color _darkBg = Color(0xFF0D0D0D);
  static const Color _darkCard = Color(0xFF1A1A1A);
  static const Color _darkSurface = Color(0xFF242424);

  static const Map<String, Color> _modeColors = {
    'Metro Bus': Color(0xFF27AE60),
    'Orange Line': Color(0xFFE67E22),
    'Electric Bus': Color(0xFF2980B9),
    'Feeder Bus': Color(0xFF16A085),
    'Speedo Bus': Color(0xFF8E44AD),
    'Qingqi/Van': Color(0xFFF39C12),
    'Walk': Color(0xFF95A5A6),
  };

  static const Map<String, IconData> _modeIcons = {
    'Metro Bus': Icons.directions_bus_rounded,
    'Orange Line': Icons.train_rounded,
    'Electric Bus': Icons.directions_bus_filled,
    'Feeder Bus': Icons.airport_shuttle_rounded,
    'Speedo Bus': Icons.directions_bus_filled,
    'Qingqi/Van': Icons.electric_rickshaw,
    'Walk': Icons.directions_walk_rounded,
  };


  bool get _screenDark => isDarkMode;
  Color get _screenTextPrimary => _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _screenTextSecondary => _screenDark ? Colors.white70 : Colors.black54;
  Color get _screenTextMuted => _screenDark ? Colors.white38 : Colors.black38;
  Color get _screenBorder => _screenDark ? Colors.white12 : _orange.withOpacity(0.35);
  Color get _screenSoftSurface => _screenDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04);

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _searchPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _searchPulse = Tween<double>(begin: 1.0, end: 1.03).animate(
      CurvedAnimation(parent: _searchPulseController, curve: Curves.easeInOut),
    );

    _refreshLanguageText();
    _loadThemePreference();
    _loadUserProfile();
    _syncLocationsFromFirebase();
    _fetchWeather();
    _loadAiShieldPreference();
    _initLiveLocationOnMap(moveCamera: false, silent: true);
  }

  @override
  void dispose() {
    _transformationController.dispose();
    _positionStream?.cancel();
    _aiShieldSaveDebounce?.cancel();
    _searchPulseController.dispose();
    _sourceController.dispose();
    _destinationController.dispose();
    _reportNoteController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passController.dispose();
    super.dispose();
  }



  Future<void> _loadAiShieldPreference() async {
    final value = await AiShieldService.instance.getPreferSafeRoute();
    if (mounted) setState(() => _preferAiShieldSafeRoute = value);
  }

  void _setAiShieldPreference(bool value) {
    // Update UI immediately first, then save in the background.
    // This keeps the switch smooth and prevents on/off lag when SharedPreferences
    // or AI Shield service takes a moment to respond.
    if (_preferAiShieldSafeRoute == value) return;

    HapticFeedback.selectionClick();
    setState(() => _preferAiShieldSafeRoute = value);

    _aiShieldSaveDebounce?.cancel();
    _aiShieldSaveDebounce = Timer(const Duration(milliseconds: 250), () async {
      try {
        await AiShieldService.instance.setPreferSafeRoute(value);
      } catch (_) {
        // Keep the UI responsive. The preference will try again on next toggle.
      }
    });
  }

  Widget _aiShieldSearchToggle() {
    final activeNight = DateTime.now().hour >= 20 || DateTime.now().hour <= 5;
    final subtitle = _weather.isRain
        ? 'Rain detected: Qingqi/Van low priority, Metro/Orange preferred.'
        : activeNight
        ? 'Night Safety ON: unsafe corridors will be avoided.'
        : 'Prefer safer, well-lit Lahore corridors.';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _preferAiShieldSafeRoute ? const Color(0xFFFFD700).withOpacity(0.14) : _screenSoftSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _preferAiShieldSafeRoute ? const Color(0xFFFFD700).withOpacity(0.55) : _screenBorder),
      ),
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: _preferAiShieldSafeRoute,
        activeColor: _orange,
        activeTrackColor: const Color(0xFFFFD700).withOpacity(0.35),
        inactiveThumbColor: _screenTextMuted,
        inactiveTrackColor: _screenSoftSurface,
        secondary: Icon(Icons.verified_user_rounded, color: _preferAiShieldSafeRoute ? const Color(0xFFFFD700) : _screenTextMuted),
        title: Text('Prefer AI Shield Safe Route', style: TextStyle(color: _screenTextPrimary, fontSize: 13, fontWeight: FontWeight.w900)),
        subtitle: Text(subtitle, style: TextStyle(color: _screenTextSecondary, fontSize: 11, height: 1.25)),
        onChanged: _setAiShieldPreference,
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  THEME + LOCALIZED TEXT
  // ══════════════════════════════════════════════════════════════════

  Future<void> _loadThemePreference() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool('dark_mode') ?? (_screenDark);
    if (mounted) setState(() => isDarkMode = saved);
  }

  Future<void> _saveThemePreference(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', value);
    if (mounted) setState(() => isDarkMode = value);
  }

  Color get _bg => isDarkMode ? _darkBg : const Color(0xFFF4F4F4);
  Color get _card => isDarkMode ? _darkCard : Colors.white;
  Color get _surface => isDarkMode ? _darkSurface : const Color(0xFFEEEEEE);
  Color get _textPrimary => isDarkMode ? Colors.white : const Color(0xFF111111);
  Color get _textSecond => isDarkMode ? Colors.white60 : Colors.black54;
  Color get _divider => isDarkMode ? Colors.white10 : _orange.withOpacity(0.35);

  ButtonStyle get _primaryBtn => ElevatedButton.styleFrom(
    backgroundColor: _orange,
    foregroundColor: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );

  String _loc(String key) {
    final Map<String, Map<String, String>> s = {
      'searchHint': {'English': 'Search any area or stop in Lahore', 'Urdu': 'لاہور میں کوئی بھی علاقہ یا اسٹاپ تلاش کریں', 'Roman Urdu': 'Lahore mein koi bhi area search karein'},
      'rain': {'English': '🌧 Rain today — covered routes suggested', 'Urdu': 'آج بارش — ڈھکے ہوئے راستے تجویز', 'Roman Urdu': 'Aaj barish — covered routes tajweez'},
      'planRoute': {'English': 'Plan Your Route', 'Urdu': 'اپنا روٹ پلان کریں', 'Roman Urdu': 'Apna Route Plan Karein'},
      'source': {'English': 'Enter source location', 'Urdu': 'روانگی کی جگہ درج کریں', 'Roman Urdu': 'Source location enter karein'},
      'destination': {'English': 'Enter destination location', 'Urdu': 'منزل کی جگہ درج کریں', 'Roman Urdu': 'Destination location enter karein'},
      'search': {'English': 'FIND ROUTES', 'Urdu': 'راستے تلاش کریں', 'Roman Urdu': 'ROUTES TALASH KAREIN'},
      'fillBoth': {'English': 'Please enter Source and Destination', 'Urdu': 'روانگی اور منزل دونوں درج کریں', 'Roman Urdu': 'Dono jagah likhein'},
      'sameLocation': {'English': 'Source and Destination cannot be same', 'Urdu': 'روانگی اور منزل ایک نہیں ہو سکتے', 'Roman Urdu': 'Source aur destination ek nahi ho sakte'},
      'sourceNotFound': {'English': '"{name}" not found in Lahore network.', 'Urdu': '"{name}" نیٹ ورک میں نہیں', 'Roman Urdu': '"{name}" nahi mila.'},
      'destNotFound': {'English': '"{name}" not found in Lahore network.', 'Urdu': '"{name}" نیٹ ورک میں نہیں', 'Roman Urdu': '"{name}" nahi mila.'},
      'loading': {'English': 'Syncing all transport stops...', 'Urdu': 'تمام اسٹاپ سنک ہو رہے ہیں...', 'Roman Urdu': 'Tamam stops sync ho rahe hain...'},
      'logout': {'English': 'Logout', 'Urdu': 'لاگ آؤٹ', 'Roman Urdu': 'Logout'},
      'logoutMsg': {'English': 'Are you sure you want to logout?', 'Urdu': 'کیا آپ لاگ آؤٹ کرنا چاہتے ہیں؟', 'Roman Urdu': 'Logout karna chahte hain?'},
      'cancel': {'English': 'Cancel', 'Urdu': 'منسوخ', 'Roman Urdu': 'Nahi'},
      'confirm': {'English': 'Yes, Logout', 'Urdu': 'جی ہاں', 'Roman Urdu': 'Haan'},
      'comingSoon': {'English': 'Map integration coming soon! 🚀', 'Urdu': 'میپ جلد آ رہا ہے! 🚀', 'Roman Urdu': 'Map jald aayega!'},
      'reportTitle': {'English': 'Report an Issue', 'Urdu': 'مسئلہ رپورٹ کریں', 'Roman Urdu': 'Masla report karein'},
      'reportHint': {'English': 'Describe the issue...', 'Urdu': 'مسئلہ بیان کریں...', 'Roman Urdu': 'Masla likhein...'},
      'reportEmpty': {'English': 'Please write something!', 'Urdu': 'کچھ لکھیں!', 'Roman Urdu': 'Kuch likhein!'},
      'reportSuccess': {'English': 'Report submitted! ✅', 'Urdu': 'رپورٹ جمع ہو گئی! ✅', 'Roman Urdu': 'Report jama ho gayi!'},
      'settingsTitle': {'English': 'Account Settings', 'Urdu': 'اکاؤنٹ کی ترتیبات', 'Roman Urdu': 'Account Settings'},
      'editName': {'English': 'Full Name', 'Urdu': 'پورا نام', 'Roman Urdu': 'Poora Naam'},
      'editEmail': {'English': 'Email Address', 'Urdu': 'ای میل', 'Roman Urdu': 'Email'},
      'editPass': {'English': 'New Password (min 8 chars)', 'Urdu': 'نیا پاس ورڈ (کم از کم 8)', 'Roman Urdu': 'Naya Password (8+)'},
      'save': {'English': 'Save Changes', 'Urdu': 'تبدیلیاں محفوظ کریں', 'Roman Urdu': 'Save Karein'},
      'profileSaved': {'English': 'Profile updated!', 'Urdu': 'پروفائل اپ ڈیٹ ہو گئی!', 'Roman Urdu': 'Profile update ho gayi!'},
      'profileSaveError': {'English': 'Could not save. Try again.', 'Urdu': 'محفوظ نہ ہو سکا۔', 'Roman Urdu': 'Save nahi hua.'},
      'routeSaved': {'English': 'Route bookmarked! ✅', 'Urdu': 'روٹ محفوظ ہو گیا ✅', 'Roman Urdu': 'Route save ho gaya!'},
      'routeUnsaved': {'English': 'Bookmark removed', 'Urdu': 'بک مارک ہٹا دیا', 'Roman Urdu': 'Bookmark hata diya'},
      'searchFirst': {'English': 'Search a route first to save it', 'Urdu': 'پہلے روٹ تلاش کریں', 'Roman Urdu': 'Pehle route search karein'},
      'saveFailed': {'English': 'Could not save route.', 'Urdu': 'روٹ محفوظ نہ ہو سکا', 'Roman Urdu': 'Route save nahi hua'},
      'driverMode': {'English': 'Driver Mode coming soon!', 'Urdu': 'ڈرائیور موڈ جلد آ رہا ہے!', 'Roman Urdu': 'Driver mode jald aayega!'},
      'noNotif': {'English': 'No new notifications', 'Urdu': 'کوئی اطلاع نہیں', 'Roman Urdu': 'Koi notification nahi'},
      'swapTip': {'English': 'Swap', 'Urdu': 'تبادلہ', 'Roman Urdu': 'Swap'},
    };
    return s[key]?[widget.language] ?? s[key]?['English'] ?? key;
  }

  void _refreshLanguageText() {
    displaySearchText = _loc('searchHint');
    rainAdvisoryText = _loc('rain');
  }

  void _showSnack(String msg, Color color, {Duration duration = const Duration(seconds: 3)}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w600)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
        duration: duration,
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  FIREBASE SYNC — AUTO ADD EVERY TRANSPORT MODE
  // ══════════════════════════════════════════════════════════════════

  Future<void> _syncLocationsFromFirebase() async {
    if (!mounted) return;
    setState(() => _locationsLoading = true);

    final db = FirebaseFirestore.instance;
    final prefs = await SharedPreferences.getInstance();
    final Map<String, _Location> byName = {};
    final List<_PendingFirestoreCoordinateUpdate> writeBackQueue = [];

    for (final loc in _kAllLocations) {
      byName[_key(loc.name)] = loc;
    }

    void merge(
        String rawName,
        String mode, {
          double? lat,
          double? lng,
          List<String> aliases = const [],
          String? collection,
          String? docId,
          String? latField,
          String? lngField,
        }) {
      final name = _cleanStopName(rawName);
      if (name.isEmpty || name.toLowerCase() == 'null') return;

      final cached = _readCachedLatLng(prefs, name);
      lat ??= cached?.latitude;
      lng ??= cached?.longitude;

      if (!_isValidLahoreCoordinate(lat, lng)) {
        lat = null;
        lng = null;
      }

      final key = _key(name);
      final cleanAliases = aliases
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty && e.toLowerCase() != 'null')
          .toSet()
          .toList();

      if (byName.containsKey(key)) {
        final existing = byName[key]!;
        byName[key] = _Location(
          name: existing.name,
          lat: existing.lat ?? lat,
          lng: existing.lng ?? lng,
          modes: {...existing.modes, mode}.toList()..sort(),
          aliases: {...existing.aliases, ...cleanAliases}.toList()..sort(),
        );
      } else {
        byName[key] = _Location(
          name: name,
          lat: lat,
          lng: lng,
          modes: [mode],
          aliases: cleanAliases,
        );
      }

      if (lat == null && lng == null && collection != null && docId != null && latField != null && lngField != null) {
        _autoGeocodeAndMerge(
          prefs: prefs,
          byName: byName,
          locationName: name,
          mode: mode,
          aliases: cleanAliases,
          onResolved: (resolved) {
            writeBackQueue.add(_PendingFirestoreCoordinateUpdate(
              collection: collection,
              docId: docId,
              latField: latField,
              lngField: lngField,
              lat: resolved.latitude,
              lng: resolved.longitude,
            ));
          },
        );
      }
    }

    try {
      final futures = <Future<QuerySnapshot<Map<String, dynamic>>>>[
        _safeGetCollection(db, 'metro_bus_stations'),
        _safeGetCollection(db, 'orange_line_stations'),
        _safeGetCollection(db, 'electric_bus_stops'),
        _safeGetCollection(db, 'feeder_bus_routes'),
        _safeGetCollection(db, 'feeder_routes'),
        _safeGetCollection(db, 'qingqi_van_routes'),
        _safeGetCollection(db, 'qingqi_routes'),
        _safeGetCollection(db, 'speedo_routes'),
        _safeGetCollection(db, 'speedo_bus_routes'),
      ];

      final results = await Future.wait(futures).timeout(const Duration(seconds: 18));

      // Metro Bus
      _mergeStopCollection(
        results[0],
        mode: 'Metro Bus',
        nameFields: ['station_name', 'stop_name', 'name'],
        latFields: ['latitude', 'lat', 'stop_lat'],
        lngFields: ['longitude', 'lng', 'lon', 'stop_lon'],
        aliasFields: ['aliases', 'notes_aliases'],
        merge: merge,
      );

      // Orange Line
      _mergeStopCollection(
        results[1],
        mode: 'Orange Line',
        nameFields: ['station_name', 'stop_name', 'name'],
        latFields: ['latitude', 'lat', 'stop_lat'],
        lngFields: ['longitude', 'lng', 'lon', 'stop_lon'],
        aliasFields: ['aliases', 'notes_aliases'],
        merge: merge,
      );

      // Electric Bus
      _mergeStopCollection(
        results[2],
        mode: 'Electric Bus',
        nameFields: ['stop_name', 'station_name', 'name'],
        latFields: ['latitude', 'lat', 'stop_lat'],
        lngFields: ['longitude', 'lng', 'lon', 'stop_lon'],
        aliasFields: ['aliases', 'notes_aliases'],
        merge: merge,
      );

      // Feeder Bus, both possible collection names
      for (final feederSnap in [results[3], results[4]]) {
        _mergeRouteTerminals(
          feederSnap,
          mode: 'Feeder Bus',
          fromNameFields: ['from_terminal', 'start_stop', 'route_origin', 'origin', 'from_stop'],
          toNameFields: ['to_terminal', 'end_stop', 'route_destination', 'destination', 'to_stop'],
          fromLatFields: ['from_lat', 'start_latitude', 'origin_latitude', 'from_latitude'],
          fromLngFields: ['from_lon', 'from_lng', 'start_longitude', 'origin_longitude', 'from_longitude'],
          toLatFields: ['to_lat', 'end_latitude', 'destination_latitude', 'to_latitude'],
          toLngFields: ['to_lon', 'to_lng', 'end_longitude', 'destination_longitude', 'to_longitude'],
          fromAliasFields: ['from_aliases', 'start_aliases', 'origin_aliases'],
          toAliasFields: ['to_aliases', 'end_aliases', 'destination_aliases'],
          viaFields: ['via_key_stops', 'via', 'stops', 'key_stops'],
          merge: merge,
        );
      }

      // Qingqi / Van, both possible collection names
      for (final qSnap in [results[5], results[6]]) {
        _mergeRouteTerminals(
          qSnap,
          mode: 'Qingqi/Van',
          fromNameFields: ['from_stop', 'route_origin', 'origin', 'from_terminal'],
          toNameFields: ['to_stop', 'route_destination', 'destination', 'to_terminal'],
          fromLatFields: ['from_lat', 'origin_latitude', 'from_latitude'],
          fromLngFields: ['from_lon', 'from_lng', 'origin_longitude', 'from_longitude'],
          toLatFields: ['to_lat', 'to_lng', 'destination_latitude', 'to_latitude'],
          toLngFields: ['to_lon', 'to_lng', 'destination_longitude', 'to_longitude'],
          fromAliasFields: ['from_aliases', 'origin_aliases'],
          toAliasFields: ['to_aliases', 'destination_aliases'],
          viaFields: ['via_key_stops', 'via', 'stops', 'nearest_metro_bus_stn', 'nearest_ol_stn'],
          merge: merge,
        );
      }

      // Speedo Bus, both possible collection names
      for (final speedoSnap in [results[7], results[8]]) {
        _mergeRouteTerminals(
          speedoSnap,
          mode: 'Speedo Bus',
          fromNameFields: ['from_terminal', 'start_stop', 'route_origin', 'origin', 'from_stop'],
          toNameFields: ['to_terminal', 'end_stop', 'route_destination', 'destination', 'to_stop'],
          fromLatFields: ['from_lat', 'from_latitude', 'start_latitude', 'origin_latitude'],
          fromLngFields: ['from_lon', 'from_lng', 'from_longitude', 'start_longitude', 'origin_longitude'],
          toLatFields: ['to_lat', 'to_latitude', 'end_latitude', 'destination_latitude'],
          toLngFields: ['to_lon', 'to_lng', 'to_longitude', 'end_longitude', 'destination_longitude'],
          fromAliasFields: ['from_aliases', 'start_aliases', 'origin_aliases'],
          toAliasFields: ['to_aliases', 'end_aliases', 'destination_aliases'],
          viaFields: ['via_key_stops', 'via', 'stops', 'key_stops', 'intermediate_stops'],
          merge: merge,
        );
      }

      await Future.delayed(const Duration(milliseconds: 900));

      final synced = byName.values
          .where((l) => l.name.trim().isNotEmpty)
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      if (!mounted) return;
      setState(() {
        _allLocations = synced;
        _locationsLoading = false;
      });

      unawaited(_writeBackCoordinatesSafely(writeBackQueue));
      debugPrint('✅ Synced ${synced.length} locations from Firebase + geocoding cache');
    } catch (e) {
      debugPrint('⚠️ Firebase sync failed, using built-in locations: $e');
      if (mounted) setState(() => _locationsLoading = false);
    }
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _safeGetCollection(
      FirebaseFirestore db,
      String collection,
      ) async {
    try {
      return await db.collection(collection).get();
    } catch (e) {
      debugPrint('⚠️ Could not read collection $collection: $e');
      rethrow;
    }
  }

  void _mergeStopCollection(
      QuerySnapshot<Map<String, dynamic>> snap, {
        required String mode,
        required List<String> nameFields,
        required List<String> latFields,
        required List<String> lngFields,
        required List<String> aliasFields,
        required void Function(
            String name,
            String mode, {
            double? lat,
            double? lng,
            List<String> aliases,
            String? collection,
            String? docId,
            String? latField,
            String? lngField,
            }) merge,
      }) {
    for (final doc in snap.docs) {
      final d = doc.data();
      final name = _firstString(d, nameFields);
      if (name == null) continue;
      final latField = _firstExistingField(d, latFields);
      final lngField = _firstExistingField(d, lngFields);
      merge(
        name,
        mode,
        lat: _firstDouble(d, latFields),
        lng: _firstDouble(d, lngFields),
        aliases: _aliasesFromFields(d, aliasFields),
        collection: doc.reference.parent.id,
        docId: doc.id,
        latField: latField ?? 'latitude',
        lngField: lngField ?? 'longitude',
      );
    }
  }

  void _mergeRouteTerminals(
      QuerySnapshot<Map<String, dynamic>> snap, {
        required String mode,
        required List<String> fromNameFields,
        required List<String> toNameFields,
        required List<String> fromLatFields,
        required List<String> fromLngFields,
        required List<String> toLatFields,
        required List<String> toLngFields,
        required List<String> fromAliasFields,
        required List<String> toAliasFields,
        required List<String> viaFields,
        required void Function(
            String name,
            String mode, {
            double? lat,
            double? lng,
            List<String> aliases,
            String? collection,
            String? docId,
            String? latField,
            String? lngField,
            }) merge,
      }) {
    for (final doc in snap.docs) {
      final d = doc.data();
      final collection = doc.reference.parent.id;

      final fromName = _firstString(d, fromNameFields);
      final toName = _firstString(d, toNameFields);

      if (fromName != null) {
        merge(
          fromName,
          mode,
          lat: _firstDouble(d, fromLatFields),
          lng: _firstDouble(d, fromLngFields),
          aliases: _aliasesFromFields(d, fromAliasFields),
          collection: collection,
          docId: doc.id,
          latField: _firstExistingField(d, fromLatFields) ?? 'from_lat',
          lngField: _firstExistingField(d, fromLngFields) ?? 'from_lon',
        );
      }

      if (toName != null) {
        merge(
          toName,
          mode,
          lat: _firstDouble(d, toLatFields),
          lng: _firstDouble(d, toLngFields),
          aliases: _aliasesFromFields(d, toAliasFields),
          collection: collection,
          docId: doc.id,
          latField: _firstExistingField(d, toLatFields) ?? 'to_lat',
          lngField: _firstExistingField(d, toLngFields) ?? 'to_lon',
        );
      }

      // Add via/intermediate stops too. These usually do not have direct coords,
      // so they will be geocoded/cached automatically.
      final viaNames = _namesFromViaFields(d, viaFields);
      for (final via in viaNames) {
        merge(via, mode, aliases: const []);
      }
    }
  }

  Future<void> _autoGeocodeAndMerge({
    required SharedPreferences prefs,
    required Map<String, _Location> byName,
    required String locationName,
    required String mode,
    required List<String> aliases,
    required void Function(LatLng resolved) onResolved,
  }) async {
    final key = _key(locationName);
    if (_geocodingNow.contains(key)) return;
    _geocodingNow.add(key);

    try {
      final resolved = await _geocodeLahore(locationName);
      if (resolved == null) return;
      await _cacheLatLng(prefs, locationName, resolved.latitude, resolved.longitude);

      final current = byName[key];
      if (current != null) {
        byName[key] = current.copyWith(
          lat: current.lat ?? resolved.latitude,
          lng: current.lng ?? resolved.longitude,
          modes: {...current.modes, mode}.toList()..sort(),
          aliases: {...current.aliases, ...aliases}.toList()..sort(),
        );
      }
      onResolved(resolved);
    } catch (e) {
      debugPrint('⚠️ Geocode failed for $locationName: $e');
    } finally {
      _geocodingNow.remove(key);
    }
  }

  Future<void> _writeBackCoordinatesSafely(List<_PendingFirestoreCoordinateUpdate> items) async {
    if (items.isEmpty) return;
    final db = FirebaseFirestore.instance;
    final unique = <String, _PendingFirestoreCoordinateUpdate>{};
    for (final i in items) {
      unique['${i.collection}/${i.docId}/${i.latField}/${i.lngField}'] = i;
    }

    for (final item in unique.values.take(80)) {
      try {
        await db.collection(item.collection).doc(item.docId).set({
          item.latField: item.lat,
          item.lngField: item.lng,
          'coordinates_auto_updated': true,
          'coordinates_updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        // This is okay if Firestore rules do not allow writes from client.
        debugPrint('ℹ️ Coordinate write-back skipped for ${item.collection}/${item.docId}: $e');
      }
    }
  }

  Future<LatLng?> _geocodeLahore(String name) async {
    final q = Uri.encodeComponent('$name, Lahore, Punjab, Pakistan');
    final url = Uri.parse('https://nominatim.openstreetmap.org/search?q=$q&format=json&limit=1&bounded=1&viewbox=74.0,31.75,74.75,31.20');

    try {
      final res = await http.get(url, headers: {'User-Agent': 'GoLahore/1.0 (student project)'}).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final list = jsonDecode(res.body) as List;
      if (list.isEmpty) return null;
      final lat = double.tryParse(list.first['lat'].toString());
      final lng = double.tryParse(list.first['lon'].toString());
      if (!_isValidLahoreCoordinate(lat, lng)) return null;
      return LatLng(lat!, lng!);
    } catch (_) {
      return null;
    }
  }

  LatLng? _readCachedLatLng(SharedPreferences prefs, String name) {
    final v = prefs.getString('geo_${_key(name)}');
    if (v == null) return null;
    final p = v.split(',');
    if (p.length != 2) return null;
    final lat = double.tryParse(p[0]);
    final lng = double.tryParse(p[1]);
    if (!_isValidLahoreCoordinate(lat, lng)) return null;
    return LatLng(lat!, lng!);
  }

  Future<void> _cacheLatLng(SharedPreferences prefs, String name, double lat, double lng) async {
    if (!_isValidLahoreCoordinate(lat, lng)) return;
    await prefs.setString('geo_${_key(name)}', '$lat,$lng');
  }

  String? _firstString(Map<String, dynamic> d, List<String> fields) {
    for (final f in fields) {
      final v = d[f];
      if (v == null) continue;
      final s = v.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
    }
    return null;
  }

  double? _firstDouble(Map<String, dynamic> d, List<String> fields) {
    for (final f in fields) {
      final v = d[f];
      if (v == null) continue;
      if (v is num) return v.toDouble();
      final parsed = double.tryParse(v.toString());
      if (parsed != null) return parsed;
    }
    return null;
  }

  String? _firstExistingField(Map<String, dynamic> d, List<String> fields) {
    for (final f in fields) {
      if (d.containsKey(f)) return f;
    }
    return null;
  }

  List<String> _aliasesFromFields(Map<String, dynamic> d, List<String> fields) {
    final out = <String>{};
    for (final f in fields) {
      final v = d[f];
      if (v == null) continue;
      if (v is List) {
        out.addAll(v.map((e) => e.toString().trim()).where((e) => e.isNotEmpty));
      } else {
        out.addAll(_splitNames(v.toString()));
      }
    }
    return out.toList()..sort();
  }

  List<String> _namesFromViaFields(Map<String, dynamic> d, List<String> fields) {
    final out = <String>{};
    for (final f in fields) {
      final v = d[f];
      if (v == null) continue;
      if (v is List) {
        out.addAll(v.map((e) => _cleanStopName(e.toString())).where((e) => e.isNotEmpty));
      } else {
        out.addAll(_splitNames(v.toString()));
      }
    }
    return out.toList()..sort();
  }

  List<String> _splitNames(String raw) {
    return raw
        .split(RegExp(r'[,;>|/\n]+'))
        .map(_cleanStopName)
        .where((e) => e.isNotEmpty && e.length > 2)
        .toSet()
        .toList();
  }

  String _cleanStopName(String s) {
    return s
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\-–—>]+'), '')
        .replaceAll(RegExp(r'[\-–—>]+$'), '')
        .trim();
  }

  String _key(String s) => _cleanStopName(s).toLowerCase();

  bool _isValidLahoreCoordinate(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    if (lat == 0 || lng == 0) return false;
    return lat >= _lahoreLatMin && lat <= _lahoreLatMax && lng >= _lahoreLngMin && lng <= _lahoreLngMax;
  }

  // ══════════════════════════════════════════════════════════════════
  //  SEARCH + NEAREST STOP
  // ══════════════════════════════════════════════════════════════════

  double _haversine(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadiusKm = 6371.0;
    final double dLat = (lat2 - lat1) * pi / 180.0;
    final double dLon = (lon2 - lon1) * pi / 180.0;
    final double radLat1 = lat1 * pi / 180.0;
    final double radLat2 = lat2 * pi / 180.0;

    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(radLat1) * cos(radLat2) * sin(dLon / 2) * sin(dLon / 2);
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusKm * c;
  }

  _Location? _nearestLocation(double lat, double lng) {
    _Location? best;
    double minDist = double.infinity;

    for (final loc in _allLocations) {
      if (!_isValidLahoreCoordinate(loc.lat, loc.lng)) continue;
      final double distance = _haversine(lat, lng, loc.lat!, loc.lng!);
      if (distance < minDist) {
        minDist = distance;
        best = loc;
      }
    }

    if (best == null) return null;
    if (minDist > _nearestAcceptableKm) return null;
    return best;
  }

  String _nearestStop(double lat, double lng) {
    final loc = _nearestLocation(lat, lng);
    return loc?.name ?? 'My Location';
  }

  Future<void> _useMyLocation(
      Function(String nearest, {double? lat, double? lng}) onResult,
      ) async {
    if (_gettingLocation) return;
    setState(() => _gettingLocation = true);

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();

      if (permission == LocationPermission.deniedForever) {
        _showSnack(
          widget.language == 'Urdu'
              ? 'جی پی ایس اجازت درکار ہے — Settings کھولیں'
              : widget.language == 'Roman Urdu'
              ? 'GPS permission chahiye — Settings mein jaein'
              : 'GPS permission needed — open Settings',
          Colors.redAccent,
        );
        return;
      }

      if (permission == LocationPermission.denied) {
        _showSnack(
          widget.language == 'Urdu'
              ? 'جی پی ایس اجازت نہیں ملی'
              : widget.language == 'Roman Urdu'
              ? 'GPS permission nahi mili'
              : 'GPS permission denied',
          Colors.redAccent,
        );
        return;
      }

      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 12),
      );

      final nearestLoc = _nearestLocation(position.latitude, position.longitude);
      final String nearest = nearestLoc?.name ?? 'My Location';

      _currentGpsLat = position.latitude;
      _currentGpsLng = position.longitude;
      _currentGpsNearestStop = nearest;

      onResult(nearest, lat: position.latitude, lng: position.longitude);

      if (nearestLoc != null) {
        final km = _haversine(position.latitude, position.longitude, nearestLoc.lat!, nearestLoc.lng!);
        _showSnack(
          widget.language == 'Urdu'
              ? 'قریب ترین اسٹاپ: ${nearestLoc.name} (${km.toStringAsFixed(1)} km)'
              : widget.language == 'Roman Urdu'
              ? 'Qareebi stop: ${nearestLoc.name} (${km.toStringAsFixed(1)} km)'
              : 'Nearest stop: ${nearestLoc.name} (${km.toStringAsFixed(1)} km)',
          const Color(0xFF27AE60),
        );
      }
    } catch (e) {
      debugPrint('GPS error: $e');
      _showSnack(
        widget.language == 'Urdu'
            ? 'مقام نہیں مل سکا، دستی درج کریں'
            : widget.language == 'Roman Urdu'
            ? 'Location nahi mili, khud likhein'
            : 'Could not get location — enter manually',
        Colors.orange,
      );
    } finally {
      if (mounted) setState(() => _gettingLocation = false);
    }
  }


  // ══════════════════════════════════════════════════════════════════
  //  LIVE USER LOCATION ON HOME MAP
  // ══════════════════════════════════════════════════════════════════

  Future<void> _initLiveLocationOnMap({bool moveCamera = true, bool silent = false}) async {
    if (_mapLocating) return;
    if (mounted) setState(() => _mapLocating = true);

    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!silent) {
          _showSnack(
            widget.language == 'Urdu'
                ? 'براہ کرم GPS / Location آن کریں'
                : widget.language == 'Roman Urdu'
                ? 'GPS / Location on karein'
                : 'Please turn on GPS / Location',
            Colors.orange,
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        if (!silent) {
          _showSnack(
            widget.language == 'Urdu'
                ? 'Location permission Settings سے enable کریں'
                : widget.language == 'Roman Urdu'
                ? 'Location permission Settings se enable karein'
                : 'Enable location permission from Settings',
            Colors.redAccent,
          );
        }
        return;
      }

      if (permission == LocationPermission.denied) {
        if (!silent) {
          _showSnack(
            widget.language == 'Urdu'
                ? 'Location permission نہیں ملی'
                : widget.language == 'Roman Urdu'
                ? 'Location permission nahi mili'
                : 'Location permission denied',
            Colors.redAccent,
          );
        }
        return;
      }

      final Position firstPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 12),
      );
      _updateLiveMapLocation(firstPosition, moveCamera: moveCamera);

      await _positionStream?.cancel();
      _positionStream = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 12,
        ),
      ).listen(
            (position) => _updateLiveMapLocation(position, moveCamera: false),
        onError: (error) => debugPrint('Live location stream error: $error'),
      );
    } catch (e) {
      debugPrint('Map live location error: $e');
      if (!silent) {
        _showSnack(
          widget.language == 'Urdu'
              ? 'Live location نہیں مل سکی'
              : widget.language == 'Roman Urdu'
              ? 'Live location nahi mili'
              : 'Could not get live location',
          Colors.orange,
        );
      }
    } finally {
      if (mounted) setState(() => _mapLocating = false);
    }
  }

  void _updateLiveMapLocation(Position position, {required bool moveCamera}) {
    final point = LatLng(position.latitude, position.longitude);
    final accuracy = position.accuracy.isFinite
        ? '±${position.accuracy.toStringAsFixed(0)} m'
        : '';

    if (mounted) {
      setState(() {
        _liveUserLocation = point;
        _liveLocationAccuracy = accuracy;
      });
    }

    if (moveCamera) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (!mounted) return;
        try {
          _mapController.move(point, 15.5);
        } catch (_) {}
      });
    }
  }

  void _centerMapOnLiveLocation() {
    HapticFeedback.selectionClick();
    if (_liveUserLocation != null) {
      _mapController.move(_liveUserLocation!, 15.5);
    } else {
      _initLiveLocationOnMap(moveCamera: true);
    }
  }

  List<String> _filterQuery(String query) {
    if (query.trim().length < 2) return [];
    final q = query.toLowerCase().trim();

    final exact = <String>[];
    final startsWith = <String>[];
    final contains = <String>[];
    final aliasMatch = <String>[];
    final modeMatch = <String>[];

    for (final loc in _allLocations) {
      final name = loc.name.toLowerCase();
      final aliases = loc.aliases.map((a) => a.toLowerCase()).toList();
      final modes = loc.modes.map((m) => m.toLowerCase()).toList();

      if (name == q) {
        exact.add(loc.name);
      } else if (name.startsWith(q)) {
        startsWith.add(loc.name);
      } else if (name.contains(q)) {
        contains.add(loc.name);
      } else if (aliases.any((a) => a.contains(q))) {
        aliasMatch.add(loc.name);
      } else if (modes.any((m) => m.contains(q))) {
        modeMatch.add(loc.name);
      }
    }

    final result = <String>{...exact, ...startsWith, ...contains, ...aliasMatch, ...modeMatch}.toList();
    return result.take(10).toList();
  }

  _Location? _findLocation(String name) {
    final lower = name.toLowerCase().trim();
    if (lower.isEmpty) return null;

    for (final l in _allLocations) {
      if (l.name.toLowerCase() == lower) return l;
    }
    for (final l in _allLocations) {
      if (l.aliases.any((a) => a.toLowerCase() == lower)) return l;
    }
    for (final l in _allLocations) {
      if (l.name.toLowerCase().startsWith(lower)) return l;
    }
    for (final l in _allLocations) {
      if (l.name.toLowerCase().contains(lower)) return l;
    }
    for (final l in _allLocations) {
      if (l.aliases.any((a) => a.toLowerCase().contains(lower))) return l;
    }
    return null;
  }

  String? _validateRoute(String src, String dest) {
    if (src.isEmpty || dest.isEmpty) return _loc('fillBoth');
    if (src.toLowerCase() == dest.toLowerCase()) return _loc('sameLocation');

    final srcLoc = _findLocation(src);
    final destLoc = _findLocation(dest);

    if (srcLoc == null && src != 'My Location') {
      return _loc('sourceNotFound').replaceAll('{name}', src);
    }
    if (destLoc == null) {
      return _loc('destNotFound').replaceAll('{name}', dest);
    }

    if (srcLoc != null && !_isValidLahoreCoordinate(srcLoc.lat, srcLoc.lng)) {
      return 'GoLahore is currently available only inside Lahore.';
    }
    if (destLoc != null && !_isValidLahoreCoordinate(destLoc.lat, destLoc.lng)) {
      return 'GoLahore is currently available only inside Lahore.';
    }
    return null;
  }

  // ══════════════════════════════════════════════════════════════════
  //  WEATHER + PROFILE
  // ══════════════════════════════════════════════════════════════════

  Future<void> _fetchWeather() async {
    if (!mounted) return;
    setState(() => _weatherLoading = true);
    final info = await WeatherService.fetchLahore();
    if (!mounted) return;
    setState(() {
      _weather = info ?? WeatherInfo.defaultLahore();
      _weatherLoading = false;
      if (_weather.isRain) rainAdvisoryText = _weather.rainAdvisory(widget.language);
    });
  }

  Future<void> _loadUserProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _profileLoading = false);
      return;
    }

    final authEmail = user.email?.trim() ?? '';
    final authName = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : authEmail.split('@').first;

    if (mounted) {
      setState(() {
        _displayName = authName;
        _displayEmail = authEmail;
        _nameController.text = authName;
        _emailController.text = authEmail;
        _profileLoading = false;
      });
    }

    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      if (!mounted || !doc.exists) return;
      final data = doc.data()!;
      final fsName = (data['name'] as String?)?.trim() ?? '';
      final fsEmail = (data['email'] as String?)?.trim() ?? '';
      setState(() {
        _displayName = fsName.isNotEmpty ? fsName : authName;
        _displayEmail = fsEmail.isNotEmpty ? fsEmail : authEmail;
        _nameController.text = _displayName;
        _emailController.text = _displayEmail;
      });
    } catch (e) {
      debugPrint('Profile error: $e');
    }
  }

  Future<void> _saveProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
      }, SetOptions(merge: true));
      await user.updateDisplayName(_nameController.text.trim());

      final newPass = _passController.text.trim();
      if (newPass.length >= 8) {
        try {
          await user.updatePassword(newPass);
          _passController.clear();
        } on FirebaseAuthException catch (e) {
          if (e.code == 'requires-recent-login') {
            if (mounted) {
              _showSnack(
                widget.language == 'Urdu'
                    ? 'پاس ورڈ بدلنے کے لیے دوبارہ لاگ ان کریں'
                    : widget.language == 'Roman Urdu'
                    ? 'Password badlne ke liye dobara login karein'
                    : 'Please login again to change password',
                Colors.orangeAccent,
              );
            }
            return;
          }
          rethrow;
        }
      }

      if (!mounted) return;
      setState(() {
        _displayName = _nameController.text.trim();
        _displayEmail = _emailController.text.trim();
      });
      _showSnack(_loc('profileSaved'), Colors.green);
    } catch (e) {
      if (mounted) _showSnack(_loc('profileSaveError'), Colors.redAccent);
    }
  }

  Future<void> _handleSaveRoute() async {
    HapticFeedback.lightImpact();
    if (_lastSource.isEmpty || _lastDestination.isEmpty) {
      _showSnack(_loc('searchFirst'), Colors.grey.shade700);
      return;
    }
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      if (_currentRouteSaved) {
        await RoutesSaveService.deleteRoute(source: _lastSource, destination: _lastDestination);
        setState(() => _currentRouteSaved = false);
        _showSnack(_loc('routeUnsaved'), Colors.grey.shade700);
      } else {
        await RoutesSaveService.saveRoute(
          source: _lastSource,
          destination: _lastDestination,
          type: _lastType.isNotEmpty ? _lastType : 'Public',
        );
        setState(() => _currentRouteSaved = true);
        _showSnack(_loc('routeSaved'), _orange);
      }
    } catch (e) {
      _showSnack(_loc('saveFailed'), Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ══════════════════════════════════════════════════════════════════
  //  SEARCH DIALOG
  // ══════════════════════════════════════════════════════════════════

  void _openSearchDialog() {
    List<String> srcSugg = [];
    List<String> dstSugg = [];
    bool showSrc = false;
    bool showDst = false;
    String? modalError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          void filterSource(String q) {
            final res = _filterQuery(q);
            if (_currentGpsNearestStop != null && q.trim() != _currentGpsNearestStop) {
              _currentGpsLat = null;
              _currentGpsLng = null;
              _currentGpsNearestStop = null;
            }
            setModal(() {
              srcSugg = res;
              showSrc = res.isNotEmpty;
              modalError = null;
            });
          }

          void filterDest(String q) {
            final res = _filterQuery(q);
            setModal(() {
              dstSugg = res;
              showDst = res.isNotEmpty;
              modalError = null;
            });
          }

          return Container(
            decoration: BoxDecoration(
              color: _card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 30, offset: const Offset(0, -8))],
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              left: 20,
              right: 20,
              top: 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDarkMode ? Colors.white24 : Colors.black26,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [_orange, _orangeLight]),
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                        ),
                        child: const Icon(Icons.route_rounded, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _loc('planRoute'),
                          style: TextStyle(color: _textPrimary, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                        ),
                      ),
                      if (_locationsLoading)
                        Row(
                          children: [
                            SizedBox(width: 12, height: 12, child: CircularProgressIndicator(color: _orange, strokeWidth: 1.5)),
                            const SizedBox(width: 6),
                            Text(_loc('loading'), style: TextStyle(color: _textSecond, fontSize: 10)),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.language == 'Urdu'
                        ? 'اپنی روانگی اور منزل منتخب کریں، GoLahore آپ کے لیے بہترین روٹ تلاش کرے گا۔'
                        : widget.language == 'Roman Urdu'
                        ? 'Apni source aur destination select karein, GoLahore best route suggest karega.'
                        : 'Choose your source and destination to find the best route across Lahore.',
                    style: TextStyle(color: _textSecond.withOpacity(0.72), fontSize: 11, height: 1.35, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 16),
                  _inputField(
                    controller: _sourceController,
                    hint: _loc('source'),
                    icon: Icons.my_location_rounded,
                    iconColor: const Color(0xFF27AE60),
                    onChanged: filterSource,
                    hasError: modalError != null &&
                        _findLocation(_sourceController.text.trim()) == null &&
                        _sourceController.text.trim().isNotEmpty &&
                        _sourceController.text.trim() != 'My Location',
                  ),
                  if (showSrc)
                    _suggestionList(
                      srcSugg,
                      onSelect: (val) {
                        _sourceController.text = val;
                        _currentGpsLat = null;
                        _currentGpsLng = null;
                        _currentGpsNearestStop = null;
                        setModal(() {
                          srcSugg = [];
                          showSrc = false;
                          modalError = null;
                        });
                      },
                    ),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => _useMyLocation((nearest, {lat, lng}) {
                      _sourceController.text = nearest;
                      _currentGpsLat = lat;
                      _currentGpsLng = lng;
                      _currentGpsNearestStop = nearest;
                      setModal(() {
                        srcSugg = [];
                        showSrc = false;
                        modalError = null;
                      });
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFF27AE60).withOpacity(0.10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF27AE60).withOpacity(0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _gettingLocation
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Color(0xFF27AE60), strokeWidth: 1.5))
                              : const Icon(Icons.gps_fixed_rounded, color: Color(0xFF27AE60), size: 15),
                          const SizedBox(width: 8),
                          Text(
                            widget.language == 'Urdu'
                                ? '📍 میری موجودہ جگہ استعمال کریں'
                                : widget.language == 'Roman Urdu'
                                ? '📍 Meri location istemal karein'
                                : '📍 Use my current location',
                            style: const TextStyle(color: Color(0xFF27AE60), fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        final tmp = _sourceController.text;
                        _sourceController.text = _destinationController.text;
                        _destinationController.text = tmp;
                        _currentGpsLat = null;
                        _currentGpsLng = null;
                        _currentGpsNearestStop = null;
                        setModal(() => modalError = null);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: _orange.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _orange.withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.swap_vert_rounded, color: _orange, size: 20),
                            const SizedBox(width: 6),
                            Text(_loc('swapTip'), style: const TextStyle(color: _orange, fontSize: 12, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _inputField(
                    controller: _destinationController,
                    hint: _loc('destination'),
                    icon: Icons.location_on_rounded,
                    iconColor: Colors.redAccent,
                    onChanged: filterDest,
                    hasError: modalError != null &&
                        _findLocation(_destinationController.text.trim()) == null &&
                        _destinationController.text.trim().isNotEmpty,
                  ),
                  if (showDst)
                    _suggestionList(
                      dstSugg,
                      onSelect: (val) {
                        _destinationController.text = val;
                        setModal(() {
                          dstSugg = [];
                          showDst = false;
                          modalError = null;
                        });
                      },
                    ),
                  if (modalError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              modalError!,
                              style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w500, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _aiShieldSearchToggle(),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _orange,
                        foregroundColor: Colors.white,
                        elevation: 6,
                        shadowColor: _orange.withOpacity(0.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _isSearching
                          ? null
                          : () async {
                        final src = _sourceController.text.trim();
                        final dest = _destinationController.text.trim();
                        final err = _validateRoute(src, dest);
                        if (err != null) {
                          setModal(() => modalError = err);
                          HapticFeedback.mediumImpact();
                          return;
                        }

                        Navigator.pop(ctx);

                        final srcLoc = _findLocation(src);
                        final destLoc = _findLocation(dest);

                        final bool usingCurrentGpsLocation = _currentGpsNearestStop != null &&
                            src == _currentGpsNearestStop &&
                            _currentGpsLat != null &&
                            _currentGpsLng != null;

                        final double? finalSourceLat = usingCurrentGpsLocation ? _currentGpsLat : srcLoc?.lat;
                        final double? finalSourceLng = usingCurrentGpsLocation ? _currentGpsLng : srcLoc?.lng;

                        setState(() {
                          displaySearchText = '$src → $dest';
                          _isSearching = true;
                          _lastSource = src;
                          _lastDestination = dest;
                          _currentRouteSaved = false;
                          _lastType = selectedFilter == 'HybridWalk' ? 'Hybrid' : 'Public';
                        });

                        await Future.delayed(const Duration(milliseconds: 200));
                        if (!mounted) return;
                        setState(() => _isSearching = false);

                        if (selectedFilter == 'HybridWalk') {
                          Navigator.push(
                            context,
                            _pageRoute(
                              HybridTransportRoutesScreen(
                                language: widget.language,
                                source: src,
                                destination: dest,
                                sourceLat: finalSourceLat,
                                sourceLng: finalSourceLng,
                                destLat: destLoc?.lat,
                                destLng: destLoc?.lng,
                              ),
                            ),
                          );
                        } else if (selectedFilter == 'PublicCheap') {
                          Navigator.push(
                            context,
                            _pageRoute(
                              PublicTransportRoutesScreen(
                                language: widget.language,
                                source: src,
                                destination: dest,
                                sourceLat: finalSourceLat,
                                sourceLng: finalSourceLng,
                                destLat: destLoc?.lat,
                                destLng: destLoc?.lng,
                              ),
                            ),
                          );
                        } else {
                          Navigator.push(
                            context,
                            _pageRoute(
                              RouteResultScreen(
                                language: widget.language,
                                source: src,
                                destination: dest,
                                sourceLat: finalSourceLat,
                                sourceLng: finalSourceLng,
                                destLat: destLoc?.lat,
                                destLng: destLoc?.lng,
                              ),
                            ),
                          );
                        }
                      },
                      child: _isSearching
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                          : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.search_rounded, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            _loc('search'),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 1.0),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  UI WIDGETS
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    _refreshLanguageText();
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: _bg,
      drawer: _buildDrawer(),
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: isDarkMode ? 0.35 : 0.15,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                _buildFilterChipsGrid(),
                const SizedBox(height: 8),
                Expanded(child: _buildMapArea()),
                _buildBottomNav(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _scaffoldKey.currentState?.openDrawer(),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _card.withOpacity(0.9),
                borderRadius: BorderRadius.circular(13),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8)],
              ),
              child: Icon(Icons.menu_rounded, color: _textPrimary, size: 22),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ScaleTransition(
              scale: _searchPulse,
              child: GestureDetector(
                onTap: _openSearchDialog,
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: _card.withOpacity(0.95),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 3))],
                    border: Border.all(color: _orange.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: _orange, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          displaySearchText,
                          style: TextStyle(color: _textSecond, fontSize: 13, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                      if (_isSearching)
                        const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: _orange, strokeWidth: 2)),
                      if (_locationsLoading)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: SizedBox(width: 12, height: 12, child: CircularProgressIndicator(color: _orange.withOpacity(0.5), strokeWidth: 1.5)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _fetchWeather,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: _card.withOpacity(0.9),
                borderRadius: BorderRadius.circular(13),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 6)],
              ),
              child: _weatherLoading
                  ? const Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 1.5, color: _orange)))
                  : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_weather.emoji, style: const TextStyle(fontSize: 14)),
                  const SizedBox(width: 4),
                  Text(_weather.displayTemp, style: TextStyle(color: _textPrimary, fontSize: 15, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChipsGrid() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          _filterChip(
            key: 'PublicCheap',
            label: widget.language == 'Urdu' ? 'عوامی' : 'Public',
            sub: widget.language == 'Urdu' ? 'سب سے سستا' : 'Cheapest',
            icon: Icons.directions_bus_rounded,
            color: const Color(0xFF27AE60),
          ),
          const SizedBox(width: 12),
          _filterChip(
            key: 'HybridWalk',
            label: widget.language == 'Urdu' ? 'ہائبرڈ' : 'Hybrid',
            sub: widget.language == 'Urdu' ? 'کم پیدل' : 'Least Walk',
            icon: Icons.shuffle_rounded,
            color: const Color(0xFF5B9BD5),
          ),
        ],
      ),
    );
  }

  Widget _filterChip({required String key, required String label, required String sub, required IconData icon, required Color color}) {
    final bool sel = selectedFilter == key;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => selectedFilter = sel ? null : key);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: sel ? color : color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: sel ? color : color.withOpacity(0.2), width: sel ? 1.5 : 1),
            boxShadow: sel ? [BoxShadow(color: color.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 4))] : [],
          ),
          child: Column(
            children: [
              Icon(icon, color: sel ? Colors.white : color, size: 22),
              const SizedBox(height: 5),
              Text(label, textAlign: TextAlign.center, style: TextStyle(color: sel ? Colors.white : color, fontSize: 12, fontWeight: FontWeight.w700)),
              Text(sub, textAlign: TextAlign.center, style: TextStyle(color: sel ? Colors.white70 : color.withOpacity(0.6), fontSize: 10, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }

  void _openFullMap() {
    FocusScope.of(context).unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(_pageRoute(
        GoLahoreMapScreen(
          language: widget.language,
          sourceName: _lastSource,
          destName: _lastDestination,
        ),
      ));
    });
  }

  Widget _buildMapArea() {
    final nearest = _liveUserLocation == null
        ? null
        : _nearestLocation(_liveUserLocation!.latitude, _liveUserLocation!.longitude);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDarkMode ? 0.35 : 0.16),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _liveUserLocation ?? _lahoreCenter,
                initialZoom: _liveUserLocation == null ? 12.0 : 15.5,
                minZoom: 11,
                maxZoom: 18,
                cameraConstraint: CameraConstraint.contain(
                  bounds: LatLngBounds(
                    const LatLng(_lahoreLatMin, _lahoreLngMin),
                    const LatLng(_lahoreLatMax, _lahoreLngMax),
                  ),
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.golahore.app',
                ),
                if (_liveUserLocation != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _liveUserLocation!,
                        width: 86,
                        height: 86,
                        child: AnimatedBuilder(
                          animation: _searchPulse,
                          builder: (_, __) {
                            return Stack(
                              alignment: Alignment.center,
                              children: [
                                Transform.scale(
                                  scale: _searchPulse.value,
                                  child: Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      color: Colors.blueAccent.withOpacity(0.16),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.blueAccent.withOpacity(0.35),
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: Colors.blueAccent,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 3),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.blueAccent.withOpacity(0.55),
                                        blurRadius: 12,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(Icons.person_pin_circle_rounded, color: Colors.white, size: 15),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                const RichAttributionWidget(
                  attributions: [TextSourceAttribution('OpenStreetMap contributors')],
                ),
              ],
            ),

            // Soft overlay so the map looks intentional inside the dashboard.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(isDarkMode ? 0.10 : 0.03),
                        Colors.transparent,
                        Colors.black.withOpacity(isDarkMode ? 0.28 : 0.08),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            Positioned(
              top: 12,
              right: 12,
              child: Column(
                children: [
                  _zoomBtn(Icons.add_rounded, () => _mapController.move(_mapController.camera.center, (_mapController.camera.zoom + 1).clamp(5, 18))),
                  const SizedBox(height: 6),
                  _zoomBtn(Icons.remove_rounded, () => _mapController.move(_mapController.camera.center, (_mapController.camera.zoom - 1).clamp(5, 18))),
                  const SizedBox(height: 6),
                  _zoomBtn(
                    _mapLocating ? Icons.hourglass_empty_rounded : Icons.my_location_rounded,
                    _centerMapOnLiveLocation,
                  ),
                ],
              ),
            ),

            Positioned(
              top: 12,
              left: 12,
              child: GestureDetector(
                onTap: _openFullMap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: isDarkMode ? Colors.black.withOpacity(0.68) : Colors.white.withOpacity(0.94),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isDarkMode ? Colors.white24 : _orange.withOpacity(0.45)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDarkMode ? 0.25 : 0.10),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.open_in_full_rounded, color: isDarkMode ? Colors.white70 : _orange, size: 14),
                      const SizedBox(width: 5),
                      Text(
                        widget.language == 'Urdu' ? 'مکمل نقشہ' : 'Full Map',
                        style: TextStyle(
                          color: isDarkMode ? Colors.white : const Color(0xFF111111),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                decoration: BoxDecoration(
                  color: isDarkMode ? const Color(0xFF111111).withOpacity(0.88) : Colors.white.withOpacity(0.96),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDarkMode ? Colors.white12 : _orange.withOpacity(0.35)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDarkMode ? 0.30 : 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: (_liveUserLocation == null ? _orange : Colors.blueAccent).withOpacity(0.14),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: (_liveUserLocation == null ? _orange : Colors.blueAccent).withOpacity(0.40),
                        ),
                      ),
                      child: _mapLocating
                          ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(strokeWidth: 2, color: _orange),
                      )
                          : Icon(
                        _liveUserLocation == null ? Icons.gps_not_fixed_rounded : Icons.my_location_rounded,
                        color: _liveUserLocation == null ? _orange : Colors.blueAccent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _liveUserLocation == null
                                ? (widget.language == 'Urdu'
                                ? 'Live location حاصل کریں'
                                : widget.language == 'Roman Urdu'
                                ? 'Live location hasil karein'
                                : 'Show your live location')
                                : (widget.language == 'Urdu'
                                ? 'آپ اس وقت یہاں ہیں'
                                : widget.language == 'Roman Urdu'
                                ? 'Aap is waqt yahan hain'
                                : 'You are here right now'),
                            style: TextStyle(
                              color: _screenTextPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _liveUserLocation == null
                                ? (widget.language == 'Urdu'
                                ? 'GPS allow کریں تاکہ current position map پر آئے'
                                : widget.language == 'Roman Urdu'
                                ? 'GPS allow karein taake map par location aaye'
                                : 'Allow GPS to show your current position on the map')
                                : '${nearest?.name ?? 'Current GPS position'}${_liveLocationAccuracy.isNotEmpty ? ' • $_liveLocationAccuracy' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _screenTextSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _centerMapOnLiveLocation,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: _orange,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _liveUserLocation == null
                              ? (widget.language == 'Urdu' ? 'آن کریں' : 'Enable')
                              : (widget.language == 'Urdu' ? 'مرکز' : 'Center'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _zoomBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }

  Widget _buildBottomNav() {
    final items = [
      _NavItem(
        icon: Icons.map_outlined,
        label: widget.language == 'Urdu' ? 'میپ' : 'Map',
        color: _textSecond,
        onTap: _openFullMap,
      ),
      _NavItem(
        icon: Icons.flag_rounded,
        label: widget.language == 'Urdu' ? 'رپورٹ' : 'Report',
        color: _textSecond,
        onTap: () => Navigator.push(context, _pageRoute(CommunityReportScreen(language: widget.language, lastTripSource: _lastSource, lastTripDestination: _lastDestination))),
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: _card,
        border: Border(top: BorderSide(color: _divider, width: 1)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 10, offset: const Offset(0, -3))],
      ),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: items.map(_bottomNavBtn).toList()),
    );
  }

  Widget _bottomNavBtn(_NavItem item) {
    return GestureDetector(
      onTap: item.onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(item.icon, color: item.color, size: 24),
            const SizedBox(height: 3),
            Text(item.label, style: TextStyle(color: item.color, fontSize: 10, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _suggestionList(List<String> items, {required Function(String) onSelect}) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _divider),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: items.asMap().entries.map((entry) {
          final i = entry.key;
          final name = entry.value;
          final loc = _findLocation(name);
          final modes = loc?.modes ?? [];
          return Column(
            children: [
              InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelect(name);
                },
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Icon(Icons.place_rounded, color: _orange, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: TextStyle(color: _textPrimary, fontSize: 14, fontWeight: FontWeight.w500)),
                            if (modes.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 4,
                                runSpacing: 3,
                                children: modes.map((mode) {
                                  final color = _modeColors[mode] ?? _orange;
                                  final icon = _modeIcons[mode] ?? Icons.directions_rounded;
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: color.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: color.withOpacity(0.3)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(icon, color: color, size: 10),
                                        const SizedBox(width: 3),
                                        Text(mode, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700)),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Icon(Icons.north_west_rounded, color: _textSecond, size: 14),
                    ],
                  ),
                ),
              ),
              if (i < items.length - 1) Divider(height: 1, color: _divider, indent: 14, endIndent: 14),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required Color iconColor,
    required Function(String) onChanged,
    bool hasError = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: hasError ? Colors.redAccent : _divider, width: hasError ? 1.5 : 1.0),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(color: _textPrimary, fontSize: 15),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: hasError ? Colors.redAccent : iconColor, size: 22),
          hintText: hint,
          hintStyle: TextStyle(color: _textSecond, fontSize: 14),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  DRAWER + DIALOGS
  // ══════════════════════════════════════════════════════════════════

  Widget _buildDrawer() {
    final avatarLetter = _displayName.isNotEmpty
        ? _displayName[0].toUpperCase()
        : _displayEmail.isNotEmpty
        ? _displayEmail[0].toUpperCase()
        : 'U';
    final shownName = _displayName.isNotEmpty
        ? _displayName
        : _displayEmail.isNotEmpty
        ? _displayEmail.split('@').first
        : '---';

    return Drawer(
      backgroundColor: _card,
      width: MediaQuery.of(context).size.width * 0.82,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 52, 20, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDarkMode ? [(_screenDark ? const Color(0xFF1A1A1A) : Colors.white), const Color(0xFF2A2A2A)] : [_orange, _orangeLight],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [_orange, _orangeLight]),
                    boxShadow: [BoxShadow(color: _orange.withOpacity(0.4), blurRadius: 12)],
                  ),
                  child: _profileLoading
                      ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)))
                      : Center(child: Text(avatarLetter, style: TextStyle(color: _screenTextPrimary, fontSize: 26, fontWeight: FontWeight.w800))),
                ),
                const SizedBox(height: 14),
                _profileLoading
                    ? _shimmerText(width: 120, height: 18)
                    : Text(shownName, style: TextStyle(color: _screenTextPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                _profileLoading
                    ? _shimmerText(width: 180, height: 13)
                    : Text(_displayEmail, style: TextStyle(color: Colors.white.withOpacity(0.65), fontSize: 12)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _drawerSection(widget.language == 'Urdu' ? 'مین مینو' : 'MAIN MENU'),
                _drawerTile(Icons.home_rounded, widget.language == 'Urdu' ? 'ہوم' : 'Home', onTap: () => Navigator.pop(context)),
                _drawerTile(Icons.history_rounded, widget.language == 'Urdu' ? 'سفر کی تاریخ' : 'Travel History', onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, _pageRoute(TravelHistoryScreen(language: widget.language)));
                }),
                _drawerTile(Icons.bookmark_added_rounded, widget.language == 'Urdu' ? 'محفوظ راستے' : 'Saved Routes', onTap: () async {
                  Navigator.pop(context);
                  final result = await Navigator.push<Map<String, String>>(
                    context,
                    MaterialPageRoute(builder: (_) => SavedRoutesScreen(language: widget.language)),
                  );
                  if (result != null && mounted) {
                    _sourceController.text = result['from'] ?? '';
                    _destinationController.text = result['to'] ?? '';
                    _currentGpsLat = null;
                    _currentGpsLng = null;
                    _currentGpsNearestStop = null;
                    setState(() => displaySearchText = '${result['from']} → ${result['to']}');
                    _openSearchDialog();
                  }
                }),
                const SizedBox(height: 4),
                _drawerSection(widget.language == 'Urdu' ? 'کمیونٹی' : 'COMMUNITY'),
                _drawerTile(Icons.people_alt_rounded, widget.language == 'Urdu' ? 'کمیونٹی رپورٹس' : 'Community Reports', onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, _pageRoute(CommunityReportScreen(language: widget.language, lastTripSource: _lastSource, lastTripDestination: _lastDestination)));
                }),
                _drawerTile(Icons.security_rounded, widget.language == 'Urdu' ? 'حفاظتی موڈ' : 'Safety Mode', onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, _pageRoute(SafetyModeScreen(language: widget.language)));
                }),
                _drawerTile(Icons.local_taxi_rounded, widget.language == 'Urdu' ? 'پرائیویٹ بکنگ' : 'Private Booking', onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, _pageRoute(PrivateTransportBookingScreen(language: widget.language)));
                }),
                const SizedBox(height: 4),
                _drawerSection(widget.language == 'Urdu' ? 'ترتیبات' : 'SETTINGS'),
                _drawerTile(Icons.manage_accounts_rounded, widget.language == 'Urdu' ? 'اکاؤنٹ کی ترتیبات' : 'Account Settings', onTap: () {
                  Navigator.pop(context);
                  _showSettingsDialog();
                }),
                _drawerTile(Icons.language_rounded, widget.language == 'Urdu' ? 'زبان تبدیل کریں' : widget.language == 'Roman Urdu' ? 'Zaban Badlein' : 'Change Language', badge: widget.language == 'Urdu' ? 'اردو' : widget.language == 'Roman Urdu' ? 'Roman' : 'EN', onTap: () {
                  Navigator.pop(context);
                  _showLanguageDialog();
                }),
                _drawerTile(
                  isDarkMode ? Icons.wb_sunny_rounded : Icons.nightlight_round,
                  isDarkMode ? (widget.language == 'Urdu' ? 'لائٹ موڈ' : 'Light Mode') : (widget.language == 'Urdu' ? 'ڈارک موڈ' : 'Dark Mode'),
                  onTap: () {
                    setState(() => isDarkMode = !isDarkMode);
                    _saveThemePreference(isDarkMode);
                  },
                  trailing: Switch(
                    value: isDarkMode,
                    onChanged: (v) {
                      setState(() => isDarkMode = v);
                      _saveThemePreference(v);
                    },
                    activeColor: _orange,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                _drawerTile(Icons.notifications_rounded, widget.language == 'Urdu' ? 'اطلاعات' : 'Notifications', onTap: () => _showSnack(_loc('noNotif'), _card)),
                _drawerTile(Icons.support_agent_rounded, widget.language == 'Urdu' ? 'مدد اور سپورٹ' : 'Help & Support', onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, _pageRoute(HelpSupportScreen(language: widget.language)));
                }),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: _divider))),
            child: _drawerTile(Icons.logout_rounded, _loc('logout'), iconColor: Colors.redAccent, textColor: Colors.redAccent, onTap: _showLogoutConfirmation),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  void _showLogoutConfirmation() {
    showDialog(
      context: context,
      builder: (ctx) => _StyledDialog(
        isDark: isDarkMode,
        card: _card,
        title: _loc('logout'),
        titleColor: _textPrimary,
        content: _loc('logoutMsg'),
        contentColor: _textSecond,
        icon: Icons.logout_rounded,
        iconColor: Colors.redAccent,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_loc('cancel'), style: TextStyle(color: _textSecond))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseAuth.instance.signOut();
              if (!mounted) return;
              Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => TransportModeScreen(language: widget.language)), (r) => false);
            },
            child: Text(_loc('confirm')),
          ),
        ],
      ),
    );
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: _orange.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.manage_accounts_rounded, color: _orange, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(_loc('settingsTitle'), style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w700, fontSize: 17))),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _settingsField(_loc('editName'), _nameController, Icons.person_outline_rounded),
              const SizedBox(height: 14),
              _settingsField(_loc('editEmail'), _emailController, Icons.mail_outline_rounded),
              const SizedBox(height: 14),
              _settingsField(_loc('editPass'), _passController, Icons.lock_outline_rounded, isPass: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Colors.redAccent))),
          ElevatedButton(
            style: _primaryBtn,
            onPressed: () async {
              Navigator.pop(ctx);
              await _saveProfile();
            },
            child: Text(_loc('save')),
          ),
        ],
      ),
    );
  }

  void _showLanguageDialog() {
    final langs = ['English', 'Urdu', 'Roman Urdu'];
    final icons = [Icons.language_rounded, Icons.translate_rounded, Icons.history_edu_rounded];
    final subtitles = ['Official Language', 'اردو - قومی زبان', 'Urdu in English Script'];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: _card, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _orange.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.language_rounded, color: _orange, size: 20),
                ),
                const SizedBox(width: 12),
                Text(
                  widget.language == 'Urdu' ? 'زبان تبدیل کریں' : widget.language == 'Roman Urdu' ? 'Zaban Badlein' : 'Change Language',
                  style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ...List.generate(langs.length, (i) {
              final isSelected = widget.language == langs[i];
              return GestureDetector(
                onTap: () async {
                  Navigator.pop(ctx);
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('selected_language', langs[i]);
                  if (!mounted) return;
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => SearchRoutesScreen(language: langs[i])));
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected ? _orange.withOpacity(0.15) : _surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: isSelected ? _orange : Colors.white10, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: isSelected ? _orange : Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(10)),
                        child: Icon(icons[i], color: isSelected ? Colors.white : _textSecond, size: 20),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(langs[i], style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w700, fontSize: 16)),
                            Text(subtitles[i], style: TextStyle(color: _textSecond, fontSize: 12)),
                          ],
                        ),
                      ),
                      if (isSelected) Icon(Icons.check_circle_rounded, color: _orange, size: 22),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _shimmerText({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
    );
  }

  Widget _drawerSection(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(label, style: TextStyle(color: _orange, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
    );
  }

  Widget _drawerTile(
      IconData icon,
      String title, {
        required VoidCallback onTap,
        Color? iconColor,
        Color? textColor,
        String? badge,
        Widget? trailing,
      }) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: (iconColor ?? _orange).withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: iconColor ?? _orange, size: 18),
      ),
      title: Text(title, style: TextStyle(color: textColor ?? _textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
      trailing: trailing ??
          (badge != null
              ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: _orange.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
            child: Text(badge, style: const TextStyle(color: _orange, fontSize: 10, fontWeight: FontWeight.w700)),
          )
              : Icon(Icons.chevron_right_rounded, color: _textSecond, size: 18)),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _settingsField(String label, TextEditingController ctrl, IconData icon, {bool isPass = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: _textSecond, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          obscureText: isPass,
          style: TextStyle(color: _textPrimary, fontSize: 14),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: _orange, size: 18),
            filled: true,
            fillColor: _surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          ),
        ),
      ],
    );
  }

  PageRoute _pageRoute(Widget page) => PageRouteBuilder(
    pageBuilder: (_, __, ___) => page,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    opaque: true,
  );
}

// ══════════════════════════════════════════════════════════════════════
//  SMALL WIDGET MODELS
// ══════════════════════════════════════════════════════════════════════

class _StyledDialog extends StatelessWidget {
  final bool isDark;
  final Color card;
  final String title;
  final String content;
  final Color titleColor;
  final Color contentColor;
  final IconData icon;
  final Color iconColor;
  final List<Widget> actions;

  const _StyledDialog({
    required this.isDark,
    required this.card,
    required this.title,
    required this.content,
    required this.titleColor,
    required this.contentColor,
    required this.icon,
    required this.iconColor,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: iconColor.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: TextStyle(color: titleColor, fontWeight: FontWeight.w700, fontSize: 17))),
        ],
      ),
      content: Text(content, style: TextStyle(color: contentColor, fontSize: 14, height: 1.5)),
      actions: actions,
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
}