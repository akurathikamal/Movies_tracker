import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/theatre.dart';

/// Permanent on-device SQLite database for `flutter beng` (schema v2).
/// Supports multi-city Indian places (Theatres, Temples, Food Places, Beautiful Places)
/// while migrating existing v1 Bengaluru theatre ticks & movie logs with zero data loss.
class LocalDatabase {
  LocalDatabase._({DatabaseFactory? factory, String? customPath})
      : _factory = factory,
        _customPath = customPath;

  factory LocalDatabase.device() => LocalDatabase._();

  factory LocalDatabase.forTest(DatabaseFactory factory, {String path = inMemoryDatabasePath}) {
    return LocalDatabase._(factory: factory, customPath: path);
  }

  static const String _dbName = 'flutter_beng.db';
  static const int _dbVersion = 3;
  static const String seedAssetPath = 'assets/data/india_places.json';

  final DatabaseFactory? _factory;
  final String? _customPath;
  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;

    if (!kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
      if (_factory == null) {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
      }
    }

    final factory = _factory ?? databaseFactory;
    final dbPath = _customPath ?? p.join(await factory.getDatabasesPath(), _dbName);

    _db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE theatres (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        area TEXT NOT NULL,
        city TEXT NOT NULL DEFAULT 'Bengaluru',
        place_type TEXT NOT NULL DEFAULT 'theatre',
        category TEXT NOT NULL,
        group_name TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        sort_order INTEGER NOT NULL DEFAULT 0,
        seen_direct INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE screens (
        id TEXT PRIMARY KEY,
        theatre_id TEXT NOT NULL,
        name TEXT NOT NULL,
        format TEXT NOT NULL DEFAULT '',
        is_seen INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (theatre_id) REFERENCES theatres(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE movie_logs (
        id TEXT PRIMARY KEY,
        theatre_id TEXT NOT NULL,
        screen_id TEXT NOT NULL DEFAULT '',
        movie TEXT NOT NULL,
        purpose TEXT NOT NULL DEFAULT '',
        watched_date TEXT NOT NULL DEFAULT '',
        amount_spent REAL NOT NULL DEFAULT 0,
        rating INTEGER,
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        operation TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_theatres_city ON theatres(city)');
    await db.execute('CREATE INDEX idx_theatres_type ON theatres(place_type)');
    await db.execute('CREATE INDEX idx_screens_theatre ON screens(theatre_id)');
    await db.execute('CREATE INDEX idx_logs_theatre ON movie_logs(theatre_id)');
    await db.execute('CREATE INDEX idx_logs_screen ON movie_logs(screen_id)');
  }

  /// Lossless upgrade across schema versions:
  /// - v1 -> v2: Multi-city places (`city`, `place_type`, `purpose`)
  /// - v2 -> v3: Expense tracking (`amount_spent` in ₹)
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute("ALTER TABLE theatres ADD COLUMN city TEXT NOT NULL DEFAULT 'Bengaluru'");
      await db.execute("ALTER TABLE theatres ADD COLUMN place_type TEXT NOT NULL DEFAULT 'theatre'");
      await db.execute("ALTER TABLE movie_logs ADD COLUMN purpose TEXT NOT NULL DEFAULT ''");
      await db.execute('CREATE INDEX IF NOT EXISTS idx_theatres_city ON theatres(city)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_theatres_type ON theatres(place_type)');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE movie_logs ADD COLUMN amount_spent REAL NOT NULL DEFAULT 0');
    }
  }

  /// Ensures all default places from `india_places.json` exist locally.
  /// On existing v1 databases, this adds new cities/temples/food/beautiful places
  /// WITHOUT overwriting any user's saved ticks, edits, or movie logs.
  Future<void> seedIfEmpty({String? rawJsonOverride}) async {
    final db = await database;
    final raw = rawJsonOverride ?? await rootBundle.loadString(seedAssetPath);
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;

    final existingRows = await db.query('theatres', columns: ['id']);
    final existingIds = existingRows.map((r) => r['id'] as String).toSet();

    await db.transaction((txn) async {
      for (var i = 0; i < list.length; i++) {
        final t = list[i] as Map<String, dynamic>;
        final placeId = t['id'] as String;
        if (existingIds.contains(placeId)) continue;

        await txn.insert(
          'theatres',
          {
            'id': placeId,
            'name': t['name'] as String,
            'area': t['area'] as String,
            'city': (t['city'] as String?) ?? 'Bengaluru',
            'place_type': (t['placeType'] as String?) ?? 'theatre',
            'category': t['category'] as String,
            'group_name': (t['group'] ?? t['groupName']) as String,
            'note': (t['note'] as String?) ?? '',
            'sort_order': i,
            'seen_direct': 0,
            'updated_at': 0,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        final screens = (t['screens'] as List<dynamic>? ?? []);
        for (var j = 0; j < screens.length; j++) {
          final s = screens[j] as Map<String, dynamic>;
          await txn.insert(
            'screens',
            {
              'id': s['id'] as String,
              'theatre_id': placeId,
              'name': s['name'] as String,
              'format': (s['format'] as String?) ?? '',
              'is_seen': 0,
              'sort_order': j,
              'updated_at': 0,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
    });
  }

  Future<void> seedFromJsonList(String rawJson, {bool enqueueSync = false}) async {
    final db = await database;
    final List<dynamic> list = jsonDecode(rawJson) as List<dynamic>;
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      for (var i = 0; i < list.length; i++) {
        final t = list[i] as Map<String, dynamic>;
        final theatreId = t['id'] as String;
        await txn.insert(
          'theatres',
          {
            'id': theatreId,
            'name': t['name'] as String,
            'area': t['area'] as String,
            'city': (t['city'] as String?) ?? 'Bengaluru',
            'place_type': (t['placeType'] as String?) ?? 'theatre',
            'category': t['category'] as String,
            'group_name': (t['group'] ?? t['groupName']) as String,
            'note': (t['note'] as String?) ?? '',
            'sort_order': i,
            'seen_direct': 0,
            'updated_at': 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        final screens = (t['screens'] as List<dynamic>? ?? []);
        for (var j = 0; j < screens.length; j++) {
          final s = screens[j] as Map<String, dynamic>;
          await txn.insert(
            'screens',
            {
              'id': s['id'] as String,
              'theatre_id': theatreId,
              'name': s['name'] as String,
              'format': (s['format'] as String?) ?? '',
              'is_seen': 0,
              'sort_order': j,
              'updated_at': 0,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        if (enqueueSync) {
          await txn.insert('sync_queue', {
            'entity': 'theatre',
            'entity_id': theatreId,
            'operation': 'upsert',
            'created_at': now,
          });
        }
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Reads
  // ---------------------------------------------------------------------------
  Future<List<Theatre>> loadAllTheatres() async {
    final db = await database;
    final tRows = await db.query('theatres', orderBy: 'sort_order ASC, name ASC');
    final sRows = await db.query('screens', orderBy: 'sort_order ASC, name ASC');

    final screenMap = <String, List<ScreenItem>>{};
    for (final row in sRows) {
      final item = ScreenItem.fromDbMap(row);
      screenMap.putIfAbsent(item.theatreId, () => []).add(item);
    }

    return tRows
        .map((row) => Theatre.fromDbMap(row, screenMap[row['id'] as String] ?? const []))
        .toList();
  }

  Future<List<MovieLog>> loadAllLogs({bool includeDeleted = false}) async {
    final db = await database;
    final rows = await db.query(
      'movie_logs',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'watched_date DESC, created_at DESC',
    );
    return rows.map(MovieLog.fromDbMap).toList();
  }

  Future<Theatre?> getTheatreById(String theatreId) async {
    final db = await database;
    final tRows = await db.query('theatres', where: 'id = ?', whereArgs: [theatreId], limit: 1);
    if (tRows.isEmpty) return null;
    final sRows = await db.query(
      'screens',
      where: 'theatre_id = ?',
      whereArgs: [theatreId],
      orderBy: 'sort_order ASC, name ASC',
    );
    return Theatre.fromDbMap(
      tRows.first,
      sRows.map(ScreenItem.fromDbMap).toList(),
    );
  }

  Future<ScreenItem?> getScreenById(String screenId) async {
    final db = await database;
    final rows = await db.query('screens', where: 'id = ?', whereArgs: [screenId], limit: 1);
    if (rows.isEmpty) return null;
    return ScreenItem.fromDbMap(rows.first);
  }

  Future<MovieLog?> getLogById(String logId) async {
    final db = await database;
    final rows = await db.query('movie_logs', where: 'id = ?', whereArgs: [logId], limit: 1);
    if (rows.isEmpty) return null;
    return MovieLog.fromDbMap(rows.first);
  }

  // ---------------------------------------------------------------------------
  // Writes (every mutation writes locally + adds an item to sync_queue)
  // ---------------------------------------------------------------------------
  Future<void> _enqueue(DatabaseExecutor txn, String entity, String entityId, String op, int now) async {
    await txn.delete(
      'sync_queue',
      where: 'entity = ? AND entity_id = ?',
      whereArgs: [entity, entityId],
    );
    await txn.insert('sync_queue', {
      'entity': entity,
      'entity_id': entityId,
      'operation': op,
      'created_at': now,
    });
  }

  Future<void> upsertTheatre(Theatre theatre, {bool enqueueSync = true}) async {
    final db = await database;
    final now = theatre.updatedAt > 0 ? theatre.updatedAt : DateTime.now().millisecondsSinceEpoch;
    final model = theatre.copyWith(updatedAt: now);

    await db.transaction((txn) async {
      await txn.insert('theatres', model.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueue(txn, 'theatre', model.id, 'upsert', now);
      }
      for (final s in model.screens) {
        final sm = s.copyWith(theatreId: model.id, updatedAt: s.updatedAt > 0 ? s.updatedAt : now);
        await txn.insert('screens', sm.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
        if (enqueueSync) {
          await _enqueue(txn, 'screen', sm.id, 'upsert', now);
        }
      }
    });
  }

  Future<void> upsertScreen(ScreenItem screen, {bool enqueueSync = true}) async {
    final db = await database;
    final now = screen.updatedAt > 0 ? screen.updatedAt : DateTime.now().millisecondsSinceEpoch;
    final model = screen.copyWith(updatedAt: now);

    await db.transaction((txn) async {
      await txn.insert('screens', model.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueue(txn, 'screen', model.id, 'upsert', now);
      }
    });
  }

  Future<void> deleteScreen(String screenId, {bool enqueueSync = true}) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.delete('screens', where: 'id = ?', whereArgs: [screenId]);
      if (enqueueSync) {
        await _enqueue(txn, 'screen', screenId, 'delete', now);
      }
    });
  }

  Future<void> setTheatreSeenDirect(String theatreId, bool seenDirect, {bool enqueueSync = true}) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.update(
        'theatres',
        {'seen_direct': seenDirect ? 1 : 0, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [theatreId],
      );
      if (enqueueSync) {
        await _enqueue(txn, 'theatre', theatreId, 'upsert', now);
      }
    });
  }

  Future<void> setScreenSeen(String screenId, bool isSeen, {bool enqueueSync = true}) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.update(
        'screens',
        {'is_seen': isSeen ? 1 : 0, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [screenId],
      );
      if (enqueueSync) {
        await _enqueue(txn, 'screen', screenId, 'upsert', now);
      }
    });
  }

  Future<void> upsertLog(MovieLog log, {bool enqueueSync = true}) async {
    final db = await database;
    final now = log.updatedAt > 0 ? log.updatedAt : DateTime.now().millisecondsSinceEpoch;
    final model = MovieLog(
      id: log.id,
      theatreId: log.theatreId,
      screenId: log.screenId,
      movie: log.movie,
      purpose: log.purpose,
      watchedDate: log.watchedDate,
      amountSpent: log.amountSpent,
      rating: log.rating,
      note: log.note,
      createdAt: log.createdAt,
      updatedAt: now,
      isDeleted: log.isDeleted,
    );

    await db.transaction((txn) async {
      await txn.insert('movie_logs', model.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueue(txn, 'log', model.id, 'upsert', now);
      }
    });
  }

  Future<void> softDeleteLog(String logId, {bool enqueueSync = true}) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.update(
        'movie_logs',
        {'is_deleted': 1, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [logId],
      );
      if (enqueueSync) {
        await _enqueue(txn, 'log', logId, 'upsert', now);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Sync Queue Helpers
  // ---------------------------------------------------------------------------
  Future<int> getPendingSyncCount() async {
    final db = await database;
    final res = await db.rawQuery('SELECT COUNT(*) AS cnt FROM sync_queue');
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<List<SyncQueueEntry>> loadPendingSyncEntries() async {
    final db = await database;
    final rows = await db.query('sync_queue', orderBy: 'id ASC');
    return rows.map(SyncQueueEntry.fromDbMap).toList();
  }

  Future<void> removeSyncEntries(List<int> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.delete('sync_queue', where: 'id IN ($placeholders)', whereArgs: ids);
  }

  // ---------------------------------------------------------------------------
  // Reset / Restore Helpers
  // ---------------------------------------------------------------------------
  Future<void> resetProgressOnly({bool enqueueSync = true}) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      final seenScreens = await txn.query('screens', where: 'is_seen = 1', columns: ['id']);
      final directTheatres = await txn.query('theatres', where: 'seen_direct = 1', columns: ['id']);
      final activeLogs = await txn.query('movie_logs', where: 'is_deleted = 0', columns: ['id']);

      await txn.update('screens', {'is_seen': 0, 'updated_at': now}, where: 'is_seen = 1');
      await txn.update('theatres', {'seen_direct': 0, 'updated_at': now}, where: 'seen_direct = 1');
      await txn.update('movie_logs', {'is_deleted': 1, 'updated_at': now}, where: 'is_deleted = 0');

      if (enqueueSync) {
        for (final r in seenScreens) {
          await _enqueue(txn, 'screen', r['id'] as String, 'upsert', now);
        }
        for (final r in directTheatres) {
          await _enqueue(txn, 'theatre', r['id'] as String, 'upsert', now);
        }
        for (final r in activeLogs) {
          await _enqueue(txn, 'log', r['id'] as String, 'upsert', now);
        }
      }
    });
  }

  Future<void> restoreDefaultDirectory(String rawSeedJson) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('movie_logs');
      await txn.delete('screens');
      await txn.delete('theatres');
      await txn.delete('sync_queue');
    });
    await seedFromJsonList(rawSeedJson, enqueueSync: false);
  }

  /// Imports JSON backup (supports both v1 Bengaluru-only & v2 multi-city backups).
  Future<void> importWebCompatibleJson(String rawJson, {bool enqueueSync = true}) async {
    final Map<String, dynamic> data = jsonDecode(rawJson) as Map<String, dynamic>;
    final theatresList = (data['theatres'] as List<dynamic>? ?? []);
    final seenScreensMap = (data['seenScreens'] as Map<String, dynamic>? ?? {});
    final seenDirectMap = (data['seenTheatresDirect'] as Map<String, dynamic>? ?? {});
    final logsList = (data['logs'] as List<dynamic>? ?? []);
    final now = DateTime.now().millisecondsSinceEpoch;

    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('movie_logs');
      await txn.delete('screens');
      await txn.delete('theatres');
      await txn.delete('sync_queue');

      for (var i = 0; i < theatresList.length; i++) {
        final t = theatresList[i] as Map<String, dynamic>;
        final tId = t['id'] as String;
        final direct = seenDirectMap[tId] == true ? 1 : 0;

        await txn.insert('theatres', {
          'id': tId,
          'name': t['name'] as String,
          'area': t['area'] as String,
          'city': (t['city'] as String?) ?? 'Bengaluru',
          'place_type': (t['placeType'] as String?) ?? 'theatre',
          'category': t['category'] as String,
          'group_name': (t['group'] ?? t['groupName']) as String,
          'note': (t['note'] as String?) ?? '',
          'sort_order': i,
          'seen_direct': direct,
          'updated_at': now,
        });
        if (enqueueSync) await _enqueue(txn, 'theatre', tId, 'upsert', now);

        final screens = (t['screens'] as List<dynamic>? ?? []);
        for (var j = 0; j < screens.length; j++) {
          final s = screens[j] as Map<String, dynamic>;
          final sId = s['id'] as String;
          await txn.insert('screens', {
            'id': sId,
            'theatre_id': tId,
            'name': s['name'] as String,
            'format': (s['format'] as String?) ?? '',
            'is_seen': seenScreensMap[sId] == true ? 1 : 0,
            'sort_order': j,
            'updated_at': now,
          });
          if (enqueueSync) await _enqueue(txn, 'screen', sId, 'upsert', now);
        }
      }

      for (final item in logsList) {
        final l = item as Map<String, dynamic>;
        final lId = l['id'] as String;
        final ratingRaw = l['rating'];
        final rating = ratingRaw is int
            ? ratingRaw
            : (ratingRaw is String && ratingRaw.isNotEmpty ? int.tryParse(ratingRaw) : null);

        final amountRaw = l['amountSpent'] ?? l['amount_spent'];
        final amountSpent = amountRaw is num
            ? amountRaw.toDouble()
            : (amountRaw is String ? (double.tryParse(amountRaw.trim()) ?? 0.0) : 0.0);

        await txn.insert('movie_logs', {
          'id': lId,
          'theatre_id': l['theatreId'] as String,
          'screen_id': (l['screenId'] as String?) ?? '',
          'movie': l['movie'] as String,
          'purpose': (l['purpose'] as String?) ?? '',
          'watched_date': (l['date'] ?? l['watchedDate'] ?? '') as String,
          'amount_spent': amountSpent,
          'rating': rating,
          'note': (l['note'] as String?) ?? '',
          'created_at': (l['createdAt'] as int?) ?? now,
          'updated_at': now,
          'is_deleted': 0,
        });
        if (enqueueSync) await _enqueue(txn, 'log', lId, 'upsert', now);
      }
    });
  }

  Future<String> exportWebCompatibleJson() async {
    final theatres = await loadAllTheatres();
    final logs = await loadAllLogs(includeDeleted: false);

    final seenScreens = <String, bool>{};
    final seenDirect = <String, bool>{};

    for (final t in theatres) {
      if (t.seenDirect) seenDirect[t.id] = true;
      for (final s in t.screens) {
        if (s.isSeen) seenScreens[s.id] = true;
      }
    }

    final payload = {
      'version': 3,
      'app': 'flutter_beng',
      'exportedAt': DateTime.now().toIso8601String(),
      'theatres': theatres.map((t) => t.toWebJson()).toList(),
      'seenScreens': seenScreens,
      'seenTheatresDirect': seenDirect,
      'logs': logs.map((l) => l.toWebJson()).toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }
}
