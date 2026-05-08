import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login_screen.dart';
import 'route_result_screen.dart';
import 'community_report_screen.dart';
import 'saved_routes_screen.dart';
import 'travel_history_screen.dart';
import 'safety_mode_screen.dart';
import 'help_support_screen.dart';
import 'public_transport_routes_screen.dart';
import 'hybrid_transport_routes_screen.dart';

// ══════════════════════════════════════════════════════════════════════
//  LOCATION MODEL
// ══════════════════════════════════════════════════════════════════════
class _Location {
  final String       name;
  final List<String> aliases;
  final double?      lat;
  final double?      lng;
  final List<String> modes;

  const _Location({
    required this.name,
    required this.aliases,
    this.lat,
    this.lng,
    required this.modes,
  });
}

// ══════════════════════════════════════════════════════════════════════
//  COMPLETE BUILT-IN LOCATIONS — 220 stops from all 5 transport modes
//  This is the OFFLINE fallback + instant search (no Firebase wait)
// ══════════════════════════════════════════════════════════════════════
const List<_Location> _kAllLocations = [
  _Location(name: 'Abid Market', lat: 31.5368, lng: 74.2938, modes: ['Electric Bus'], aliases: ['Abid Market Stop', 'Ferozepur Road Abid']),
  _Location(name: 'Adda Plot (Thokar Bypass)', lat: 31.3698, lng: 74.2688, modes: ['Electric Bus'], aliases: ['Adda Plot Stop', 'Thokar Bypass Stop']),
  _Location(name: 'Airport', lat: 31.5218, lng: 74.4038, modes: ['Qingqi/Van'], aliases: ['AIIAP', 'Allama Iqbal International Airport']),
  _Location(name: 'Akbar Chowk', lat: 31.4888, lng: 74.2458, modes: ['Electric Bus'], aliases: ['Akbar Chowk Township', 'Township Entry']),
  _Location(name: 'Ali Town', lat: 31.4455, lng: 74.2735, modes: ['Orange Line'], aliases: ['Ali Town OLMT', 'Ali Town Orange Line']),
  _Location(name: 'Anarkali', lat: 31.5682, lng: 74.3582, modes: ['Qingqi/Van'], aliases: ['Anarkali Bazaar', 'Anarkali Stop']),
  _Location(name: 'Askari 10', lat: 31.4748, lng: 74.2838, modes: ['Qingqi/Van'], aliases: ['Askari 10 Stop', 'Askari Ten']),
  _Location(name: 'Atari Saroba', lat: 31.4845, lng: 74.347, modes: ['Metro Bus'], aliases: ['Atari Saroba Metro', 'Saroba Station']),
  _Location(name: 'Awan Town', lat: 31.494, lng: 74.3175, modes: ['Orange Line'], aliases: ['Awan Town OLMT', 'Awan Town Station']),
  _Location(name: 'Azadi Chowk', lat: 31.5998, lng: 74.3188, modes: ['Metro Bus', 'Qingqi/Van'], aliases: ['Azadi Chowk Metro', 'Liberty Chowk Metro']),
  _Location(name: 'Babu Sabu', lat: 31.6302, lng: 74.3712, modes: ['Feeder Bus', 'Qingqi/Van'], aliases: ['Babu Sabu Bus Terminal', 'Babu Sabu Interchange']),
  _Location(name: 'Badami Bagh', lat: 31.5908, lng: 74.3438, modes: ['Qingqi/Van'], aliases: ['Badami Bagh Bus Terminal', 'Badami Bagh Stop']),
  _Location(name: 'Bagh-e-Jinnah (Lawrence Garden)', lat: 31.5518, lng: 74.3088, modes: ['Electric Bus'], aliases: ['Bagh-e-Jinnah Stop', 'Lawrence Garden', 'Lawrence Garden Stop']),
  _Location(name: 'Baghbanpura', lat: 31.5888, lng: 74.3958, modes: ['Electric Bus', 'Feeder Bus', 'Orange Line'], aliases: ['Bagh Ban Pura', 'Bagh Ban Pura OLMT', 'Baghbanpura Station', 'Baghbanpura Stop']),
  _Location(name: 'Bahria Town', lat: 31.4378, lng: 74.2698, modes: ['Feeder Bus', 'Qingqi/Van'], aliases: ['Bahria Town Lahore', 'Bahria Town Main Gate']),
  _Location(name: 'Bahria Town Gate', lat: 31.4378, lng: 74.2698, modes: ['Electric Bus'], aliases: ['Bahria Town Entry', 'Bahria Town Main Gate']),
  _Location(name: 'Barkat Market', lat: 31.5178, lng: 74.3288, modes: ['Qingqi/Van'], aliases: ['Barkat Market Stop', 'Barkat Mkt']),
  _Location(name: 'Bedian', lat: 31.4458, lng: 74.2848, modes: ['Qingqi/Van'], aliases: ['Bedian Stop']),
  _Location(name: 'Bedian Road', lat: 31.4458, lng: 74.2848, modes: ['Qingqi/Van'], aliases: ['Bedian Road Stop']),
  _Location(name: 'Bedian Road Chowk', lat: 31.4458, lng: 74.2848, modes: ['Electric Bus'], aliases: ['Bedian Chowk', 'Bedian Road Chowk Stop']),
  _Location(name: 'Bhatta Chowk', lat: 31.4958, lng: 74.3318, modes: ['Qingqi/Van'], aliases: ['Bhatta Chowk Stop']),
  _Location(name: 'Bhatti Chowk', lat: 31.5935, lng: 74.3205, modes: ['Feeder Bus', 'Metro Bus', 'Qingqi/Van'], aliases: ['Bhatti Chowk', 'Bhatti Chowk BRT', 'Bhatti Chowk Stop', 'Bhatti Gate', 'Bhatti Gate Area']),
  _Location(name: 'Bund Road', lat: 31.5228, lng: 74.3418, modes: ['Orange Line', 'Qingqi/Van'], aliases: ['Bund Road OLMT', 'Bund Road Station', 'Bund Road Stop']),
  _Location(name: 'Campus Bridge (PU)', lat: 31.5098, lng: 74.2668, modes: ['Electric Bus'], aliases: ['PU Campus Bridge', 'Punjab University Bridge']),
  _Location(name: 'Canal', lat: 31.549, lng: 74.328, modes: ['Feeder Bus', 'Metro Bus'], aliases: ['Canal Bridge Stop', 'Canal Road', 'Canal Road Metro', 'Canal Station', 'Canal Stop']),
  _Location(name: 'Canal Bank', lat: 31.4538, lng: 74.2948, modes: ['Qingqi/Van'], aliases: ['Canal Bank Road']),
  _Location(name: 'Canal Bank (Model Town Link)', lat: 31.5168, lng: 74.3468, modes: ['Electric Bus'], aliases: ['Canal Bank Model Town', 'Model Town Link Canal']),
  _Location(name: 'Canal Bank Road', lat: 31.4538, lng: 74.2948, modes: ['Electric Bus'], aliases: ['Canal Bank', 'Canal Bank Road Stop']),
  _Location(name: 'Canal Road', lat: 31.4818, lng: 74.3108, modes: ['Qingqi/Van'], aliases: ['Canal Road Stop']),
  _Location(name: 'Canal Road (Bund Road Chowk)', lat: 31.5538, lng: 74.3808, modes: ['Electric Bus'], aliases: ['Bund Road Chowk Canal', 'Bund Road Intersection']),
  _Location(name: 'Canal Road (Hussain Chowk)', lat: 31.5358, lng: 74.3628, modes: ['Electric Bus'], aliases: ['Hussain Chowk Canal Road', 'Hussain Chowk Stop']),
  _Location(name: 'Canal Road (Thokar)', lat: 31.4608, lng: 74.2898, modes: ['Electric Bus'], aliases: ['Canal Road Thokar Stop']),
  _Location(name: 'Canal View', lat: 31.4655, lng: 74.2932, modes: ['Orange Line', 'Qingqi/Van'], aliases: ['Canal View OLMT', 'Canal View OLMT Stop', 'Canal View Station']),
  _Location(name: 'Cantt', lat: 31.5108, lng: 74.3598, modes: ['Qingqi/Van'], aliases: ['Cantonment Stop', 'Lahore Cantt']),
  _Location(name: 'Cavalry Ground', lat: 31.5108, lng: 74.3598, modes: ['Qingqi/Van'], aliases: ['Cavalry Ground Stop']),
  _Location(name: 'Charing Cross', lat: 31.5458, lng: 74.3028, modes: ['Electric Bus'], aliases: ['CC Stop', 'Charing Cross Mall Road']),
  _Location(name: 'Chauburji', lat: 31.5495, lng: 74.3635, modes: ['Orange Line', 'Qingqi/Van'], aliases: ['Char Burji', 'Char Burji OLMT', 'Chauburji Metro', 'Chauburji OLMT', 'Chauburji Station']),
  _Location(name: 'Chungi Amar Sidhu', lat: 31.4975, lng: 74.344, modes: ['Electric Bus', 'Feeder Bus', 'Metro Bus', 'Qingqi/Van'], aliases: ['Amar Sidhu Chungi', 'Amar Sidhu Stop', 'Chungi Amar Sidhu Metro', 'Chungi Amar Sidhu Stop']),
  _Location(name: 'Circular Road', lat: 31.5802, lng: 74.3348, modes: ['Qingqi/Van'], aliases: ['Circular Road Stop', 'Lahore Circular Road']),
  _Location(name: 'Civil Secretariat', lat: 31.5828, lng: 74.3225, modes: ['Metro Bus'], aliases: ['Civil Secretariat BRT', 'Punjab Secretariat Stop']),
  _Location(name: 'Club Chowk', lat: 31.5578, lng: 74.3148, modes: ['Electric Bus'], aliases: ['Club Road Stop', 'Gymkhana Chowk']),
  _Location(name: 'DHA Phase 1', lat: 31.4698, lng: 74.3058, modes: ['Qingqi/Van'], aliases: ['Defence Phase 1']),
  _Location(name: 'DHA Phase 1 Chowk', lat: 31.4698, lng: 74.3058, modes: ['Electric Bus'], aliases: ['DHA Phase 1 Chowk', 'Defence Phase 1 Stop']),
  _Location(name: 'DHA Phase 2', lat: 31.4698, lng: 74.3008, modes: ['Qingqi/Van'], aliases: ['Defence Phase 2']),
  _Location(name: 'DHA Phase 5', lat: 31.4618, lng: 74.2988, modes: ['Qingqi/Van'], aliases: ['Defence Phase 5']),
  _Location(name: 'DHA Phase 6', lat: 31.4538, lng: 74.2918, modes: ['Qingqi/Van'], aliases: ['Defence Phase 6']),
  _Location(name: 'Data Darbar', lat: 31.5782, lng: 74.3192, modes: ['Qingqi/Van'], aliases: ['Data Darbar Shrine']),
  _Location(name: 'Defence', lat: null, lng: null, modes: ['Qingqi/Van'], aliases: []),
  _Location(name: 'Defence Phase 1', lat: 31.4698, lng: 74.3058, modes: ['Qingqi/Van'], aliases: ['DHA Phase 1', 'Defence Phase 1']),
  _Location(name: 'Defence Phase 2', lat: 31.4698, lng: 74.3008, modes: ['Qingqi/Van'], aliases: ['DHA Phase 2']),
  _Location(name: 'Defence Phase 3', lat: 31.4778, lng: 74.2978, modes: ['Qingqi/Van'], aliases: ['DHA Phase 3']),
  _Location(name: 'Defence Phase 5', lat: 31.4618, lng: 74.2988, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['DHA Phase 5', 'DHA Phase 5 Stop', 'Defence Phase 5']),
  _Location(name: 'Defence Phase 6', lat: 31.4538, lng: 74.2918, modes: ['Electric Bus'], aliases: ['DHA Phase 6 Stop', 'Defence Phase 6']),
  _Location(name: 'Dera Gujran', lat: 31.6192, lng: 74.4258, modes: ['Orange Line'], aliases: ['Dera Gujjran OLMT Terminal', 'Dera Gujran Station']),
  _Location(name: 'Dharampura', lat: 31.6022, lng: 74.4028, modes: ['Qingqi/Van'], aliases: ['Dharam Pura Stop']),
  _Location(name: 'Dullu Khurd', lat: 31.4645, lng: 74.3515, modes: ['Metro Bus'], aliases: ['Dulla Khurd BRT', 'Dullu Khurd Metro']),
  _Location(name: 'Expo Center', lat: 31.4868, lng: 74.3168, modes: ['Qingqi/Van'], aliases: ['Expo Centre Lahore']),
  _Location(name: 'Expo Centre Lahore', lat: 31.4868, lng: 74.3168, modes: ['Electric Bus'], aliases: ['Expo Centre Stop', 'Lahore Expo Centre']),
  _Location(name: 'Faisal Town', lat: 31.5058, lng: 74.3228, modes: ['Qingqi/Van'], aliases: ['Faisal Town Stop']),
  _Location(name: 'Fazlia Colony', lat: 31.5248, lng: 74.2818, modes: ['Electric Bus'], aliases: ['Fazlia Colony Stop']),
  _Location(name: 'Ferozepur Road', lat: 31.4798, lng: 74.3228, modes: ['Qingqi/Van'], aliases: ['Ferozepur Road Stop']),
  _Location(name: 'Firdous Market', lat: 31.4988, lng: 74.3298, modes: ['Electric Bus'], aliases: ['Firdaus Market', 'Firdous Market Stop']),
  _Location(name: 'GPO', lat: 31.5622, lng: 74.374, modes: ['Orange Line'], aliases: ['GPO Station', 'GPO Underground', 'General Post Office OLMT']),
  _Location(name: 'Gajjumata', lat: 31.4578, lng: 74.353, modes: ['Feeder Bus', 'Qingqi/Van'], aliases: ['Gajjumata Terminal', 'Gaju Mata']),
  _Location(name: 'Gajjumata Terminal', lat: 31.4578, lng: 74.353, modes: ['Metro Bus'], aliases: ['Gajjumata Terminal Metro', 'Gaju Mata', 'Gajumata BRT Terminal']),
  _Location(name: 'Ganga Ram Hospital', lat: 31.5428, lng: 74.2998, modes: ['Electric Bus'], aliases: ['Ganga Ram Stop', 'Sir Ganga Ram Hospital']),
  _Location(name: 'Garden Town', lat: 31.5158, lng: 74.3228, modes: ['Qingqi/Van'], aliases: ['Garden Town Stop']),
  _Location(name: 'Garhi Shahu', lat: 31.5628, lng: 74.3688, modes: ['Qingqi/Van'], aliases: ['Garhi Shah', 'Garhi Shahu Stop']),
  _Location(name: 'Ghazi Chowk', lat: 31.5042, lng: 74.3425, modes: ['Feeder Bus', 'Metro Bus'], aliases: ['Ghazi Chowk BRT', 'Ghazi Chowk Metro', 'Ghazi Chowk Stop']),
  _Location(name: 'Government Employees Society', lat: 31.4738, lng: 74.2308, modes: ['Electric Bus'], aliases: ['GES Stop', 'Govt Employees Society Stop']),
  _Location(name: 'Governor House', lat: 31.5548, lng: 74.3118, modes: ['Electric Bus'], aliases: ['Aiwan-e-Sadr Stop', 'Governor House Stop']),
  _Location(name: 'Green Acres', lat: 31.4158, lng: 74.2638, modes: ['Qingqi/Van'], aliases: ['Green Acres Housing Stop']),
  _Location(name: 'Green Town', lat: 31.4618, lng: 74.2188, modes: ['Feeder Bus', 'Qingqi/Van'], aliases: ['Green Town Depot', 'Hamdard Chowk']),
  _Location(name: 'Gulberg Main Boulevard', lat: 31.5298, lng: 74.3578, modes: ['Electric Bus'], aliases: ['Gulberg Boulevard Stop', 'Main Gulberg']),
  _Location(name: 'Gulshan-e-Ravi', lat: 31.542, lng: 74.3578, modes: ['Electric Bus', 'Orange Line', 'Qingqi/Van'], aliases: ['Gulshan Ravi', 'Gulshan Ravi OLMT', 'Gulshan-e-Ravi Station', 'Gulshan-e-Ravi Stop']),
  _Location(name: 'Hailey College', lat: 31.5038, lng: 74.2608, modes: ['Electric Bus'], aliases: ['Hailey College of Commerce Stop']),
  _Location(name: 'Hall Road', lat: 31.5618, lng: 74.3658, modes: ['Qingqi/Van'], aliases: ['Hall Road Electronics Market', 'Hall Road Stop']),
  _Location(name: 'Hamdard Chowk (Green Town Depot)', lat: 31.4618, lng: 74.2188, modes: ['Electric Bus'], aliases: ['Electric Bus Depot', 'Green Town Depot', 'Hamdard Chowk']),
  _Location(name: 'Hanjarwal', lat: 31.475, lng: 74.301, modes: ['Orange Line'], aliases: ['Hanjarwal OLMT', 'Hanjarwal Station']),
  _Location(name: 'Harbanspura', lat: 31.5778, lng: 74.4048, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Harban Spura Stop', 'Harban Spura Terminus', 'Harbanspura Terminal']),
  _Location(name: 'Honda Mor', lat: 31.4768, lng: 74.2338, modes: ['Electric Bus'], aliases: ['Honda Chowk', 'Honda Mor Green Town']),
  _Location(name: 'Hussain Chowk', lat: 31.5358, lng: 74.3628, modes: ['Qingqi/Van'], aliases: ['Hussain Chowk Stop']),
  _Location(name: 'IBA Stop', lat: 31.5008, lng: 74.2578, modes: ['Electric Bus'], aliases: ['IBA Lahore Stop', 'Institute of Business Administration']),
  _Location(name: 'Ichhra', lat: 31.5278, lng: 74.2848, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Ichhra Bazaar', 'Ichra Stop']),
  _Location(name: 'Ichhra Bridge', lat: 31.5188, lng: 74.2758, modes: ['Electric Bus'], aliases: ['Ichhra Canal Bridge', 'Ichra Bridge Stop']),
  _Location(name: 'Ichra', lat: null, lng: null, modes: ['Metro Bus'], aliases: []),
  _Location(name: 'Ichra Canal Bridge', lat: 31.5228, lng: 74.3518, modes: ['Electric Bus'], aliases: ['Ichhra Bridge Stop', 'Ichra Canal Bridge']),
  _Location(name: 'Iqbal Town', lat: 31.5025, lng: 74.3195, modes: ['Qingqi/Van'], aliases: ['Iqbal Town Stop']),
  _Location(name: 'Islam Park', lat: 31.6092, lng: 74.4158, modes: ['Orange Line'], aliases: ['Islam Park OLMT', 'Islam Park Station']),
  _Location(name: 'Ittefaq Hospital', lat: 31.5172, lng: 74.3392, modes: ['Metro Bus'], aliases: ['Ittefaq Hospital Metro', 'Ittefaq Stop']),
  _Location(name: 'Jail Road', lat: 31.5268, lng: 74.3238, modes: ['Qingqi/Van'], aliases: ['Jail Road Stop']),
  _Location(name: 'Jain Mandir', lat: 31.5608, lng: 74.3578, modes: ['Qingqi/Van'], aliases: ['Jain Mandir Stop', 'Mall Road']),
  _Location(name: 'Jallo Mor', lat: null, lng: null, modes: ['Qingqi/Van'], aliases: []),
  _Location(name: 'Janazgah', lat: 31.5718, lng: 74.3248, modes: ['Metro Bus'], aliases: ['Janazgah Bus Stop', 'Janazgah Metro']),
  _Location(name: 'Jinnah Terminal (Thokar Niaz Baig)', lat: 31.4548, lng: 74.2808, modes: ['Electric Bus'], aliases: ['Daewoo Thokar', 'Jinnah Terminal', 'Jinnah Terminal Route B', 'Thokar Bus Terminal']),
  _Location(name: 'Johar Town', lat: 31.4748, lng: 74.3108, modes: ['Qingqi/Van'], aliases: ['Johar Town Stop']),
  _Location(name: 'Johar Town (Emporium)', lat: 31.4748, lng: 74.3108, modes: ['Qingqi/Van'], aliases: ['Emporium Stop', 'Johar Town Emporium Mall']),
  _Location(name: 'Johar Town Chowk', lat: 31.4818, lng: 74.3108, modes: ['Electric Bus'], aliases: ['Johar Town Intersection', 'Johar Town Main Chowk']),
  _Location(name: 'Johar Town G1 Market', lat: null, lng: null, modes: ['Qingqi/Van'], aliases: []),
  _Location(name: 'Johar Town Phase 2', lat: 31.4748, lng: 74.3038, modes: ['Electric Bus'], aliases: ['Johar Town P2', 'Johar Town Phase 2 Stop']),
  _Location(name: 'Kahna', lat: 31.4068, lng: 74.3228, modes: ['Qingqi/Van'], aliases: ['Kahna Nau', 'Kahna Stop']),
  _Location(name: 'Kala Shah Kaku', lat: 31.6898, lng: 74.3818, modes: ['Qingqi/Van'], aliases: ['KSK', 'Kala Shah Kaku Stop']),
  _Location(name: 'Kalma Chowk', lat: 31.537, lng: 74.333, modes: ['Electric Bus', 'Metro Bus', 'Qingqi/Van'], aliases: ['Kalma Chowk Flyover', 'Kalma Chowk Flyover Station', 'Kalma Chowk Metro', 'Kalma Chowk Stop', 'Kalma Flyover']),
  _Location(name: 'Kamahan', lat: 31.491, lng: 74.3455, modes: ['Electric Bus', 'Metro Bus'], aliases: ['Kamahan BRT Stop', 'Kamahan Metro', 'Kamahan Stop', 'Kamahan Village']),
  _Location(name: 'Katchery', lat: 31.588, lng: 74.3215, modes: ['Metro Bus'], aliases: ['District Courts Station', 'Kachehri Metro', 'Lahore Courts BRT']),
  _Location(name: 'Kot Khawaja Saeed', lat: 31.5982, lng: 74.4238, modes: ['Qingqi/Van'], aliases: ['Kot Khawaja Saeed Stop']),
  _Location(name: 'Kot Lakhpat', lat: 31.4838, lng: 74.3148, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Kot Lakhpat Industrial', 'Kot Lakhpat Industrial Area', 'Kot Lakhpat Stop']),
  _Location(name: 'Kot Lakhpat Adda', lat: 31.4838, lng: 74.3148, modes: ['Qingqi/Van'], aliases: ['Kot Lakhpat Bus Adda']),
  _Location(name: 'Lahore College', lat: 31.5298, lng: 74.3168, modes: ['Qingqi/Van'], aliases: ['Lahore College for Women University Stop']),
  _Location(name: 'Lahore Railway Station (Haji Camp)', lat: 31.5728, lng: 74.3298, modes: ['Electric Bus'], aliases: ['City Railway Station', 'Haji Camp', 'Lahore Station']),
  _Location(name: 'Lahore Zoo', lat: 31.5488, lng: 74.3058, modes: ['Electric Bus'], aliases: ['Lahore Zoo Bus Stop', 'Zoo Stop']),
  _Location(name: 'Lake City', lat: 31.4158, lng: 74.2788, modes: ['Qingqi/Van'], aliases: ['Lake City Housing Scheme']),
  _Location(name: 'Lake City Chowk', lat: 31.4158, lng: 74.2788, modes: ['Electric Bus'], aliases: ['Lake City Chowk Stop', 'Lake City Entry']),
  _Location(name: 'Lake Road', lat: 31.557, lng: 74.3695, modes: ['Orange Line'], aliases: ['Lake Road OLMT', 'Lake Road Station']),
  _Location(name: 'Lakshmi Chowk', lat: 31.5678, lng: 74.3778, modes: ['Orange Line', 'Qingqi/Van'], aliases: ['Lakshmi Chowk OLMT', 'Lakshmi Chowk Station', 'Laxmi Chowk OLMT']),
  _Location(name: 'Lalik Jan Chowk', lat: 31.4478, lng: 74.2828, modes: ['Qingqi/Van'], aliases: ['Lalik Jan Chowk Stop']),
  _Location(name: 'Lari Adda', lat: 31.6182, lng: 74.3145, modes: ['Qingqi/Van'], aliases: ['Lari Adda Shahdara', 'Shahdara Lari Adda']),
  _Location(name: 'Liberty Chowk', lat: 31.5048, lng: 74.3358, modes: ['Electric Bus'], aliases: ['Liberty Chowk Stop', 'Liberty Market Intersection']),
  _Location(name: 'Liberty Market', lat: 31.5048, lng: 74.3358, modes: ['Qingqi/Van'], aliases: ['Liberty Chowk', 'Liberty Market Stop']),
  _Location(name: 'MAO College', lat: 31.5772, lng: 74.3235, modes: ['Metro Bus'], aliases: ['MAO College Stop', 'Muhammadan Anglo-Oriental College Station']),
  _Location(name: 'Manga Mandi', lat: 31.2985, lng: 74.2418, modes: ['Electric Bus'], aliases: ['Manga Mandi Stop', 'Manga Stop']),
  _Location(name: 'Mehmood Booti', lat: 31.6042, lng: 74.4108, modes: ['Orange Line', 'Qingqi/Van'], aliases: ['Mahmood Boti', 'Mahmood Boti OLMT', 'Mehmood Booti Station']),
  _Location(name: 'Minar-e-Pakistan', lat: 31.5882, lng: 74.3108, modes: ['Qingqi/Van'], aliases: ['Iqbal Park', 'Minar-e-Pakistan Stop']),
  _Location(name: 'Minhaj University', lat: 31.4588, lng: 74.2158, modes: ['Electric Bus'], aliases: ['MUL Stop', 'Minhaj University Stop', 'Minhaj-ul-Quran University']),
  _Location(name: 'Mochi Gate', lat: 31.5832, lng: 74.3288, modes: ['Qingqi/Van'], aliases: ['Lahori Gate Area', 'Mochi Gate Stop']),
  _Location(name: 'Mochi Pura', lat: 31.4828, lng: 74.2398, modes: ['Electric Bus'], aliases: ['Mochi Pura Stop', 'Mochipura']),
  _Location(name: 'Model Road Link Road', lat: 31.4798, lng: 74.2368, modes: ['Electric Bus'], aliases: ['Model Road Link Road Stop']),
  _Location(name: 'Model Town', lat: 31.53, lng: 74.3355, modes: ['Feeder Bus', 'Metro Bus', 'Qingqi/Van'], aliases: ['Model Town Link Road Station', 'Model Town Metro', 'Model Town Stop']),
  _Location(name: 'Model Town Extension', lat: 31.5318, lng: 74.3375, modes: ['Qingqi/Van'], aliases: ['Model Town Extension Stop']),
  _Location(name: 'Model Town Link Road', lat: 31.53, lng: 74.3355, modes: ['Qingqi/Van'], aliases: ['Model Town Link Road Stop']),
  _Location(name: 'Mozang', lat: 31.5338, lng: 74.2908, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Mozang Chungi', 'Mozang Stop']),
  _Location(name: 'Mozang Chungi', lat: 31.5338, lng: 74.2908, modes: ['Qingqi/Van'], aliases: ['Mozang Chungi', 'Mozang Stop']),
  _Location(name: 'Mughalpura', lat: 31.5718, lng: 74.3988, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Mughal Pura', 'Mughal Pura Stop', 'Mughalpura Stop']),
  _Location(name: 'Multan Chungi', lat: 31.4798, lng: 74.3228, modes: ['Feeder Bus', 'Qingqi/Van'], aliases: ['Multan Chungi Stop', 'Multan Road Chungi']),
  _Location(name: 'Multan Road Chungi', lat: 31.4798, lng: 74.3228, modes: ['Electric Bus'], aliases: ['Multan Chungi', 'Multan Road Stop']),
  _Location(name: 'Muslim League House', lat: 31.5608, lng: 74.3178, modes: ['Electric Bus'], aliases: ['ML House', 'Muslim League Stop']),
  _Location(name: 'NFC', lat: 31.4278, lng: 74.2818, modes: ['Qingqi/Van'], aliases: ['NFC Avenue Stop']),
  _Location(name: 'NFC Avenue', lat: 31.4278, lng: 74.2818, modes: ['Electric Bus'], aliases: ['NFC Avenue Stop', 'NFC Housing']),
  _Location(name: 'NFC Phase 1', lat: 31.4278, lng: 74.2818, modes: ['Qingqi/Van'], aliases: ['NFC Phase 1 Stop']),
  _Location(name: 'NFC Phase 2', lat: 31.4358, lng: 74.2858, modes: ['Qingqi/Van'], aliases: ['NFC Phase 2 Stop']),
  _Location(name: 'Naseerabad', lat: 31.5235, lng: 74.3375, modes: ['Metro Bus'], aliases: ['Naseerabad BRT Stop', 'Naseerabad Metro']),
  _Location(name: 'New Garden Town', lat: 31.5128, lng: 74.2698, modes: ['Electric Bus'], aliases: ['Garden Town', 'New Garden Town Stop']),
  _Location(name: 'Niazi Chowk', lat: 31.612, lng: 74.316, modes: ['Metro Bus', 'Qingqi/Van'], aliases: ['Niazi Chowk BRT', 'Niazi Chowk Metro']),
  _Location(name: 'Nishtar Colony', lat: 31.4778, lng: 74.3485, modes: ['Metro Bus'], aliases: ['Nishtar Colony BRT', 'Nishtar Colony Metro']),
  _Location(name: 'Nishter Colony', lat: 31.4778, lng: 74.3485, modes: ['Qingqi/Van'], aliases: ['Nishtar Colony']),
  _Location(name: 'Nishter Town', lat: 31.4778, lng: 74.3485, modes: ['Qingqi/Van'], aliases: ['Nishtar Colony', 'Nishter Colony']),
  _Location(name: 'Nursery Bus Stop', lat: 31.4648, lng: 74.2218, modes: ['Electric Bus'], aliases: ['Nursery Stop Green Town']),
  _Location(name: 'PIA Housing', lat: 31.4658, lng: 74.2808, modes: ['Qingqi/Van'], aliases: ['PIA Housing Society']),
  _Location(name: 'Pakistan Mint', lat: 31.5992, lng: 74.4058, modes: ['Orange Line'], aliases: ['Mint OLMT', 'Pakistan Mint Station']),
  _Location(name: 'Peco Road', lat: 31.4798, lng: 74.3168, modes: ['Qingqi/Van'], aliases: ['Peco Road Stop']),
  _Location(name: 'Pindi Stop', lat: 31.4708, lng: 74.2278, modes: ['Electric Bus'], aliases: ['Pindi Stop Ferozepur Road']),
  _Location(name: 'Police Lines', lat: 31.5698, lng: 74.3268, modes: ['Electric Bus'], aliases: ['Police Headquarters Stop', 'Police Lines Stop']),
  _Location(name: 'Punjab College', lat: 31.5158, lng: 74.2728, modes: ['Electric Bus'], aliases: ['PC Ferozepur Road', 'Punjab College Stop']),
  _Location(name: 'Punjab Society', lat: 31.5128, lng: 74.3178, modes: ['Qingqi/Van'], aliases: ['Punjab Society Stop']),
  _Location(name: 'Punjab University', lat: 31.5068, lng: 74.2638, modes: ['Qingqi/Van'], aliases: ['PU Stop', 'Punjab University Gate']),
  _Location(name: 'Punjab University Gate No. 4', lat: 31.5068, lng: 74.2638, modes: ['Electric Bus'], aliases: ['PU Gate 4', 'Punjab University Gate 4']),
  _Location(name: 'Qaddafi Stadium', lat: 31.543, lng: 74.33, modes: ['Electric Bus', 'Metro Bus'], aliases: ['Cricket Stadium', 'Cricket Stadium BRT', 'Gaddafi Stadium Metro', 'Gaddafi Stadium Stop', 'National Stadium Stop']),
  _Location(name: 'Qainchi', lat: 31.5108, lng: 74.3408, modes: ['Metro Bus', 'Qingqi/Van'], aliases: ['Qainchi Metro', 'Qainchi Morr', 'Qainchi Morr Station']),
  _Location(name: 'Qartaba Chowk', lat: null, lng: null, modes: ['Metro Bus', 'Qingqi/Van'], aliases: []),
  _Location(name: 'R.A. Bazaar', lat: 31.5782, lng: 74.3412, modes: ['Feeder Bus'], aliases: ['R.A. Bazaar Stop', 'RA Bazaar']),
  _Location(name: 'Rahman Pura', lat: 31.5218, lng: 74.2788, modes: ['Electric Bus'], aliases: ['Rahmanpura', 'Rehman Pura Stop']),
  _Location(name: 'Railway Station', lat: 31.5728, lng: 74.3818, modes: ['Feeder Bus', 'Orange Line'], aliases: ['City Station', 'City Station Orange Line', 'Lahore Railway Station', 'Lahore Railway Station OLMT', 'Lahore Station']),
  _Location(name: 'Raiwind', lat: 31.2475, lng: 74.2168, modes: ['Qingqi/Van'], aliases: ['Raiwind Bus Terminal', 'Raiwind Markaz']),
  _Location(name: 'Raiwind Markaz (Daewoo Terminal)', lat: 31.2475, lng: 74.2168, modes: ['Electric Bus'], aliases: ['Raiwind Bus Terminal', 'Raiwind Daewoo Terminal', 'Raiwind Markaz']),
  _Location(name: 'Raiwind Road', lat: 31.2475, lng: 74.2168, modes: ['Qingqi/Van'], aliases: ['Raiwind Road Stop']),
  _Location(name: 'Raiwind Road Chowk', lat: 31.2672, lng: 74.2278, modes: ['Electric Bus'], aliases: ['Raiwind Road Chowk Stop']),
  _Location(name: 'Raj Garh', lat: 31.5218, lng: 74.3312, modes: ['Feeder Bus'], aliases: ['Raj Garh Stop', 'Rajgarh']),
  _Location(name: 'Rana Town', lat: 31.5278, lng: 74.2848, modes: ['Feeder Bus'], aliases: ['Rana Town Stop']),
  _Location(name: 'Ravi Bridge', lat: 31.6058, lng: 74.3268, modes: ['Qingqi/Van'], aliases: ['Ravi Bridge Stop']),
  _Location(name: 'Ravi Chowk', lat: 31.4948, lng: 74.2518, modes: ['Electric Bus'], aliases: ['Ravi Chowk Stop', 'Ravi Intersection']),
  _Location(name: 'Ravi Road', lat: 31.602, lng: 74.335, modes: ['Qingqi/Van'], aliases: ['Ravi Road Stop']),
  _Location(name: 'Regal Chowk', lat: 31.5618, lng: 74.3578, modes: ['Qingqi/Van'], aliases: ['Regal Chowk Stop']),
  _Location(name: 'Rehmanpura', lat: 31.5218, lng: 74.2788, modes: ['Qingqi/Van'], aliases: ['Rehman Pura Stop']),
  _Location(name: 'Ring Road', lat: 31.6308, lng: 74.3718, modes: ['Qingqi/Van'], aliases: ['Lahore Ring Road Stop']),
  _Location(name: 'Ring Road (Northern Loop)', lat: 31.6308, lng: 74.3718, modes: ['Qingqi/Van'], aliases: ['Lahore Ring Road', 'Ring Road Northern']),
  _Location(name: 'Riphah University', lat: 31.4678, lng: 74.2248, modes: ['Electric Bus'], aliases: ['Riphah International University', 'Riphah University Stop']),
  _Location(name: 'Roznama Jang', lat: 31.5638, lng: 74.3208, modes: ['Electric Bus'], aliases: ['Jang Office Stop', 'Roznama Jang Bus Stop']),
  _Location(name: 'Sabzazar', lat: 31.5038, lng: 74.3258, modes: ['Orange Line', 'Qingqi/Van'], aliases: ['Sabzazar OLMT', 'Sabzazar OLMT Station', 'Sabzazar Station']),
  _Location(name: 'Saddar', lat: 31.5358, lng: 74.3038, modes: ['Qingqi/Van'], aliases: ['Sadar', 'Saddar Stop']),
  _Location(name: 'Salahuddin Road', lat: 31.5132, lng: 74.3338, modes: ['Orange Line'], aliases: ['Salahuddin Road OLMT', 'Salahuddin Station']),
  _Location(name: 'Salamatpura', lat: 31.6142, lng: 74.4208, modes: ['Orange Line'], aliases: ['Salamatpura Station', 'Salamt Pura OLMT']),
  _Location(name: 'Samanabad', lat: 31.5325, lng: 74.3498, modes: ['Orange Line', 'Qingqi/Van'], aliases: ['Samanabad Metro', 'Samanabad OLMT', 'Samanabad Station']),
  _Location(name: 'Samanabad Chowk', lat: 31.5418, lng: 74.3688, modes: ['Electric Bus'], aliases: ['Samanabad Chowk Stop', 'Samanabad Intersection']),
  _Location(name: 'Samanabad Mor', lat: 31.5325, lng: 74.3498, modes: ['Qingqi/Van'], aliases: ['Samanabad Morr']),
  _Location(name: 'Sanda', lat: 31.5618, lng: 74.3188, modes: ['Qingqi/Van'], aliases: ['Sanda Road', 'Sanda Stop']),
  _Location(name: 'Scheme Mor', lat: 31.5458, lng: 74.3112, modes: ['Qingqi/Van'], aliases: ['Scheme Morr']),
  _Location(name: 'Scheme Morr', lat: 31.5458, lng: 74.3112, modes: ['Feeder Bus'], aliases: ['Scheme Mor', 'Scheme Morr Stop']),
  _Location(name: 'Shadbagh', lat: 31.5808, lng: 74.3548, modes: ['Feeder Bus'], aliases: ['Shad Bagh', 'Shadbagh Stop']),
  _Location(name: 'Shah Di Khoi', lat: 31.4978, lng: 74.2548, modes: ['Electric Bus'], aliases: ['Shah Di Khui Stop']),
  _Location(name: 'Shahdara', lat: 31.618, lng: 74.3142, modes: ['Qingqi/Van'], aliases: ['Shahdara Bus Terminal', 'Shahdara Metro']),
  _Location(name: 'Shahdara Lari Adda', lat: 31.618, lng: 74.3142, modes: ['Feeder Bus'], aliases: ['Shahdara Bus Terminal', 'Shahdara Lari Adda']),
  _Location(name: 'Shahdara Terminal', lat: 31.618, lng: 74.3142, modes: ['Metro Bus'], aliases: ['Shahdara BRT Terminal', 'Shahdara Bus Terminal', 'Shahdara Metro Station']),
  _Location(name: 'Shalimar', lat: 31.594, lng: 74.401, modes: ['Qingqi/Van'], aliases: ['Shalimar Bagh', 'Shalimar Garden']),
  _Location(name: 'Shalimar Bagh', lat: null, lng: null, modes: ['Qingqi/Van'], aliases: []),
  _Location(name: 'Shalimar Garden', lat: 31.594, lng: 74.401, modes: ['Electric Bus', 'Orange Line', 'Qingqi/Van'], aliases: ['Shalimar Bagh OLMT', 'Shalimar Bagh UNESCO', 'Shalimar Garden Station', 'Shalimar Garden Stop', 'UNESCO Heritage']),
  _Location(name: 'Shama', lat: 31.5605, lng: 74.3265, modes: ['Electric Bus', 'Metro Bus'], aliases: ['Shama Chowk', 'Shama Chowk Metro', 'Shama Cinema Stop', 'Shama Stop']),
  _Location(name: 'Shimla Pahari', lat: 31.5668, lng: 74.3238, modes: ['Electric Bus'], aliases: ['Shimla Hill', 'Shimla Pahari Stop']),
  _Location(name: 'Shouq Chowk', lat: 31.4918, lng: 74.2488, modes: ['Electric Bus'], aliases: ['Shouq Chowk Stop']),
  _Location(name: 'Singhpura', lat: 31.5992, lng: 74.4158, modes: ['Qingqi/Van'], aliases: ['Singhpura Stop']),
  _Location(name: 'Sultanpura', lat: 31.5782, lng: 74.3862, modes: ['Orange Line'], aliases: ['Sultan Pura OLMT', 'Sultanpura Station']),
  _Location(name: 'Temple Road', lat: 31.5538, lng: 74.3598, modes: ['Qingqi/Van'], aliases: ['Temple Road Stop']),
  _Location(name: 'Thokar', lat: 31.4558, lng: 74.2832, modes: ['Qingqi/Van'], aliases: ['Thokar Niaz Baig Stop']),
  _Location(name: 'Thokar Niaz Baig', lat: 31.4558, lng: 74.2832, modes: ['Electric Bus', 'Feeder Bus', 'Orange Line', 'Qingqi/Van'], aliases: ['Niaz Baig', 'Niaz Baig Stop', 'Thokar', 'Thokar Interchange', 'Thokar Niaz Baig', 'Thokar Niaz Baig Interchange', 'Thokar Niaz Baig OLMT', 'Thokar Station', 'Thokar Stop']),
  _Location(name: 'Timber Market', lat: 31.6065, lng: 74.317, modes: ['Metro Bus'], aliases: ['Lakri Mandi Metro', 'Timber Market Station']),
  _Location(name: 'Township', lat: 31.4858, lng: 74.2428, modes: ['Qingqi/Van'], aliases: ['Akbar Chowk Township', 'Township Bazaar']),
  _Location(name: 'Township Bazaar', lat: 31.4858, lng: 74.2428, modes: ['Electric Bus'], aliases: ['Township Bazaar Stop', 'Township Market']),
  _Location(name: 'UET', lat: 31.5835, lng: 74.3908, modes: ['Orange Line'], aliases: ['UET Station', 'University of Engineering Technology OLMT']),
  _Location(name: 'University of Lahore', lat: null, lng: null, modes: ['Qingqi/Van'], aliases: []),
  _Location(name: 'Valencia', lat: 31.3978, lng: 74.2748, modes: ['Feeder Bus', 'Qingqi/Van'], aliases: ['Valencia Society', 'Valencia Town']),
  _Location(name: 'Valencia Society', lat: 31.3978, lng: 74.2748, modes: ['Electric Bus'], aliases: ['Valencia Society Gate', 'Valencia Town Stop']),
  _Location(name: 'Valencia Town', lat: 31.3978, lng: 74.2748, modes: ['Qingqi/Van'], aliases: ['Valencia Town']),
  _Location(name: 'Wahdat Colony', lat: 31.4958, lng: 74.3092, modes: ['Qingqi/Van'], aliases: ['Wahdat Colony Stop']),
  _Location(name: 'Wahdat Road', lat: 31.4845, lng: 74.3092, modes: ['Orange Line', 'Qingqi/Van'], aliases: ['Wahdat OLMT', 'Wahdat Road OLMT', 'Wahdat Road Station']),
  _Location(name: 'Walton', lat: 31.4748, lng: 74.3148, modes: ['Qingqi/Van'], aliases: ['Walton Road']),
  _Location(name: 'Walton Road', lat: 31.4748, lng: 74.3148, modes: ['Electric Bus', 'Qingqi/Van'], aliases: ['Walton Airport Road', 'Walton Road Stop']),
  _Location(name: 'Wapda Town', lat: 31.4678, lng: 74.2968, modes: ['Qingqi/Van'], aliases: ['Wapda Town']),
  _Location(name: 'Wapda Town Chowk', lat: 31.4678, lng: 74.2968, modes: ['Electric Bus'], aliases: ['Wapda Town Chowk Stop', 'Wapda Town Entry']),
  _Location(name: 'Waris Road', lat: 31.5398, lng: 74.2968, modes: ['Electric Bus'], aliases: ['Waris Road Stop']),
  _Location(name: 'Y-Block Market', lat: 31.4748, lng: 74.3068, modes: ['Qingqi/Van'], aliases: ['Y Block DHA', 'Y Block Market']),
  _Location(name: 'Youhanabad', lat: 31.471, lng: 74.35, modes: ['Metro Bus'], aliases: ['Yohanabad Station', 'Youhanabad Metro']),
];

// ══════════════════════════════════════════════════════════════════════
//  SEARCH ROUTES SCREEN
// ══════════════════════════════════════════════════════════════════════
class SearchRoutesScreen extends StatefulWidget {
  final String language;
  const SearchRoutesScreen({super.key, this.language = "English"});

  @override
  State<SearchRoutesScreen> createState() => _SearchRoutesScreenState();
}

class _SearchRoutesScreenState extends State<SearchRoutesScreen>
    with TickerProviderStateMixin {

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late TransformationController  _transformationController;
  late AnimationController       _searchPulseController;
  late Animation<double>         _searchPulse;

  String? selectedFilter;
  bool _isSaving         = false;
  bool isDarkMode        = true;
  bool _isSearching      = false;
  bool _locationsLoading = false;

  String _lastSource        = '';
  String _lastDestination   = '';
  String _lastType          = '';
  bool   _currentRouteSaved = false;

  late String displaySearchText;
  late String rainAdvisoryText;

  // ✅ Starts with built-in 220 locations — instant, no Firebase wait
  List<_Location> _allLocations = List.from(_kAllLocations);

  final TextEditingController _sourceController      = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _reportNoteController  = TextEditingController();
  final TextEditingController _nameController        = TextEditingController();
  final TextEditingController _emailController       = TextEditingController();
  final TextEditingController _passController        = TextEditingController();

  String _displayName    = '';
  String _displayEmail   = '';
  bool   _profileLoading = true;

  static const Color _orange      = Color(0xFFE28A2B);
  static const Color _orangeLight = Color(0xFFF5A623);
  static const Color _darkBg      = Color(0xFF0D0D0D);
  static const Color _darkCard    = Color(0xFF1A1A1A);
  static const Color _darkSurface = Color(0xFF242424);

  static const _modeColors = {
    'Metro Bus':    Color(0xFF27AE60),
    'Orange Line':  Color(0xFFE67E22),
    'Electric Bus': Color(0xFF2980B9),
    'Feeder Bus':   Color(0xFF8E44AD),
    'Qingqi/Van':   Color(0xFFE74C3C),
  };
  static const _modeIcons = {
    'Metro Bus':    Icons.directions_bus_rounded,
    'Orange Line':  Icons.train_rounded,
    'Electric Bus': Icons.directions_bus_filled,
    'Feeder Bus':   Icons.airport_shuttle_rounded,
    'Qingqi/Van':   Icons.two_wheeler_rounded,
  };

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();

    _searchPulseController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1800))
      ..repeat(reverse: true);

    _searchPulse = Tween<double>(begin: 1.0, end: 1.03).animate(
        CurvedAnimation(parent: _searchPulseController, curve: Curves.easeInOut));

    _refreshLanguageText();
    _loadUserProfile();
    // ✅ Silently sync from Firebase in background — doesn't block UI
    _syncLocationsFromFirebase();
  }

  @override
  void dispose() {
    _transformationController.dispose();
    _searchPulseController.dispose();
    _sourceController.dispose();
    _destinationController.dispose();
    _reportNoteController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passController.dispose();
    super.dispose();
  }

  // ════════════════════════════════════════════════════════════════════
  //  LOCATIONS — Built-in first, Firebase sync in background
  // ════════════════════════════════════════════════════════════════════

  /// Silently fetches Firebase data and MERGES with built-in list
  /// Does NOT block UI — built-in list already works
  Future<void> _syncLocationsFromFirebase() async {
    if (!mounted) return;
    setState(() => _locationsLoading = true);

    final db = FirebaseFirestore.instance;
    final Map<String, _Location> byName = {};

    // Seed with built-in locations first
    for (final loc in _kAllLocations) {
      byName[loc.name.toLowerCase()] = loc;
    }

    void merge(String name, String mode, {double? lat, double? lng, List<String> aliases = const []}) {
      name = name.trim();
      if (name.isEmpty) return;
      final key = name.toLowerCase();
      if (byName.containsKey(key)) {
        // Merge modes + aliases
        final existing = byName[key]!;
        final mergedModes   = {...existing.modes, mode}.toList();
        final mergedAliases = {...existing.aliases, ...aliases}.toList();
        byName[key] = _Location(
          name:    existing.name,
          lat:     existing.lat ?? lat,
          lng:     existing.lng ?? lng,
          modes:   mergedModes,
          aliases: mergedAliases,
        );
      } else {
        byName[key] = _Location(
          name:    name,
          lat:     lat,
          lng:     lng,
          modes:   [mode],
          aliases: aliases,
        );
      }
    }

    try {
      final results = await Future.wait([
        db.collection('metro_bus_stations').get(),
        db.collection('orange_line_stations').get(),
        db.collection('electric_bus_stops').get(),
        db.collection('feeder_bus_routes').get(),
        db.collection('qingqi_van_routes').get(),
      ]).timeout(const Duration(seconds: 10));

      // Metro Bus
      for (final doc in results[0].docs) {
        final d = doc.data();
        merge((d['station_name'] ?? '').toString(), 'Metro Bus',
            lat:     (d['latitude']  as num?)?.toDouble(),
            lng:     (d['longitude'] as num?)?.toDouble(),
            aliases: List<String>.from(d['aliases'] ?? []));
      }
      // Orange Line
      for (final doc in results[1].docs) {
        final d = doc.data();
        merge((d['station_name'] ?? '').toString(), 'Orange Line',
            lat:     (d['latitude']  as num?)?.toDouble(),
            lng:     (d['longitude'] as num?)?.toDouble(),
            aliases: List<String>.from(d['aliases'] ?? []));
      }
      // Electric Bus
      for (final doc in results[2].docs) {
        final d = doc.data();
        merge((d['stop_name'] ?? '').toString(), 'Electric Bus',
            lat:     (d['latitude']  as num?)?.toDouble(),
            lng:     (d['longitude'] as num?)?.toDouble(),
            aliases: List<String>.from(d['aliases'] ?? []));
      }
      // Feeder Bus
      for (final doc in results[3].docs) {
        final d = doc.data();
        merge((d['start_stop'] ?? '').toString(), 'Feeder Bus',
            lat:     (d['start_latitude']  as num?)?.toDouble(),
            lng:     (d['start_longitude'] as num?)?.toDouble(),
            aliases: List<String>.from(d['start_aliases'] ?? []));
        merge((d['end_stop'] ?? '').toString(), 'Feeder Bus',
            lat:     (d['end_latitude']  as num?)?.toDouble(),
            lng:     (d['end_longitude'] as num?)?.toDouble(),
            aliases: List<String>.from(d['end_aliases'] ?? []));
      }
      // Qingqi/Van
      for (final doc in results[4].docs) {
        final d = doc.data();
        merge((d['route_origin'] ?? '').toString(), 'Qingqi/Van',
            lat:     (d['origin_latitude']  as num?)?.toDouble(),
            lng:     (d['origin_longitude'] as num?)?.toDouble(),
            aliases: List<String>.from(d['origin_aliases'] ?? []));
        merge((d['route_destination'] ?? '').toString(), 'Qingqi/Van',
            lat:     (d['destination_latitude']  as num?)?.toDouble(),
            lng:     (d['destination_longitude'] as num?)?.toDouble(),
            aliases: List<String>.from(d['destination_aliases'] ?? []));
      }

      final synced = byName.values.toList()
        ..sort((a, b) => a.name.compareTo(b.name));

      if (!mounted) return;
      setState(() {
        _allLocations     = synced;
        _locationsLoading = false;
      });
      debugPrint('✅ Synced: ${synced.length} locations (Firebase + built-in)');

    } catch (e) {
      debugPrint('⚠️ Firebase sync failed, using built-in ${_kAllLocations.length} locations: $e');
      if (mounted) setState(() => _locationsLoading = false);
    }
  }

  // ════════════════════════════════════════════════════════════════════
  //  SEARCH — Smart priority matching
  // ════════════════════════════════════════════════════════════════════

  List<String> _filterQuery(String query) {
    if (query.trim().length < 2) return [];
    final q = query.toLowerCase().trim();

    final exact      = <String>[];
    final startsWith = <String>[];
    final contains   = <String>[];
    final aliasMatch = <String>[];

    for (final loc in _allLocations) {
      final name = loc.name.toLowerCase();

      if (name == q) {
        exact.add(loc.name);
      } else if (name.startsWith(q)) {
        startsWith.add(loc.name);
      } else if (name.contains(q)) {
        contains.add(loc.name);
      } else {
        // Check aliases
        final hasAlias = loc.aliases.any((a) => a.toLowerCase().contains(q));
        if (hasAlias) aliasMatch.add(loc.name);
      }
    }

    // Priority order: exact → startsWith → name contains → alias contains
    final result = [...exact, ...startsWith, ...contains, ...aliasMatch];
    return result.take(8).toList();
  }

  _Location? _findLocation(String name) {
    final lower = name.toLowerCase().trim();
    if (lower.isEmpty) return null;

    // 1. Exact name match
    for (final l in _allLocations) {
      if (l.name.toLowerCase() == lower) return l;
    }
    // 2. Exact alias match
    for (final l in _allLocations) {
      if (l.aliases.any((a) => a.toLowerCase() == lower)) return l;
    }
    // 3. Name starts with query
    for (final l in _allLocations) {
      if (l.name.toLowerCase().startsWith(lower)) return l;
    }
    // 4. Name contains query
    for (final l in _allLocations) {
      if (l.name.toLowerCase().contains(lower)) return l;
    }
    return null;
  }

  String? _validateRoute(String src, String dest) {
    if (src.isEmpty || dest.isEmpty) return _loc('fillBoth');
    if (src.toLowerCase() == dest.toLowerCase()) return _loc('sameLocation');
    // ✅ Relaxed validation — allow if at least partial match found
    if (_findLocation(src)  == null) return _loc('sourceNotFound').replaceAll('{name}', src);
    if (_findLocation(dest) == null) return _loc('destNotFound').replaceAll('{name}', dest);
    return null;
  }

  // ════════════════════════════════════════════════════════════════════
  //  USER PROFILE
  // ════════════════════════════════════════════════════════════════════
  Future<void> _loadUserProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _profileLoading = false);
      return;
    }
    final authEmail = user.email?.trim() ?? '';
    final authName  = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : authEmail.split('@').first;

    if (mounted) {
      setState(() {
        _displayName          = authName;
        _displayEmail         = authEmail;
        _nameController.text  = authName;
        _emailController.text = authEmail;
        _profileLoading       = false;
      });
    }
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users').doc(user.uid).get();
      if (!mounted || !doc.exists) return;
      final data    = doc.data()!;
      final fsName  = (data['name']  as String?)?.trim() ?? '';
      final fsEmail = (data['email'] as String?)?.trim() ?? '';
      setState(() {
        _displayName          = fsName.isNotEmpty  ? fsName  : authName;
        _displayEmail         = fsEmail.isNotEmpty ? fsEmail : authEmail;
        _nameController.text  = _displayName;
        _emailController.text = _displayEmail;
      });
    } catch (e) { debugPrint('Profile error: $e'); }
  }

  Future<void> _saveProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'name': _nameController.text.trim(), 'email': _emailController.text.trim(),
      });
      await user.updateDisplayName(_nameController.text.trim());
      if (_passController.text.trim().length >= 8) {
        await user.updatePassword(_passController.text.trim());
      }
      if (!mounted) return;
      setState(() {
        _displayName  = _nameController.text.trim();
        _displayEmail = _emailController.text.trim();
      });
      _showSnack(_loc('profileSaved'), Colors.green);
    } catch (e) {
      if (mounted) _showSnack(_loc('profileSaveError'), Colors.redAccent);
    }
  }

  // ════════════════════════════════════════════════════════════════════
  //  SAVE ROUTE
  // ════════════════════════════════════════════════════════════════════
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
        await RoutesSaveService.deleteRoute(
            source: _lastSource, destination: _lastDestination);
        setState(() => _currentRouteSaved = false);
        _showSnack(_loc('routeUnsaved'), Colors.grey.shade700);
      } else {
        await RoutesSaveService.saveRoute(
          source: _lastSource, destination: _lastDestination,
          type:   _lastType.isNotEmpty ? _lastType : 'Public',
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

  // ════════════════════════════════════════════════════════════════════
  //  LOCALIZATION
  // ════════════════════════════════════════════════════════════════════
  String _loc(String key) {
    final Map<String, Map<String, String>> s = {
      'searchHint':       {'English': 'Search any area or stop in Lahore',         'Urdu': 'لاہور میں کوئی بھی علاقہ یا اسٹاپ تلاش کریں', 'Roman Urdu': 'Lahore mein koi bhi area search karein'},
      'rain':             {'English': '🌧 Rain today — covered routes suggested',  'Urdu': 'آج بارش — ڈھکے ہوئے راستے تجویز',             'Roman Urdu': 'Aaj barish — covered routes tajweez'},
      'planRoute':        {'English': 'Plan Your Route',                            'Urdu': 'اپنا روٹ پلان کریں',                          'Roman Urdu': 'Apna Route Plan Karein'},
      'source':           {'English': 'From — e.g. Iqbal Town, Shahdara',          'Urdu': 'روانگی — مثلاً اقبال ٹاؤن',                   'Roman Urdu': 'Kahan se — maslan Iqbal Town'},
      'destination':      {'English': 'To — e.g. Gulberg, DHA, Railway Station',   'Urdu': 'منزل — مثلاً گلبرگ، ریلوے اسٹیشن',          'Roman Urdu': 'Kahan jana hai — maslan Gulberg'},
      'search':           {'English': 'FIND ROUTES',                               'Urdu': 'راستے تلاش کریں',                            'Roman Urdu': 'ROUTES TALASH KAREIN'},
      'fillBoth':         {'English': 'Please enter Source and Destination',       'Urdu': 'روانگی اور منزل دونوں درج کریں',             'Roman Urdu': 'Dono jagah likhein'},
      'sameLocation':     {'English': 'Source and Destination cannot be same',     'Urdu': 'روانگی اور منزل ایک نہیں ہو سکتے',          'Roman Urdu': 'Source aur destination ek nahi ho sakte'},
      'sourceNotFound':   {'English': '"{name}" not found in Lahore network.',     'Urdu': '"{name}" نیٹ ورک میں نہیں',                  'Roman Urdu': '"{name}" nahi mila.'},
      'destNotFound':     {'English': '"{name}" not found in Lahore network.',     'Urdu': '"{name}" نیٹ ورک میں نہیں',                  'Roman Urdu': '"{name}" nahi mila.'},
      'loading':          {'English': 'Syncing stops...',                          'Urdu': 'اسٹاپ سنک ہو رہے ہیں...',                   'Roman Urdu': 'Stops sync ho rahe hain...'},
      'logout':           {'English': 'Logout',                                   'Urdu': 'لاگ آؤٹ',                                   'Roman Urdu': 'Logout'},
      'logoutMsg':        {'English': 'Are you sure you want to logout?',          'Urdu': 'کیا آپ لاگ آؤٹ کرنا چاہتے ہیں؟',           'Roman Urdu': 'Logout karna chahte hain?'},
      'cancel':           {'English': 'Cancel',                                   'Urdu': 'منسوخ',                                     'Roman Urdu': 'Nahi'},
      'confirm':          {'English': 'Yes, Logout',                              'Urdu': 'جی ہاں',                                    'Roman Urdu': 'Haan'},
      'comingSoon':       {'English': 'Map integration coming soon! 🚀',          'Urdu': 'میپ جلد آ رہا ہے! 🚀',                      'Roman Urdu': 'Map jald aayega!'},
      'reportTitle':      {'English': 'Report an Issue',                          'Urdu': 'مسئلہ رپورٹ کریں',                          'Roman Urdu': 'Masla report karein'},
      'reportHint':       {'English': 'Describe the issue...',                    'Urdu': 'مسئلہ بیان کریں...',                        'Roman Urdu': 'Masla likhein...'},
      'reportEmpty':      {'English': 'Please write something!',                  'Urdu': 'کچھ لکھیں!',                               'Roman Urdu': 'Kuch likhein!'},
      'reportSuccess':    {'English': 'Report submitted! ✅',                     'Urdu': 'رپورٹ جمع ہو گئی! ✅',                      'Roman Urdu': 'Report jama ho gayi!'},
      'settingsTitle':    {'English': 'Account Settings',                         'Urdu': 'اکاؤنٹ کی ترتیبات',                         'Roman Urdu': 'Account Settings'},
      'editName':         {'English': 'Full Name',                                'Urdu': 'پورا نام',                                  'Roman Urdu': 'Poora Naam'},
      'editEmail':        {'English': 'Email Address',                            'Urdu': 'ای میل',                                   'Roman Urdu': 'Email'},
      'editPass':         {'English': 'New Password (min 8 chars)',               'Urdu': 'نیا پاس ورڈ (کم از کم 8)',                  'Roman Urdu': 'Naya Password (8+)'},
      'save':             {'English': 'Save Changes',                             'Urdu': 'تبدیلیاں محفوظ کریں',                      'Roman Urdu': 'Save Karein'},
      'profileSaved':     {'English': 'Profile updated!',                         'Urdu': 'پروفائل اپ ڈیٹ ہو گئی!',                   'Roman Urdu': 'Profile update ho gayi!'},
      'profileSaveError': {'English': 'Could not save. Try again.',               'Urdu': 'محفوظ نہ ہو سکا۔',                         'Roman Urdu': 'Save nahi hua.'},
      'routeSaved':       {'English': 'Route bookmarked! ✅',                    'Urdu': 'روٹ محفوظ ہو گیا ✅',                       'Roman Urdu': 'Route save ho gaya!'},
      'routeUnsaved':     {'English': 'Bookmark removed',                         'Urdu': 'بک مارک ہٹا دیا',                          'Roman Urdu': 'Bookmark hata diya'},
      'searchFirst':      {'English': 'Search a route first to save it',          'Urdu': 'پہلے روٹ تلاش کریں',                       'Roman Urdu': 'Pehle route search karein'},
      'saveFailed':       {'English': 'Could not save route.',                    'Urdu': 'روٹ محفوظ نہ ہو سکا',                      'Roman Urdu': 'Route save nahi hua'},
      'driverMode':       {'English': 'Driver Mode coming soon!',                 'Urdu': 'ڈرائیور موڈ جلد آ رہا ہے!',               'Roman Urdu': 'Driver mode jald aayega!'},
      'noNotif':          {'English': 'No new notifications',                     'Urdu': 'کوئی اطلاع نہیں',                          'Roman Urdu': 'Koi notification nahi'},
      'swapTip':          {'English': 'Swap',                                     'Urdu': 'تبادلہ',                                   'Roman Urdu': 'Swap'},
    };
    return s[key]?[widget.language] ?? s[key]?['English'] ?? key;
  }

  void _refreshLanguageText() {
    displaySearchText = _loc('searchHint');
    rainAdvisoryText  = _loc('rain');
  }

  void _showSnack(String msg, Color color,
      {Duration duration = const Duration(seconds: 3)}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(
          color: Colors.white, fontWeight: FontWeight.w600)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.all(16),
      duration: duration,
    ));
  }

  Color get _bg          => isDarkMode ? _darkBg      : const Color(0xFFF4F4F4);
  Color get _card        => isDarkMode ? _darkCard    : Colors.white;
  Color get _surface     => isDarkMode ? _darkSurface : const Color(0xFFEEEEEE);
  Color get _textPrimary => isDarkMode ? Colors.white : const Color(0xFF111111);
  Color get _textSecond  => isDarkMode ? Colors.white60 : Colors.black54;
  Color get _divider     => isDarkMode ? Colors.white10 : Colors.black12;

  ButtonStyle get _primaryBtn => ElevatedButton.styleFrom(
    backgroundColor: _orange, foregroundColor: Colors.white, elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );

  // ════════════════════════════════════════════════════════════════════
  //  DIALOGS
  // ════════════════════════════════════════════════════════════════════
  void _showLogoutConfirmation() {
    showDialog(context: context, builder: (ctx) => _StyledDialog(
      isDark: isDarkMode, card: _card,
      title: _loc('logout'),      titleColor: _textPrimary,
      content: _loc('logoutMsg'), contentColor: _textSecond,
      icon: Icons.logout_rounded, iconColor: Colors.redAccent,
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx),
            child: Text(_loc('cancel'), style: TextStyle(color: _textSecond))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent, foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: () async {
            Navigator.pop(ctx);
            await FirebaseAuth.instance.signOut();
            if (!mounted) return;
            Navigator.pushAndRemoveUntil(context,
                MaterialPageRoute(builder: (_) => LoginScreen(language: widget.language)),
                    (r) => false);
          },
          child: Text(_loc('confirm')),
        ),
      ],
    ));
  }

  void _showOfflineComingSoon() {
    showDialog(context: context, builder: (ctx) => _StyledDialog(
      isDark: isDarkMode, card: _card,
      title: 'Coming Soon!',       titleColor: _textPrimary,
      content: _loc('comingSoon'), contentColor: _textSecond,
      icon: Icons.map_outlined,    iconColor: Colors.blueAccent,
      actions: [ElevatedButton(style: _primaryBtn,
          onPressed: () => Navigator.pop(ctx), child: const Text('Got it!'))],
    ));
  }

  void _showReportPanel() {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: _card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(children: [
        Container(padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: _orange.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.flag_rounded, color: _orange, size: 20)),
        const SizedBox(width: 12),
        Text(_loc('reportTitle'), style: TextStyle(color: _textPrimary,
            fontWeight: FontWeight.w700, fontSize: 17)),
      ]),
      content: TextField(controller: _reportNoteController, maxLines: 4,
        style: TextStyle(color: _textPrimary),
        decoration: InputDecoration(
          hintText: _loc('reportHint'), hintStyle: TextStyle(color: _textSecond),
          filled: true, fillColor: _surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.all(14),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx),
            child: Text(_loc('cancel'), style: TextStyle(color: _textSecond))),
        ElevatedButton(style: _primaryBtn, onPressed: () {
          if (_reportNoteController.text.trim().isEmpty) {
            _showSnack(_loc('reportEmpty'), Colors.redAccent);
          } else {
            Navigator.pop(ctx);
            _reportNoteController.clear();
            _showSnack(_loc('reportSuccess'), Colors.green);
          }
        }, child: Text(_loc('save'))),
      ],
    ));
  }

  void _showSettingsDialog() {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: _card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(children: [
        Container(padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: _orange.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.manage_accounts_rounded, color: _orange, size: 20)),
        const SizedBox(width: 12),
        Text(_loc('settingsTitle'), style: TextStyle(color: _textPrimary,
            fontWeight: FontWeight.w700, fontSize: 17)),
      ]),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        _settingsField(_loc('editName'),  _nameController,  Icons.person_outline_rounded),
        const SizedBox(height: 14),
        _settingsField(_loc('editEmail'), _emailController, Icons.mail_outline_rounded),
        const SizedBox(height: 14),
        _settingsField(_loc('editPass'),  _passController,  Icons.lock_outline_rounded, isPass: true),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.redAccent))),
        ElevatedButton(style: _primaryBtn,
            onPressed: () async { Navigator.pop(ctx); await _saveProfile(); },
            child: Text(_loc('save'))),
      ],
    ));
  }

  // ════════════════════════════════════════════════════════════════════
  //  SEARCH BOTTOM SHEET
  // ════════════════════════════════════════════════════════════════════
  void _openSearchDialog() {
    List<String> srcSugg  = [];
    List<String> dstSugg  = [];
    bool         showSrc  = false;
    bool         showDst  = false;
    String?      modalError;

    showModalBottomSheet(
      context: context, isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setModal) {

        void filterSource(String q) {
          final res = _filterQuery(q);
          setModal(() { srcSugg = res; showSrc = res.isNotEmpty; modalError = null; });
        }
        void filterDest(String q) {
          final res = _filterQuery(q);
          setModal(() { dstSugg = res; showDst = res.isNotEmpty; modalError = null; });
        }

        return Container(
          decoration: BoxDecoration(color: _card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4),
                blurRadius: 30, offset: const Offset(0, -8))],
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            left: 20, right: 20, top: 16,
          ),
          child: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 44, height: 4,
                  decoration: BoxDecoration(
                      color: isDarkMode ? Colors.white24 : Colors.black26,
                      borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 20),

              // Title row
              Row(children: [
                Container(padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [_orange, _orangeLight]),
                        borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.route_rounded, color: Colors.white, size: 20)),
                const SizedBox(width: 12),
                Text(_loc('planRoute'), style: TextStyle(color: _textPrimary,
                    fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                const Spacer(),
                if (_locationsLoading) Row(children: [
                  SizedBox(width: 12, height: 12,
                      child: CircularProgressIndicator(color: _orange, strokeWidth: 1.5)),
                  const SizedBox(width: 6),
                  Text(_loc('loading'), style: TextStyle(color: _textSecond, fontSize: 10)),
                ]),
              ]),
              const SizedBox(height: 8),

              // Stop count hint
              Text(
                '${_allLocations.length} stops available — type 2+ letters to search',
                style: TextStyle(color: _textSecond.withOpacity(0.6), fontSize: 11),
              ),
              const SizedBox(height: 16),

              // Source
              _inputField(controller: _sourceController, hint: _loc('source'),
                  icon: Icons.my_location_rounded, iconColor: const Color(0xFF27AE60),
                  onChanged: filterSource,
                  hasError: modalError != null &&
                      _findLocation(_sourceController.text.trim()) == null &&
                      _sourceController.text.trim().isNotEmpty),
              if (showSrc) _suggestionList(srcSugg, onSelect: (val) {
                _sourceController.text = val;
                setModal(() { srcSugg = []; showSrc = false; modalError = null; });
              }),
              const SizedBox(height: 6),

              // Swap
              Center(child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  final tmp = _sourceController.text;
                  _sourceController.text      = _destinationController.text;
                  _destinationController.text = tmp;
                  setModal(() => modalError = null);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: _orange.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _orange.withOpacity(0.3)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.swap_vert_rounded, color: _orange, size: 20),
                    const SizedBox(width: 6),
                    Text(_loc('swapTip'), style: const TextStyle(
                        color: _orange, fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ),
              )),
              const SizedBox(height: 6),

              // Destination
              _inputField(controller: _destinationController, hint: _loc('destination'),
                  icon: Icons.location_on_rounded, iconColor: Colors.redAccent,
                  onChanged: filterDest,
                  hasError: modalError != null &&
                      _findLocation(_destinationController.text.trim()) == null &&
                      _destinationController.text.trim().isNotEmpty),
              if (showDst) _suggestionList(dstSugg, onSelect: (val) {
                _destinationController.text = val;
                setModal(() { dstSugg = []; showDst = false; modalError = null; });
              }),

              // Error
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
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18),
                    const SizedBox(width: 10),
                    Expanded(child: Text(modalError!, style: const TextStyle(
                        color: Colors.redAccent, fontSize: 12,
                        fontWeight: FontWeight.w500, height: 1.4))),
                  ]),
                ),
              ],
              const SizedBox(height: 20),

              // FIND ROUTES button
              SizedBox(width: double.infinity, height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _orange, foregroundColor: Colors.white,
                    elevation: 6, shadowColor: _orange.withOpacity(0.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _isSearching ? null : () async {
                    final src  = _sourceController.text.trim();
                    final dest = _destinationController.text.trim();
                    final err  = _validateRoute(src, dest);
                    if (err != null) {
                      setModal(() => modalError = err);
                      HapticFeedback.mediumImpact();
                      return;
                    }
                    Navigator.pop(ctx);
                    final srcLoc  = _findLocation(src);
                    final destLoc = _findLocation(dest);

                    setState(() {
                      displaySearchText  = '$src → $dest';
                      _isSearching       = true;
                      _lastSource        = src;
                      _lastDestination   = dest;
                      _currentRouteSaved = false;
                      _lastType = selectedFilter == 'HybridWalk' ? 'Hybrid' : 'Public';
                    });

                    await Future.delayed(const Duration(milliseconds: 200));
                    if (!mounted) return;
                    setState(() => _isSearching = false);

                    // ✅ Navigate based on filter
                    if (selectedFilter == 'HybridWalk') {
                      Navigator.push(context, _pageRoute(HybridTransportRoutesScreen(
                          language: widget.language, source: src, destination: dest)));
                    } else if (selectedFilter == 'PublicCheap') {
                      Navigator.push(context, _pageRoute(PublicTransportRoutesScreen(
                        language:    widget.language,
                        source:      src,
                        destination: dest,
                        sourceLat:   srcLoc?.lat,
                        sourceLng:   srcLoc?.lng,
                        destLat:     destLoc?.lat,
                        destLng:     destLoc?.lng,
                      )));
                    } else {
                      Navigator.push(context, _pageRoute(RouteResultScreen(
                          language: widget.language, source: src, destination: dest,
                          sourceLat: srcLoc?.lat, sourceLng: srcLoc?.lng,
                          destLat: destLoc?.lat, destLng: destLoc?.lng)));
                    }
                  },
                  child: _isSearching
                      ? const SizedBox(width: 22, height: 22,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.search_rounded, size: 20),
                    const SizedBox(width: 8),
                    Text(_loc('search'), style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
                  ]),
                ),
              ),
            ],
          )),
        );
      }),
    );
  }

  // ── Suggestion list ──────────────────────────────────────────────
  Widget _suggestionList(List<String> items, {required Function(String) onSelect}) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: _surface, borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _divider),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15),
            blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: items.asMap().entries.map((entry) {
          final i    = entry.key;
          final name = entry.value;
          final loc  = _findLocation(name);
          final modes = loc?.modes ?? [];

          return Column(children: [
            InkWell(
              onTap: () { HapticFeedback.selectionClick(); onSelect(name); },
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  Icon(Icons.place_rounded, color: _orange, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: TextStyle(color: _textPrimary,
                          fontSize: 14, fontWeight: FontWeight.w500)),
                      if (modes.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Wrap(spacing: 4, runSpacing: 3,
                            children: modes.map((mode) {
                              final color = _modeColors[mode] ?? _orange;
                              final icon  = _modeIcons[mode]  ?? Icons.directions_rounded;
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: color.withOpacity(0.3)),
                                ),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(icon, color: color, size: 10),
                                  const SizedBox(width: 3),
                                  Text(mode, style: TextStyle(color: color,
                                      fontSize: 9, fontWeight: FontWeight.w700)),
                                ]),
                              );
                            }).toList()),
                      ],
                    ],
                  )),
                  Icon(Icons.north_west_rounded, color: _textSecond, size: 14),
                ]),
              ),
            ),
            if (i < items.length - 1)
              Divider(height: 1, color: _divider, indent: 14, endIndent: 14),
          ]);
        }).toList(),
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required String hint, required IconData icon, required Color iconColor,
    required Function(String) onChanged, bool hasError = false,
  }) {
    return Container(
      decoration: BoxDecoration(color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: hasError ? Colors.redAccent : _divider,
            width: hasError ? 1.5 : 1.0),
      ),
      child: TextField(controller: controller, onChanged: onChanged,
        style: TextStyle(color: _textPrimary, fontSize: 15),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: hasError ? Colors.redAccent : iconColor, size: 22),
          hintText: hint, hintStyle: TextStyle(color: _textSecond, fontSize: 14),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════
  //  FILTER CHIPS
  // ════════════════════════════════════════════════════════════════════
  Widget _buildFilterChipsGrid() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(children: [
        _filterChip(key: 'PublicCheap',
            label: widget.language == 'Urdu' ? 'عوامی'      : 'Public',
            sub:   widget.language == 'Urdu' ? 'سب سے سستا' : 'Cheapest',
            icon:  Icons.directions_bus_rounded, color: const Color(0xFF27AE60)),
        const SizedBox(width: 12),
        _filterChip(key: 'HybridWalk',
            label: widget.language == 'Urdu' ? 'ہائبرڈ'  : 'Hybrid',
            sub:   widget.language == 'Urdu' ? 'کم پیدل' : 'Least Walk',
            icon:  Icons.shuffle_rounded, color: const Color(0xFF5B9BD5)),
      ]),
    );
  }

  Widget _filterChip({required String key, required String label,
    required String sub, required IconData icon, required Color color}) {
    final bool sel = selectedFilter == key;
    return Expanded(
      child: GestureDetector(
        onTap: () { HapticFeedback.selectionClick();
        setState(() => selectedFilter = sel ? null : key); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200), curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: sel ? color : color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: sel ? color : color.withOpacity(0.2),
                width: sel ? 1.5 : 1),
            boxShadow: sel ? [BoxShadow(color: color.withOpacity(0.35),
                blurRadius: 12, offset: const Offset(0, 4))] : [],
          ),
          child: Column(children: [
            Icon(icon, color: sel ? Colors.white : color, size: 22),
            const SizedBox(height: 5),
            Text(label, textAlign: TextAlign.center, style: TextStyle(
                color: sel ? Colors.white : color,
                fontSize: 12, fontWeight: FontWeight.w700)),
            Text(sub, textAlign: TextAlign.center, style: TextStyle(
                color: sel ? Colors.white70 : color.withOpacity(0.6),
                fontSize: 10, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════
  //  BUILD
  // ════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    _refreshLanguageText();
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: _bg,
      drawer: _buildDrawer(),
      body: Stack(children: [
        Positioned.fill(child: Opacity(opacity: isDarkMode ? 0.35 : 0.15,
            child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover))),
        SafeArea(child: Column(children: [
          _buildTopBar(),
          _buildFilterChipsGrid(),
          const SizedBox(height: 8),
          Expanded(child: _buildMapArea()),
          _buildBottomNav(),
        ])),
      ]),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Row(children: [
        GestureDetector(
          onTap: () => _scaffoldKey.currentState?.openDrawer(),
          child: Container(width: 44, height: 44,
              decoration: BoxDecoration(color: _card.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8)]),
              child: Icon(Icons.menu_rounded, color: _textPrimary, size: 22)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ScaleTransition(scale: _searchPulse,
            child: GestureDetector(onTap: _openSearchDialog,
              child: Container(height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: _card.withOpacity(0.95),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2),
                        blurRadius: 10, offset: const Offset(0, 3))],
                    border: Border.all(color: _orange.withOpacity(0.2))),
                child: Row(children: [
                  Icon(Icons.search_rounded, color: _orange, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(displaySearchText, style: TextStyle(
                      color: _textSecond, fontSize: 13, overflow: TextOverflow.ellipsis))),
                  if (_isSearching) const SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(color: _orange, strokeWidth: 2)),
                  if (_locationsLoading) Padding(padding: const EdgeInsets.only(left: 6),
                      child: SizedBox(width: 12, height: 12,
                          child: CircularProgressIndicator(
                              color: _orange.withOpacity(0.5), strokeWidth: 1.5))),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(height: 44, padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: _card.withOpacity(0.9),
              borderRadius: BorderRadius.circular(13),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 6)]),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Text('🌤', style: TextStyle(fontSize: 14)),
            const SizedBox(width: 4),
            Text('23°', style: TextStyle(color: _textPrimary,
                fontSize: 15, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }

  Widget _buildMapArea() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 20)]),
      child: ClipRRect(borderRadius: BorderRadius.circular(20),
        child: Stack(children: [
          InteractiveViewer(transformationController: _transformationController,
              minScale: 1.0, maxScale: 5.0,
              child: Image.asset('assets/map.jpg', fit: BoxFit.cover,
                  width: double.infinity, height: double.infinity)),
          Positioned(top: 12, right: 12, child: Column(children: [
            _zoomBtn(Icons.add_rounded, () => setState(() =>
            _transformationController.value *=
                Matrix4.diagonal3Values(1.3, 1.3, 1.0))),
            const SizedBox(height: 6),
            _zoomBtn(Icons.remove_rounded, () => setState(() =>
            _transformationController.value = Matrix4.identity())),
          ])),
          Positioned(bottom: 14, left: 14, right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white10)),
              child: Row(children: [
                const Text('🌦️', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(child: Text(rainAdvisoryText, style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12))),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _zoomBtn(IconData icon, VoidCallback onTap) => GestureDetector(onTap: onTap,
    child: Container(width: 36, height: 36,
        decoration: BoxDecoration(color: Colors.black.withOpacity(0.6),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white24)),
        child: Icon(icon, color: Colors.white, size: 20)),
  );

  Widget _buildBottomNav() {
    final items = [
      _NavItem(
        icon: _isSaving ? Icons.hourglass_empty_rounded
            : _currentRouteSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
        label: widget.language == 'Urdu' ? 'محفوظ' : 'Saved',
        color: _currentRouteSaved ? Colors.amber : _textSecond,
        onTap: _handleSaveRoute,
      ),
      _NavItem(icon: Icons.map_outlined,
          label: widget.language == 'Urdu' ? 'میپ' : 'Map',
          color: _textSecond, onTap: _showOfflineComingSoon),
      _NavItem(icon: Icons.flag_rounded,
          label: widget.language == 'Urdu' ? 'رپورٹ' : 'Report',
          color: _textSecond, onTap: _showReportPanel),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(color: _card,
          border: Border(top: BorderSide(color: _divider, width: 1)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15),
              blurRadius: 10, offset: const Offset(0, -3))]),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: items.map(_bottomNavBtn).toList()),
    );
  }

  Widget _bottomNavBtn(_NavItem item) => GestureDetector(onTap: item.onTap,
    child: Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(item.icon, color: item.color, size: 24),
        const SizedBox(height: 3),
        Text(item.label, style: TextStyle(color: item.color,
            fontSize: 10, fontWeight: FontWeight.w600)),
      ]),
    ),
  );

  // ════════════════════════════════════════════════════════════════════
  //  DRAWER
  // ════════════════════════════════════════════════════════════════════
  Widget _buildDrawer() {
    final avatarLetter = _displayName.isNotEmpty ? _displayName[0].toUpperCase()
        : _displayEmail.isNotEmpty ? _displayEmail[0].toUpperCase() : 'U';
    final shownName = _displayName.isNotEmpty ? _displayName
        : _displayEmail.isNotEmpty ? _displayEmail.split('@').first : '---';

    return Drawer(backgroundColor: _card,
      width: MediaQuery.of(context).size.width * 0.82,
      child: Column(children: [
        Container(width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 52, 20, 24),
          decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: isDarkMode
                ? [const Color(0xFF1A1A1A), const Color(0xFF2A2A2A)]
                : [_orange, _orangeLight],
          )),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 64, height: 64,
                decoration: BoxDecoration(shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [_orange, _orangeLight]),
                    boxShadow: [BoxShadow(color: _orange.withOpacity(0.4), blurRadius: 12)]),
                child: _profileLoading
                    ? const Center(child: SizedBox(width: 22, height: 22,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)))
                    : Center(child: Text(avatarLetter, style: const TextStyle(
                    color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)))),
            const SizedBox(height: 14),
            _profileLoading ? _shimmerText(width: 120, height: 18)
                : Text(shownName, style: const TextStyle(color: Colors.white,
                fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            _profileLoading ? _shimmerText(width: 180, height: 13)
                : Text(_displayEmail, style: TextStyle(
                color: Colors.white.withOpacity(0.65), fontSize: 12)),
          ]),
        ),
        Expanded(child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
          _drawerSection(widget.language == 'Urdu' ? 'مین مینو' : 'MAIN MENU'),
          _drawerTile(Icons.home_rounded,
              widget.language == 'Urdu' ? 'ہوم' : 'Home',
              onTap: () => Navigator.pop(context)),
          _drawerTile(Icons.history_rounded,
              widget.language == 'Urdu' ? 'سفر کی تاریخ' : 'Travel History',
              onTap: () { Navigator.pop(context);
              Navigator.push(context, _pageRoute(TravelHistoryScreen(language: widget.language))); }),
          _drawerTile(Icons.bookmark_added_rounded,
              widget.language == 'Urdu' ? 'محفوظ راستے' : 'Saved Routes',
              onTap: () { Navigator.pop(context);
              Navigator.push(context, _pageRoute(SavedRoutesScreen(language: widget.language))); }),
          const SizedBox(height: 4),
          _drawerSection(widget.language == 'Urdu' ? 'کمیونٹی' : 'COMMUNITY'),
          _drawerTile(Icons.people_alt_rounded,
              widget.language == 'Urdu' ? 'کمیونٹی رپورٹس' : 'Community Reports',
              onTap: () { Navigator.pop(context);
              Navigator.push(context, _pageRoute(CommunityReportScreen(language: widget.language))); }),
          _drawerTile(Icons.security_rounded,
              widget.language == 'Urdu' ? 'حفاظتی موڈ' : 'Safety Mode',
              onTap: () { Navigator.pop(context);
              Navigator.push(context, _pageRoute(SafetyModeScreen(language: widget.language))); }),
          _drawerTile(Icons.drive_eta_rounded,
              widget.language == 'Urdu' ? 'ڈرائیور موڈ' : 'Driver Mode',
              badge: widget.language == 'Urdu' ? 'جلد' : 'Soon',
              onTap: () => _showSnack(_loc('driverMode'), _orange)),
          const SizedBox(height: 4),
          _drawerSection(widget.language == 'Urdu' ? 'ترتیبات' : 'SETTINGS'),
          _drawerTile(Icons.manage_accounts_rounded,
              widget.language == 'Urdu' ? 'اکاؤنٹ کی ترتیبات' : 'Account Settings',
              onTap: () { Navigator.pop(context); _showSettingsDialog(); }),
          _drawerTile(isDarkMode ? Icons.wb_sunny_rounded : Icons.nightlight_round,
              isDarkMode ? (widget.language == 'Urdu' ? 'لائٹ موڈ' : 'Light Mode')
                  : (widget.language == 'Urdu' ? 'ڈارک موڈ' : 'Dark Mode'),
              onTap: () => setState(() => isDarkMode = !isDarkMode),
              trailing: Switch(value: isDarkMode,
                  onChanged: (_) => setState(() => isDarkMode = !isDarkMode),
                  activeColor: _orange,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap)),
          _drawerTile(Icons.notifications_rounded,
              widget.language == 'Urdu' ? 'اطلاعات' : 'Notifications',
              onTap: () => _showSnack(_loc('noNotif'), _card)),
          _drawerTile(Icons.support_agent_rounded,
              widget.language == 'Urdu' ? 'مدد اور سپورٹ' : 'Help & Support',
              onTap: () { Navigator.pop(context);
              Navigator.push(context, _pageRoute(HelpSupportScreen(language: widget.language))); }),
        ])),
        Container(decoration: BoxDecoration(
            border: Border(top: BorderSide(color: _divider))),
          child: _drawerTile(Icons.logout_rounded, _loc('logout'),
              iconColor: Colors.redAccent, textColor: Colors.redAccent,
              onTap: _showLogoutConfirmation),
        ),
        const SizedBox(height: 12),
      ]),
    );
  }

  Widget _shimmerText({required double width, required double height}) =>
      Container(width: width, height: height,
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(6)));

  Widget _drawerSection(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text(label, style: TextStyle(color: _orange, fontSize: 10,
        fontWeight: FontWeight.w800, letterSpacing: 1.2)),
  );

  Widget _drawerTile(IconData icon, String title, {
    required VoidCallback onTap,
    Color? iconColor, Color? textColor, String? badge, Widget? trailing,
  }) {
    return ListTile(
      leading: Container(width: 36, height: 36,
          decoration: BoxDecoration(color: (iconColor ?? _orange).withOpacity(0.1),
              borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: iconColor ?? _orange, size: 18)),
      title: Text(title, style: TextStyle(color: textColor ?? _textPrimary,
          fontSize: 14, fontWeight: FontWeight.w600)),
      trailing: trailing ?? (badge != null
          ? Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: _orange.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8)),
          child: Text(badge, style: const TextStyle(color: _orange,
              fontSize: 10, fontWeight: FontWeight.w700)))
          : Icon(Icons.chevron_right_rounded, color: _textSecond, size: 18)),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _settingsField(String label, TextEditingController ctrl,
      IconData icon, {bool isPass = false}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(color: _textSecond, fontSize: 11,
          fontWeight: FontWeight.w600, letterSpacing: 0.5)),
      const SizedBox(height: 6),
      TextField(controller: ctrl, obscureText: isPass,
        style: TextStyle(color: _textPrimary, fontSize: 14),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: _orange, size: 18),
          filled: true, fillColor: _surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        ),
      ),
    ]);
  }

  PageRoute _pageRoute(Widget page) => MaterialPageRoute(builder: (_) => page);
}

// ════════════════════════════════════════════════════════════════════
//  STYLED DIALOG
// ════════════════════════════════════════════════════════════════════
class _StyledDialog extends StatelessWidget {
  final bool isDark; final Color card;
  final String title, content;
  final Color titleColor, contentColor;
  final IconData icon; final Color iconColor;
  final List<Widget> actions;
  const _StyledDialog({required this.isDark, required this.card,
    required this.title, required this.content,
    required this.titleColor, required this.contentColor,
    required this.icon, required this.iconColor, required this.actions});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(children: [
        Container(padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: iconColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: iconColor, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Text(title, style: TextStyle(color: titleColor,
            fontWeight: FontWeight.w700, fontSize: 17))),
      ]),
      content: Text(content, style: TextStyle(color: contentColor, fontSize: 14, height: 1.5)),
      actions: actions,
    );
  }
}

// ════════════════════════════════════════════════════════════════════
//  NAV ITEM MODEL
// ════════════════════════════════════════════════════════════════════
class _NavItem {
  final IconData icon; final String label;
  final Color color; final VoidCallback onTap;
  const _NavItem({required this.icon, required this.label,
    required this.color, required this.onTap});
}