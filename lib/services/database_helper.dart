// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — database_helper.dart
//  Pure Offline SQLite — No Firebase
//  Data: Metro Bus 27 | Orange Line 26 | Speedo 34 | Qingqi 50 | Interchange 18
//  pubspec.yaml: sqflite: ^2.3.0 | path: ^1.8.3
// ════════════════════════════════════════════════════════════════════════════

import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  factory DatabaseHelper() => instance;
  DatabaseHelper._init();

  static Database? _db;
  static const String _dbName    = 'golahore.db';
  static const int    _dbVersion = 1;

  static const String tblStops       = 'transport_stops';
  static const String tblSpeedo      = 'speedo_routes';
  static const String tblQingqi      = 'qingqi_routes';
  static const String tblInterchange = 'interchange_map';

  Future<Database> get database async {
    _db ??= await _initDB();
    return _db!;
  }

  Future<Database> _initDB() async {
    final path = join(await getDatabasesPath(), _dbName);
    return openDatabase(path, version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: (db, o, n) async {
        for (final t in [tblStops, tblSpeedo, tblQingqi, tblInterchange]) {
          await db.execute('DROP TABLE IF EXISTS $t');
        }
        await _onCreate(db, n);
      },
    );
  }

  Future<void> _onCreate(Database db, int v) async {
    await db.execute('''CREATE TABLE $tblStops (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      stop_id TEXT UNIQUE NOT NULL, stop_name TEXT NOT NULL,
      transport_mode TEXT NOT NULL, station_type TEXT DEFAULT "Elevated",
      lat REAL NOT NULL, lon REAL NOT NULL, route_order INTEGER NOT NULL,
      base_fare INTEGER DEFAULT 0, student_fare INTEGER DEFAULT 0,
      card_deposit INTEGER DEFAULT 0,
      first_service TEXT, last_service TEXT,
      peak_headway_min INTEGER, offpeak_headway_min INTEGER,
      dist_from_prev_km REAL DEFAULT 0.0,
      interchange_available INTEGER DEFAULT 0,
      connected_modes TEXT, notes TEXT)''');

    await db.execute('''CREATE TABLE $tblSpeedo (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      route_id TEXT UNIQUE NOT NULL, route_name TEXT NOT NULL,
      from_terminal TEXT NOT NULL, to_terminal TEXT NOT NULL,
      via_key_stops TEXT, approx_length_km REAL DEFAULT 0.0,
      base_fare INTEGER DEFAULT 20, transfer_fare INTEGER DEFAULT 5,
      card_deposit INTEGER DEFAULT 130,
      first_service TEXT DEFAULT "06:00", last_service TEXT DEFAULT "23:00",
      connects_metro_bus TEXT, connects_orange_line TEXT)''');

    await db.execute('''CREATE TABLE $tblQingqi (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      route_id TEXT UNIQUE NOT NULL, from_stop TEXT NOT NULL,
      to_stop TEXT NOT NULL, via_landmarks TEXT,
      approx_fare INTEGER DEFAULT 0, distance_km REAL DEFAULT 0.0,
      nearest_metro_bus_stn TEXT, nearest_ol_stn TEXT,
      operating_hours TEXT DEFAULT "06:00-22:00", notes TEXT)''');

    await db.execute('''CREATE TABLE $tblInterchange (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      interchange_id TEXT UNIQUE NOT NULL, stop_name TEXT NOT NULL,
      primary_mode TEXT NOT NULL, secondary_modes TEXT,
      lat REAL NOT NULL, lon REAL NOT NULL,
      transfer_type TEXT, walk_time_min TEXT, notes TEXT)''');

    await db.execute('CREATE INDEX idx_mode  ON $tblStops(transport_mode)');
    await db.execute('CREATE INDEX idx_ic    ON $tblStops(interchange_available)');
    await db.execute('CREATE INDEX idx_order ON $tblStops(transport_mode, route_order)');
    await db.execute('CREATE INDEX idx_qq_mb ON $tblQingqi(nearest_metro_bus_stn)');
    await db.execute('CREATE INDEX idx_qq_ol ON $tblQingqi(nearest_ol_stn)');

    final batch = db.batch();
    _insertMetroBus(batch);
    _insertOrangeLine(batch);
    _insertSpeedo(batch);
    _insertQingqi(batch);
    _insertInterchanges(batch);
    await batch.commit(noResult: true);
  }

  // ─── METRO BUS 27 stations ────────────────────────────────────────────────
  void _insertMetroBus(Batch b) {
    const rows = [
      ['MB-01','Shahdara Terminal',  31.618, 74.3142, 1, 30,15,130,'06:00','22:00',23,6,0.0,  1,'Qingqi,Wagon,Rickshaw',   'Shahdara Bus Terminal; Shahdara BRT Terminal'],
      ['MB-02','Niazi Chowk',        31.612, 74.316,  2, 30,15,130,'06:00','22:00',23,6,0.689,0,'Rickshaw',                'Niazi Chowk Metro; Niazi Chowk BRT'],
      ['MB-03','Timber Market',      31.6065,74.317,  3, 30,15,130,'06:00','22:00',23,6,0.619,0,'Rickshaw',                'Lakri Mandi Metro'],
      ['MB-04','Azadi Chowk',        31.5998,74.3188, 4, 30,15,130,'06:00','22:00',23,6,0.764,0,'Rickshaw',                'Azadi Chowk Metro; Liberty Chowk Metro'],
      ['MB-05','Bhatti Chowk',       31.5935,74.3205, 5, 30,15,130,'06:00','22:00',23,6,0.719,1,'Qingqi,Speedo,Rickshaw', 'Bhatti Chowk BRT; Bhatti Gate Area'],
      ['MB-06','Katchery',           31.588, 74.3215, 6, 30,15,130,'06:00','22:00',23,6,0.619,0,'Rickshaw',                'Kachehri Metro; District Courts Station'],
      ['MB-07','Civil Secretariat',  31.5828,74.3225, 7, 30,15,130,'06:00','22:00',23,6,0.586,1,'Speedo,Rickshaw',         'Civil Secretariat BRT; Punjab Secretariat Stop'],
      ['MB-08','MAO College',        31.5772,74.3235, 8, 30,15,130,'06:00','22:00',23,6,0.63, 1,'Orange Line,Speedo',      'MAO College Stop — OL Anarkali Walkway Interchange'],
      ['MB-09','Janazgah',           31.5718,74.3248, 9, 30,15,130,'06:00','22:00',23,6,0.613,0,'Rickshaw',                'Janazgah Metro; Janazgah Bus Stop'],
      ['MB-10','Qartaba Chowk',      31.554, 74.309, 10, 30,15,130,'06:00','22:00',23,6,2.482,1,'Speedo,Qingqi,Rickshaw', 'Qartaba Chowk Metro (coords corrected)'],
      ['MB-11','Shama',              31.5605,74.3265,11, 30,15,130,'06:00','22:00',23,6,1.809,0,'Rickshaw',                'Shama Chowk Metro; Shama Cinema Stop'],
      ['MB-12','Ichra',              31.5198,74.3089,12, 30,15,130,'06:00','22:00',23,6,4.823,1,'Qingqi,Wagon,Rickshaw',  'Ichra Metro; Ichra Bazaar Stop'],
      ['MB-13','Canal',              31.549, 74.328, 13, 30,15,130,'06:00','22:00',23,6,3.717,1,'Speedo,Qingqi,Rickshaw', 'Canal Station; Canal Road Metro; Canal Bridge Stop'],
      ['MB-14','Qaddafi Stadium',    31.543, 74.33,  14, 30,15,130,'06:00','22:00',23,6,0.694,0,'Rickshaw',                'Gaddafi Stadium Metro; National Stadium Stop'],
      ['MB-15','Kalma Chowk',        31.537, 74.333, 15, 30,15,130,'06:00','22:00',23,6,0.725,1,'Qingqi,Speedo,Rickshaw', 'Kalma Chowk Metro; Kalma Chowk Flyover Station'],
      ['MB-16','Model Town',         31.53,  74.3355,16, 30,15,130,'06:00','22:00',23,6,0.814,1,'Qingqi,Speedo,Rickshaw', 'Model Town Metro; Model Town Link Road Station'],
      ['MB-17','Naseerabad',         31.5235,74.3375,17, 30,15,130,'06:00','22:00',23,6,0.747,0,'Rickshaw',                'Naseerabad Metro; Naseerabad BRT Stop'],
      ['MB-18','Ittefaq Hospital',   31.5172,74.3392,18, 30,15,130,'06:00','22:00',23,6,0.719,0,'Rickshaw',                'Ittefaq Hospital Metro; Ittefaq Stop'],
      ['MB-19','Qainchi',            31.5108,74.3408,19, 30,15,130,'06:00','22:00',23,6,0.728,1,'Speedo,Rickshaw',         'Qainchi Metro; Qainchi Morr Station'],
      ['MB-20','Ghazi Chowk',        31.5042,74.3425,20, 30,15,130,'06:00','22:00',23,6,0.751,1,'Qingqi,Speedo,Rickshaw', 'Ghazi Chowk Metro; Ghazi Chowk BRT'],
      ['MB-21','Chungi Amar Sidhu',  31.4975,74.344, 21, 30,15,130,'06:00','22:00',23,6,0.758,1,'Qingqi,Rickshaw',        'Chungi Amar Sidhu Metro; Amar Sidhu Stop'],
      ['MB-22','Kamahan',            31.491, 74.3455,22, 30,15,130,'06:00','22:00',23,6,0.737,0,'Rickshaw',                'Kamahan Metro; Kamahan BRT Stop'],
      ['MB-23','Atari Saroba',       31.4845,74.347, 23, 30,15,130,'06:00','22:00',23,6,0.737,0,'Rickshaw',                'Atari Saroba Metro; Saroba Station'],
      ['MB-24','Nishtar Colony',     31.4778,74.3485,24, 30,15,130,'06:00','22:00',23,6,0.758,0,'Rickshaw',                'Nishtar Colony Metro; Nishtar Colony BRT'],
      ['MB-25','Youhanabad',         31.471, 74.35,  25, 30,15,130,'06:00','22:00',23,6,0.769,1,'Qingqi,Rickshaw',        'Youhanabad Metro; Yohanabad Station'],
      ['MB-26','Dullu Khurd',        31.4645,74.3515,26, 30,15,130,'06:00','22:00',23,6,0.737,0,'Rickshaw',                'Dullu Khurd Metro; Dulla Khurd BRT'],
      ['MB-27','Gajjumata Terminal', 31.4578,74.353, 27, 30,15,130,'06:00','22:00',23,6,0.758,1,'Qingqi,Wagon,Rickshaw',  'Gajjumata Terminal Metro; Gajumata BRT Terminal'],
    ];
    for (final r in rows) {
      b.insert(tblStops, {
        'stop_id': r[0], 'stop_name': r[1], 'transport_mode': 'Metro Bus',
        'station_type': 'Elevated', 'lat': r[2], 'lon': r[3],
        'route_order': r[4], 'base_fare': r[5], 'student_fare': r[6],
        'card_deposit': r[7], 'first_service': r[8], 'last_service': r[9],
        'peak_headway_min': r[10], 'offpeak_headway_min': r[11],
        'dist_from_prev_km': r[12], 'interchange_available': r[13],
        'connected_modes': r[14], 'notes': r[15],
      });
    }
  }

  // ─── ORANGE LINE 26 stations ──────────────────────────────────────────────
  void _insertOrangeLine(Batch b) {
    const rows = [
      ['OL-01','Ali Town Terminal',   'Elevated',    31.378, 74.265,  1, 20,10,200,0.0,   1,'Qingqi,Speedo,Wagon',             'Ali Town; Southern Terminus; Stabling Yard'],
      ['OL-02','Thokar Niaz Baig',   'Elevated',    31.394, 74.278,  2, 20,10,200,2.165, 1,'Speedo,Qingqi',                   'Thokar Niaz Baig Metro'],
      ['OL-03','Canal View',         'Elevated',    31.41,  74.289,  3, 20,10,200,2.063, 0,'Rickshaw',                        'Canal View Station'],
      ['OL-04','Hanjarwal',          'Elevated',    31.428, 74.299,  4, 20,10,200,2.215, 0,'Rickshaw',                        'Hanjarwal Station'],
      ['OL-05','Wahdat Road',        'Elevated',    31.445, 74.308,  5, 25,12,200,2.074, 1,'Qingqi,Rickshaw',                 'Wahdat Road Station'],
      ['OL-06','Awan Town',          'Elevated',    31.458, 74.313,  6, 25,12,200,1.521, 1,'Qingqi,Rickshaw',                 'Awan Town Station'],
      ['OL-07','Sabzazar',           'Elevated',    31.47,  74.317,  7, 25,12,200,1.387, 1,'Qingqi,Speedo',                   'Sabzazar Station'],
      ['OL-08','Khatam-e-Nabuwat',   'Elevated',    31.482, 74.32,   8, 25,12,200,1.364, 0,'Rickshaw',                        'Khatam-e-Nabuwat Station'],
      ['OL-09','Salahudin Road',     'Elevated',    31.494, 74.322,  9, 25,12,200,1.348, 1,'Speedo,Rickshaw',                 'Salahudin Road Station'],
      ['OL-10','Bund Road',          'Elevated',    31.505, 74.3235,10, 30,15,200,1.231, 1,'Speedo,Rickshaw',                 'Bund Road Station'],
      ['OL-11','Samanabad',          'Elevated',    31.516, 74.3245,11, 30,15,200,1.227, 1,'Qingqi,Speedo',                   'Samanabad Station'],
      ['OL-12','Gulshan-e-Ravi',     'Elevated',    31.527, 74.325, 12, 30,15,200,1.224, 1,'Qingqi,Rickshaw',                 'Gulshan-e-Ravi Station'],
      ['OL-13','Chauburji',          'Elevated',    31.538, 74.3255,13, 30,15,200,1.224, 1,'Speedo,Qingqi',                   'Chauburji Station; Chauburji Square'],
      ['OL-14','Anarkali',           'Underground', 31.549, 74.3262,14, 30,15,200,1.225, 1,'Metro Bus (MAO walkway),Speedo,Qingqi','Anarkali Underground; KEY MB Interchange'],
      ['OL-15','GPO',                'Underground', 31.557, 74.327, 15, 35,18,200,0.893, 1,'Speedo,Rickshaw',                 'GPO Underground Station; Mall Road'],
      ['OL-16','Lakshmi',            'Elevated',    31.561, 74.328, 16, 35,18,200,0.455, 1,'Speedo,Rickshaw',                 'Lakshmi Chowk Station'],
      ['OL-17','Railway Station',    'Elevated',    31.563, 74.3295,17, 35,18,200,0.264, 1,'Speedo,Wagon,Rickshaw,Train',      'Lahore Junction Railway Station'],
      ['OL-18','Sultanpura',         'Elevated',    31.567, 74.333, 18, 35,18,200,0.555, 0,'Rickshaw',                        'Sultanpura Station'],
      ['OL-19','UET',                'Elevated',    31.57,  74.338, 19, 35,18,200,0.579, 1,'Qingqi,Rickshaw',                 'University of Engineering Technology'],
      ['OL-20','Baghbanpura',        'Elevated',    31.575, 74.344, 20, 40,20,200,0.795, 1,'Qingqi,Rickshaw',                 'Baghbanpura Station'],
      ['OL-21','Shalamar Garden',    'Elevated',    31.58,  74.351, 21, 40,20,200,0.865, 1,'Qingqi,Rickshaw',                 'Shalamar Gardens Station; Tourist Stop'],
      ['OL-22','Pakistan Mint',      'Elevated',    31.587, 74.358, 22, 40,20,200,1.023, 0,'Rickshaw',                        'Pakistan Mint Station'],
      ['OL-23','Mahmood Booti',      'Elevated',    31.594, 74.365, 23, 45,22,200,1.022, 0,'Rickshaw',                        'Mahmood Booti Station'],
      ['OL-24','Salamatpura',        'Elevated',    31.602, 74.372, 24, 45,22,200,1.109, 0,'Rickshaw',                        'Salamatpura Station'],
      ['OL-25','Islam Park',         'Elevated',    31.61,  74.38,  25, 45,22,200,1.168, 0,'Rickshaw',                        'Islam Park Station'],
      ['OL-26','Dera Gujran Terminal','Elevated',   31.618, 74.387, 26, 45,22,200,1.109, 1,'Qingqi,Wagon',                    'Dera Gujran; Northern Terminus; Depot OCC'],
    ];
    for (final r in rows) {
      b.insert(tblStops, {
        'stop_id': r[0], 'stop_name': r[1], 'transport_mode': 'Orange Line',
        'station_type': r[2], 'lat': r[3], 'lon': r[4],
        'route_order': r[5], 'base_fare': r[6], 'student_fare': r[7],
        'card_deposit': r[8], 'first_service': '05:30', 'last_service': '23:30',
        'peak_headway_min': 5, 'offpeak_headway_min': 8,
        'dist_from_prev_km': r[9], 'interchange_available': r[10],
        'connected_modes': r[11], 'notes': r[12],
      });
    }
  }

  // ─── SPEEDO BUS 34 routes ─────────────────────────────────────────────────
  void _insertSpeedo(Batch b) {
    const rows = [
      ['SP-01','Daroghawala - Airport',                 'Daroghawala',              'Allama Iqbal Airport',  'GT Road, Shalimar Link Road',                              14.5,'No',                    'No'],
      ['SP-02','Daroghawala - Lari Adda (via UET)',     'Daroghawala',              'Lari Adda',             'Chamra Mandi, Cooper Store, UET, Shalimar Chowk',          12.0,'No',                    'Yes-UET'],
      ['SP-03','Shimla Pahari - Mughalpura',            'Shimla Pahari',            'Mughalpura',            'Durand Road, Queen Mary, Garhi Shahu, Cooper Store',        10.0,'No',                    'No'],
      ['SP-04','Cooper Store - Mughalpura',             'Cooper Store',             'Mughalpura',            'Workshop Road, Mughalpura Road',                             5.5,'No',                    'No'],
      ['SP-05','Singhpura - Mughalpura',                'Singhpura',                'Mughalpura',            'Wheatman Road, Griffin Road',                                6.0,'No',                    'No'],
      ['SP-06','RA Bazar - Civil Secretariat',          'RA Bazar',                 'Civil Secretariat',     'PAF Market, Fortress, Canal Bridge, GPO, Anarkali, PU',     22.0,'Yes-Civil Sec',         'Yes-GPO/Anarkali'],
      ['SP-07','Bagrian - Kalma Chowk (via MB)',        'Bagrian',                  'Kalma Chowk',           'Ghazi Chowk, Model Town Link, Ittefaq, Naseerabad',         18.0,'Yes-Kalma/Model/Ghazi', 'No'],
      ['SP-08','Fauji Foundation - Chungi Amar Sidhu', 'Fauji Foundation',         'Chungi Amar Sidhu',     'DHA, Defence Chowk, Shoukat Town, Ghazi Chowk',            16.0,'Yes-Ghazi/Chungi',       'No'],
      ['SP-09','Railway Station - Sham Nagar',          'Railway Station',          'Sham Nagar',            'Shimla Pahari, Lahore Zoo, Ganga Ram, Qartaba, Chauburji',  12.0,'Yes-Qartaba',           'Yes-Railway/Chauburji'],
      ['SP-10','Multan Chungi - Qartaba Chowk',        'Multan Chungi',            'Qartaba Chowk',         'Mustafa Town, Karim Block, Canal, Ichra, Shama',            15.0,'Yes-Qartaba/Canal/Ichra','No'],
      ['SP-11','Niazi Interchange - Salamatpura',       'Niazi Interchange',        'Salamatpura',           'Ring Road, Band Road, Sue Wala Road',                       13.0,'No',                    'Yes-Salamatpura'],
      ['SP-12','RA Bazar - Daroghawala (GT Road)',      'RA Bazar',                 'Daroghawala',           'GT Road, Shalimar Link, Tufail Road, Sarfraz Rafique',      14.0,'No',                    'No'],
      ['SP-13','Bata Pur - Daroghawala',                'Bata Pur',                 'Daroghawala',           'GT Road',                                                   11.0,'No',                    'No'],
      ['SP-14','QAI - Airport (Harbanspura)',           'Quaid-e-Azam Interchange', 'Allama Iqbal Airport',  'Harbanspura Road, Zarar Shaheed Road',                      10.0,'No',                    'No'],
      ['SP-15','Ravi Road - Band Road',                 'Ravi Road',                'Band Road',             'Shahdara, Ring Road, Niazi Interchange',                    12.0,'Yes-Shahdara terminus',  'Yes-Bund Road'],
      ['SP-16','Shahdara - Bhatti Chowk (Main)',        'Shahdara Terminal',        'Bhatti Chowk',          'GT Road corridor - most travelled route',                   16.0,'Yes-Both Terminals',     'No'],
      ['SP-17','Saggian - Shahdara',                    'Saggian Bridge',           'Shahdara Terminal',     'Ravi Bridge, Shahdara Main',                                 6.0,'Yes-Shahdara',           'No'],
      ['SP-18','Airport - Shahdara (GT Express)',       'Allama Iqbal Airport',     'Shahdara Terminal',     'Shalimar Link, GT Road',                                    16.0,'Yes-Shahdara',           'No'],
      ['SP-19','Depot Chowk - Thokar (via Canal Bank)', 'Depot Chowk',             'Thokar Niaz Baig',      'Madar-e-Millat, Ali Road, Baig Road, Canal Bank',           18.0,'No',                    'Yes-Thokar'],
      ['SP-20','Depot Chowk - Thokar (via Sutlej)',     'Depot Chowk',             'Thokar Niaz Baig',      'Madar-e-Millat, Sutlej Avenue, Nazaria-e-Pakistan',         16.0,'No',                    'Yes-Thokar'],
      ['SP-21','Valencia - Thokar Niaz Baig',           'Valencia Town',            'Thokar Niaz Baig',      'Valencia Main Blvd, Khayaban-e-Jinnah, Raiwind Road',       13.0,'No',                    'Yes-Thokar/AliTown'],
      ['SP-22','Multan Chungi - Ghazi Chowk',          'Multan Chungi',            'Ghazi Chowk',           'College Road, Maulana Shaukat Ali Road, Wahdat Road',         9.0,'Yes-Ghazi',              'Yes-Wahdat'],
      ['SP-23','RA Bazar - Railway Station (Bedian Rd)','RA Bazar',                'Railway Station',       'Lahore-Bedian Road, Allama Iqbal Road',                     13.0,'No',                    'Yes-Railway'],
      ['SP-24','RA Bazar - Daroghawala (Sarfraz Rd)',  'RA Bazar',                 'Daroghawala',           'GT Road, Shalimar Link, Tufail, Sarfraz Rafique Road',      14.5,'No',                    'No'],
      ['SP-25','Model Town Outer Circle',               'Model Town',               'Model Town (Loop)',      'Outer Circle Road - Circular Route',                         8.0,'Yes-Model Town',         'No'],
      ['SP-26','7-Up Stop - Faisal Ghuman Chowk',      '7-Up Stop',                'Faisal Ghuman Chowk',   'Gurumangat Rd, Academy Rd, Walton Rd, Khayaban-e-Iqbal',    7.0,'No',                    'No'],
      ['SP-27','Girja Chowk - Defence Mor',            'Girja Chowk',              'Defence Mor',           'Abid Majeed Rd, Shami Rd, Walton Road',                      8.0,'No',                    'No'],
      ['SP-28','Doctor Hospital - Expo Center',         'Doctor Hospital',          'Expo Center',           'Abdul Haque Road',                                            5.0,'No',                    'No'],
      ['SP-29','Depot Chowk - Rehmat Chowk (Abaseen)', 'Depot Chowk',             'Rehmat Chowk',          'Madar-e-Millat, Sutlej Ave, Wapda Ave, Abu Bakar Chowk',    14.0,'No',                    'No'],
      ['SP-30','RA Bazar - Scheme Morr (Express)',      'RA Bazar',                 'Scheme Morr',           'Shami Rd, Jinnah Flyover, Ali Zaib, Kalma, Barkat Market',  14.0,'Yes-Kalma',              'No'],
      ['SP-31','Lari Adda - Airport (Express)',         'Lari Adda',                'Allama Iqbal Airport',  'Circular Rd, Railway Station, Allama Iqbal Rd, Ring Road',  18.0,'No',                    'Yes-Railway'],
      ['SP-32','RA Bazar - Depot Chowk (Express)',      'RA Bazar',                 'Depot Chowk',           'Walton Rd, Qainchi, Peco Rd, Madar-e-Millat Rd',            13.0,'Yes-Qainchi',            'No'],
      ['SP-33','Saddar - Sherpao Bridge',              'Saddar Bazar',             'Sherpao Bridge',        'Lahore Road, Allama Iqbal Rd, Canal Bank, Zahoor Elahi',    11.0,'No',                    'No'],
      ['SP-34','RA Bazar - Dharampura',                 'RA Bazar',                 'Dharampura',            'Tufail Rd, Sarwar Rd, Allama Iqbal Road',                   10.0,'No',                    'No'],
    ];
    for (final r in rows) {
      b.insert(tblSpeedo, {
        'route_id': r[0], 'route_name': r[1], 'from_terminal': r[2],
        'to_terminal': r[3], 'via_key_stops': r[4], 'approx_length_km': r[5],
        'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130,
        'first_service': '06:00', 'last_service': '23:00',
        'connects_metro_bus': r[6], 'connects_orange_line': r[7],
      });
    }
  }

  // ─── QINGQI / VAN 50 routes ───────────────────────────────────────────────
  void _insertQingqi(Batch b) {
    const rows = [
      ['QQ-01','Shahdara Terminal',   'Shahdara Bagh',          'Shahdara Main Market',        15,2.0,'Shahdara Terminal',  'None'],
      ['QQ-02','Shahdara Terminal',   'Shahdara Town',          'Township Road',               20,3.5,'Shahdara Terminal',  'None'],
      ['QQ-03','Gajjumata Terminal',  'Multan Chungi',          'Bhatta Chowk',                20,4.0,'Gajjumata Terminal', 'None'],
      ['QQ-04','Gajjumata Terminal',  'Ferozepur Road',         'Green Town',                  25,5.0,'Gajjumata Terminal', 'None'],
      ['QQ-05','Model Town Metro',    'Model Town Society',     'Model Town Link Road',        10,2.0,'Model Town',         'None'],
      ['QQ-06','Model Town Metro',    'Johar Town',             'Canal Bank Road',             20,4.5,'Model Town',         'None'],
      ['QQ-07','Kalma Chowk',        'Gulberg III',            'MM Alam Road, Firdous Market',15,3.0,'Kalma Chowk',        'None'],
      ['QQ-08','Kalma Chowk',        'Garden Town',            'GOR-1 Road',                  15,2.5,'Kalma Chowk',        'None'],
      ['QQ-09','Ghazi Chowk',        'Faisal Town',            'Faisal Town Main',            20,3.5,'Ghazi Chowk',        'None'],
      ['QQ-10','Ghazi Chowk',        'Johar Town Phase 2',     'College Road',                25,5.0,'Ghazi Chowk',        'None'],
      ['QQ-11','Canal MB Station',   'DHA Phase 2',            'Defence Road',                30,6.0,'Canal',              'None'],
      ['QQ-12','Canal MB Station',   'Gulberg Main',           'Canal Bank Road',             15,3.0,'Canal',              'None'],
      ['QQ-13','Ichra Metro',        'Ichra Bazaar',           'Ichra Main Road',             10,1.5,'Ichra',              'None'],
      ['QQ-14','Ichra Metro',        'Mozang Chungi',          'Mozang Road',                 15,3.0,'Ichra',              'Anarkali'],
      ['QQ-15','Bhatti Chowk',       'Data Darbar',            'Rang Mahal Road',             15,2.5,'Bhatti Chowk',       'GPO'],
      ['QQ-16','Bhatti Chowk',       'Walled City',            'Circular Road, Lohari Gate',  15,2.0,'Bhatti Chowk',       'GPO'],
      ['QQ-17','Ali Town Terminal',  'Raiwind Road Colonies',  'Raiwind Road',                20,4.0,'None',               'Ali Town Terminal'],
      ['QQ-18','Ali Town Terminal',  'DHA Phase 7',            'DHA Main Boulevard',          30,7.0,'None',               'Ali Town Terminal'],
      ['QQ-19','Thokar Niaz Baig',   'DHA Phase 6',            'DHA Main Blvd',               25,5.0,'None',               'Thokar Niaz Baig'],
      ['QQ-20','Thokar Niaz Baig',   'Bahria Town',            'Ring Road',                   40,9.0,'None',               'Thokar Niaz Baig'],
      ['QQ-21','Anarkali OL Station','Walled City (Bhati Gate)','Lohari Gate Road',           15,2.0,'MAO College',        'Anarkali'],
      ['QQ-22','Anarkali OL Station','PU Old Campus',          'University Road',             10,1.5,'MAO College',        'Anarkali'],
      ['QQ-23','UET Station',        'Gulberg III',            'Ferozepur Road',              20,5.0,'None',               'UET'],
      ['QQ-24','UET Station',        'Liberty Market',         'Main Blvd Gulberg',           15,4.0,'None',               'UET'],
      ['QQ-25','Samanabad OL',       'Samanabad Colony',       'Samanabad Main Road',         10,2.0,'None',               'Samanabad'],
      ['QQ-26','Samanabad OL',       'Firdous Market',         'Gulberg Road',                15,3.0,'None',               'Samanabad'],
      ['QQ-27','Gulshan-e-Ravi OL',  'Gulshan-e-Ravi Colony', 'Gulshan Main Road',           10,1.5,'None',               'Gulshan-e-Ravi'],
      ['QQ-28','Wahdat Road OL',     'Wahdat Colony',          'Wahdat Road',                 10,2.0,'None',               'Wahdat Road'],
      ['QQ-29','Sabzazar OL',        'Sabzazar Colony',        'Sabzazar Main',               10,2.0,'None',               'Sabzazar'],
      ['QQ-30','Awan Town OL',       'Awan Town Colony',       'Awan Town Main',              10,2.0,'None',               'Awan Town'],
      ['QQ-31','Youhanabad MB',      'Youhanabad Colony',      'Youhanabad Main Road',        10,2.0,'Youhanabad',         'None'],
      ['QQ-32','Youhanabad MB',      'Township',               'Township Road',               20,4.0,'Youhanabad',         'None'],
      ['QQ-33','Chungi Amar Sidhu',  'DHA Phase 4',            'Defence Road',                25,5.0,'Chungi Amar Sidhu',  'None'],
      ['QQ-34','Nishtar Colony MB',  'Nishtar Colony',         'Nishtar Colony Road',         10,2.0,'Nishtar Colony',     'None'],
      ['QQ-35','Qainchi MB',         'Township',               'Township Main Road',          15,3.0,'Qainchi',            'None'],
      ['QQ-36','Railway Station OL', 'Mozang',                 'Mozang Road',                 15,3.0,'MAO College',        'Railway Station'],
      ['QQ-37','Railway Station OL', 'Badami Bagh',            'Circular Road',               20,4.0,'Shahdara Terminal',  'Railway Station'],
      ['QQ-38','GPO Station OL',     'The Mall Road',          'Mall Road Corridor',          10,1.5,'None',               'GPO'],
      ['QQ-39','Chauburji OL',       'Mozang Chungi',          'Lake Road',                   10,2.0,'Qartaba Chowk',      'Chauburji'],
      ['QQ-40','Chauburji OL',       'Sham Nagar',             'Mcleod Road',                 15,3.0,'Qartaba Chowk',      'Chauburji'],
      ['QQ-41','Shalamar OL',        'Baghbanpura Colony',     'GT Road access lanes',        10,2.0,'None',               'Shalamar Garden'],
      ['QQ-42','Dera Gujran',        'Islam Park Colony',      'GT Road',                     15,3.0,'None',               'Dera Gujran Terminal'],
      ['QQ-43','Dera Gujran',        'Shahdara Town',          'GT Road, Shahdara Bagh',      25,5.0,'Shahdara Terminal',  'Dera Gujran Terminal'],
      ['QQ-44','Bund Road OL',       'Shahpur Kanjran',        'Bund Road',                   20,4.0,'None',               'Bund Road'],
      ['QQ-45','Salahudin OL',       'Kot Lakhpat',            'Ring Road',                   25,5.5,'None',               'Salahudin Road'],
      ['QQ-46','Khatam-e-Nabuwat',   'Sabzazar Ext',           'Side streets',                10,2.5,'None',               'Khatam-e-Nabuwat'],
      ['QQ-47','Ittefaq Hospital MB','Ittefaq Colony',         'Hospital Road',               10,2.0,'Ittefaq Hospital',   'None'],
      ['QQ-48','Kamahan MB',         'Kamahan Village',        'Kamahan Road',                10,2.0,'Kamahan',            'None'],
      ['QQ-49','Civil Secretariat MB','Shadman',               'Shadman Road',                15,3.0,'Civil Secretariat',  'None'],
      ['QQ-50','MAO College MB',     'Anarkali Bazaar',        'Anarkali Road',               10,1.5,'MAO College',        'Anarkali'],
    ];
    for (final r in rows) {
      b.insert(tblQingqi, {
        'route_id': r[0], 'from_stop': r[1], 'to_stop': r[2],
        'via_landmarks': r[3], 'approx_fare': r[4], 'distance_km': r[5],
        'nearest_metro_bus_stn': r[6], 'nearest_ol_stn': r[7],
        'operating_hours': '06:00-22:00',
        'notes': 'Cash only; no card; negotiate before boarding',
      });
    }
  }

  // ─── INTERCHANGE MAP 18 points ────────────────────────────────────────────
  void _insertInterchanges(Batch b) {
    const rows = [
      ['IX-01','MAO College / Anarkali',    'Metro Bus',   'Orange Line',                      31.5772,74.3235,'Underground Walkway (future)','5-8', 'KEY MB-OL interchange; MAO College MB to Anarkali OL'],
      ['IX-02','Railway Station',           'Orange Line', 'Speedo; Wagon; Train; Rickshaw',   31.563, 74.3295,'Surface Transfer',           '3-5', 'OL Railway Stn - Lahore Junction; Speedo SP-09/SP-31'],
      ['IX-03','Shahdara Terminal',         'Metro Bus',   'Qingqi; Wagon; Rickshaw; Speedo',  31.618, 74.3142,'Surface Transfer',           '2-3', 'MB Northern Terminus; QQ-01/02; SP-16/SP-17 hub'],
      ['IX-04','Gajjumata Terminal',        'Metro Bus',   'Qingqi; Wagon; Rickshaw',          31.4578,74.353, 'Surface Transfer',           '2-3', 'MB Southern Terminus; QQ-03/04'],
      ['IX-05','Ali Town Terminal',         'Orange Line', 'Qingqi; Speedo; Wagon',            31.378, 74.265, 'Surface Transfer',           '2-3', 'OL Southern Terminus; SP-21; QQ-17/18'],
      ['IX-06','Thokar Niaz Baig',          'Orange Line', 'Speedo SP-19/20/21; Qingqi',       31.394, 74.278, 'Surface Transfer',           '3-5', 'Major south Lahore hub; 3 Speedo routes terminate here'],
      ['IX-07','Anarkali (OL Underground)', 'Orange Line', 'Speedo SP-06; Qingqi QQ-21/22',   31.549, 74.3262,'Underground to Surface',     '5-7', 'Underground exit to Speedo & Qingqi on surface'],
      ['IX-08','GPO (OL Underground)',      'Orange Line', 'Speedo SP-06; Rickshaw',           31.557, 74.327, 'Underground to Surface',     '4-6', 'Mall Road surface; SP-06 route passes GPO'],
      ['IX-09','Kalma Chowk',              'Metro Bus',   'Qingqi QQ-07/08; Speedo SP-07/30', 31.537, 74.333, 'Surface Transfer',           '2-3', 'Major Gulberg-area hub'],
      ['IX-10','Model Town',               'Metro Bus',   'Qingqi QQ-05/06; Speedo SP-07/25', 31.53,  74.3355,'Surface Transfer',           '2-3', 'SP-25 circular route starts here'],
      ['IX-11','Ghazi Chowk',             'Metro Bus',   'Qingqi QQ-09/10; Speedo SP-08/22', 31.5042,74.3425,'Surface Transfer',           '2-3', 'SP-22 Multan Chungi-Ghazi terminates here'],
      ['IX-12','Canal MB',                'Metro Bus',   'Qingqi QQ-11/12; Speedo SP-10',    31.549, 74.328, 'Surface Transfer',           '2-3', 'Canal area; SP-10 passes through'],
      ['IX-13','Samanabad OL',            'Orange Line', 'Qingqi QQ-25/26; Speedo',          31.516, 74.3245,'Surface Transfer',           '2-3', ''],
      ['IX-14','Chauburji OL',            'Orange Line', 'Speedo SP-09; Qingqi QQ-39/40',    31.538, 74.3255,'Surface Transfer',           '3-5', 'SP-09 Railway-Sham Nagar passes here'],
      ['IX-15','Qartaba Chowk',           'Metro Bus',   'Speedo SP-09/SP-10; Qingqi',       31.554, 74.309, 'Surface Transfer',           '2-3', 'SP-09 & SP-10 both stop at Qartaba'],
      ['IX-16','Bhatti Chowk',            'Metro Bus',   'Speedo SP-16; Qingqi QQ-15/16',    31.5935,74.3205,'Surface Transfer',           '2-3', 'SP-16 Shahdara-Bhatti terminates here'],
      ['IX-17','Dera Gujran Terminal',    'Orange Line', 'Qingqi QQ-42/43; Wagon',           31.618, 74.387, 'Surface Transfer',           '2-3', 'OL Northern Terminus; depot here'],
      ['IX-18','UET OL',                  'Orange Line', 'Qingqi QQ-23/24',                  31.57,  74.338, 'Surface Transfer',           '2-3', 'Student area; Qingqi to Gulberg/Liberty'],
    ];
    for (final r in rows) {
      b.insert(tblInterchange, {
        'interchange_id': r[0], 'stop_name': r[1],
        'primary_mode': r[2],   'secondary_modes': r[3],
        'lat': r[4],            'lon': r[5],
        'transfer_type': r[6],  'walk_time_min': r[7],
        'notes': r[8],
      });
    }
  }

  // ════════════════════════════════════════════════════════════════════════
  //  PUBLIC QUERY METHODS
  // ════════════════════════════════════════════════════════════════════════

  /// Autocomplete search — stop name or notes/aliases
  Future<List<Map<String, dynamic>>> searchStops(String query) async {
    if (query.trim().length < 2) return [];
    final db = await database;
    return db.rawQuery('''
      SELECT stop_id, stop_name, transport_mode, station_type,
             lat, lon, base_fare, interchange_available, connected_modes
      FROM $tblStops
      WHERE stop_name LIKE ? OR notes LIKE ?
      ORDER BY transport_mode ASC, route_order ASC LIMIT 10
    ''', ['%$query%', '%$query%']);
  }

  Future<List<Map<String, dynamic>>> getMetroBusStops() async {
    final db = await database;
    return db.query(tblStops,
        where: 'transport_mode = ?', whereArgs: ['Metro Bus'],
        orderBy: 'route_order ASC');
  }

  Future<List<Map<String, dynamic>>> getOrangeLineStops() async {
    final db = await database;
    return db.query(tblStops,
        where: 'transport_mode = ?', whereArgs: ['Orange Line'],
        orderBy: 'route_order ASC');
  }

  Future<List<Map<String, dynamic>>> getAllStops() async {
    final db = await database;
    return db.query(tblStops, orderBy: 'transport_mode ASC, route_order ASC');
  }

  Future<List<Map<String, dynamic>>> getInterchangeStops() async {
    final db = await database;
    return db.query(tblStops,
        where: 'interchange_available = 1',
        orderBy: 'transport_mode ASC, route_order ASC');
  }

  Future<List<Map<String, dynamic>>> getAllInterchanges() async {
    final db = await database;
    return db.query(tblInterchange);
  }

  Future<List<Map<String, dynamic>>> getNearbyStops({
    required double lat, required double lon, double radiusDeg = 0.015,
  }) async {
    final db = await database;
    return db.rawQuery('''
      SELECT *, ((lat-?)*(lat-?)+(lon-?)*(lon-?)) AS dist_sq
      FROM $tblStops
      WHERE lat BETWEEN ? AND ? AND lon BETWEEN ? AND ?
      ORDER BY dist_sq ASC LIMIT 8
    ''', [lat,lat,lon,lon,
          lat-radiusDeg, lat+radiusDeg,
          lon-radiusDeg, lon+radiusDeg]);
  }

  Future<List<Map<String, dynamic>>> getQingqiNearMetroBus(String stn) async {
    final db = await database;
    return db.query(tblQingqi,
        where: 'nearest_metro_bus_stn = ?', whereArgs: [stn],
        orderBy: 'approx_fare ASC');
  }

  Future<List<Map<String, dynamic>>> getQingqiNearOrangeLine(String stn) async {
    final db = await database;
    return db.query(tblQingqi,
        where: 'nearest_ol_stn = ?', whereArgs: [stn],
        orderBy: 'approx_fare ASC');
  }

  Future<List<Map<String, dynamic>>> getAllSpeedoRoutes() async {
    final db = await database;
    return db.query(tblSpeedo, orderBy: 'route_id ASC');
  }

  Future<List<Map<String, dynamic>>> getSpeedoByMetroBus(String stn) async {
    final db = await database;
    return db.query(tblSpeedo,
        where: 'connects_metro_bus LIKE ?', whereArgs: ['%$stn%']);
  }

  Future<List<Map<String, dynamic>>> getSpeedoByOrangeLine(String stn) async {
    final db = await database;
    return db.query(tblSpeedo,
        where: 'connects_orange_line LIKE ?', whereArgs: ['%$stn%']);
  }

  Future<List<Map<String, dynamic>>> getCoveredTransportStops() async {
    final db = await database;
    return db.rawQuery('''
      SELECT * FROM $tblStops
      WHERE transport_mode IN ('Metro Bus','Orange Line')
      ORDER BY transport_mode ASC, route_order ASC
    ''');
  }

  Future<List<Map<String, dynamic>>> getAllQingqi() async {
    final db = await database;
    return db.query(tblQingqi, orderBy: 'route_id ASC');
  }

  Future<Map<String, dynamic>?> getStopByStopId(String stopId) async {
    final db = await database;
    final res = await db.query(
      tblStops,
      where: 'stop_id = ?',
      whereArgs: [stopId],
      limit: 1,
    );
    return res.isNotEmpty ? res.first : null;
  }

  Future<void> resetDatabase() async {
    await deleteDatabase(join(await getDatabasesPath(), _dbName));
    _db = null;
    await database;
  }
}
