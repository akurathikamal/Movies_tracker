import 'dart:io';

import 'package:flutter_beng/data/backup_service.dart';
import 'package:flutter_beng/data/cinema_repository.dart';
import 'package:flutter_beng/data/cloud_sync_service.dart';
import 'package:flutter_beng/data/local_database.dart';
import 'package:flutter_beng/models/theatre.dart';
import 'package:flutter_beng/state/cinema_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  Future<({LocalDatabase db, CinemaRepository repo, String seedJson})> createEnv() async {
    final seedJson = await File('assets/data/india_places.json').readAsString();
    final db = LocalDatabase.forTest(databaseFactoryFfi);
    final repo = CinemaRepository(
      localDb: db,
      cloudSync: UnconfiguredCloudSyncService(),
    );
    await repo.initialize(seedJsonOverride: seedJson);
    return (db: db, repo: repo, seedJson: seedJson);
  }

  test('seeds 324 places across 10 cities and preserves all 91 Bengaluru theatres / 266 screens', () async {
    final env = await createEnv();
    final places = await env.repo.loadTheatres();

    final ids = places.map((t) => t.id).toSet();
    final cities = places.map((t) => t.city).toSet();
    final types = places.map((t) => t.placeType).toSet();
    final bengTheatres = places.where((t) => t.city == 'Bengaluru' && t.isTheatre).toList();
    final bengScreens = bengTheatres.expand((t) => t.screens).length;

    expect(places.length, 324);
    expect(ids.length, 324);
    expect(cities.length, 10);
    expect(types, {'theatre', 'temple', 'food', 'beautiful'});
    expect(bengTheatres.length, 91);
    expect(bengScreens, 266);

    await env.db.close();
  });

  test('ticking a Bengaluru single-screen theatre persists locally and queues for cloud sync', () async {
    final env = await createEnv();
    final places = await env.repo.loadTheatres();
    final urvashi = places.firstWhere((t) => t.id == 'urvashi-lalbagh');

    await env.repo.toggleTheatreSeen(urvashi);

    final after = (await env.repo.loadTheatres()).firstWhere((t) => t.id == 'urvashi-lalbagh');
    expect(after.isSeen, isTrue);
    expect(after.seenScreensCount, 1);
    expect(await env.db.getPendingSyncCount(), greaterThan(0));

    await env.db.close();
  });

  test('logging a Hyderabad temple visit records purpose, date, rating and survives JSON round-trip', () async {
    final env = await createEnv();
    final places = await env.repo.loadTheatres();
    final birla = places.firstWhere((t) => t.city == 'Hyderabad' && t.placeType == 'temple' && t.name == 'Birla Mandir');

    await env.repo.logMovieAndMarkSeen(
      MovieLog(
        id: 'visit-test-1',
        theatreId: birla.id,
        screenId: birla.screens.first.id,
        movie: 'Evening Darshan',
        purpose: 'Evening Darshan',
        watchedDate: '2026-12-24',
        amountSpent: 220.5,
        rating: 5,
        note: 'Amazing view of Hussain Sagar with family',
        createdAt: 1000,
        updatedAt: 1000,
      ),
    );

    final exportedJson = await env.db.exportWebCompatibleJson();
    await env.db.restoreDefaultDirectory(env.seedJson);
    expect((await env.repo.loadLogs()).length, 0);

    await env.db.importWebCompatibleJson(exportedJson);
    final logsAfter = await env.repo.loadLogs();
    final birlaAfter = (await env.repo.loadTheatres()).firstWhere((t) => t.id == birla.id);

    expect(logsAfter.length, 1);
    expect(logsAfter.first.displayReason, 'Evening Darshan');
    expect(logsAfter.first.watchedDate, '2026-12-24');
    expect(logsAfter.first.amountSpent, 220.5);
    expect(logsAfter.first.rating, 5);
    expect(birlaAfter.isSeen, isTrue);
    expect(birlaAfter.city, 'Hyderabad');
    expect(birlaAfter.placeType, 'temple');

    await env.db.close();
  });

  test('lossless SQLite v2 -> v3 migration preserves existing ticks and logs', () async {
    final tempDir = await Directory.systemTemp.createTemp('flutter_beng_mig_');
    final dbPath = p.join(tempDir.path, 'legacy_v2.db');

    // Create a v2 database WITHOUT amount_spent column
    final v2Db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, _) async {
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
              updated_at INTEGER NOT NULL DEFAULT 0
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

          await db.insert('theatres', {
            'id': 'urvashi-lalbagh',
            'name': 'Urvashi Theatre',
            'area': 'Lalbagh Road',
            'city': 'Bengaluru',
            'place_type': 'theatre',
            'category': 'single',
            'group_name': 'South Bengaluru',
            'note': '',
            'sort_order': 0,
            'seen_direct': 0,
            'updated_at': 100,
          });
          await db.insert('screens', {
            'id': 'urvashi-lalbagh-s1',
            'theatre_id': 'urvashi-lalbagh',
            'name': 'Main Screen',
            'format': '4K Dolby Atmos',
            'is_seen': 1,
            'sort_order': 0,
            'updated_at': 100,
          });
          await db.insert('movie_logs', {
            'id': 'old-log-1',
            'theatre_id': 'urvashi-lalbagh',
            'screen_id': 'urvashi-lalbagh-s1',
            'movie': 'Kantara',
            'purpose': '',
            'watched_date': '2025-10-12',
            'rating': 5,
            'note': 'Housefull show!',
            'created_at': 100,
            'updated_at': 100,
            'is_deleted': 0,
          });
        },
      ),
    );
    await v2Db.close();

    // Reopen with v3 LocalDatabase
    final v3Db = LocalDatabase.forTest(databaseFactoryFfi, path: dbPath);
    final seedJson = await File('assets/data/india_places.json').readAsString();
    await v3Db.seedIfEmpty(rawJsonOverride: seedJson);

    final places = await v3Db.loadAllTheatres();
    final urvashi = places.firstWhere((t) => t.id == 'urvashi-lalbagh');
    final logs = await v3Db.loadAllLogs();

    expect(places.length, 324); // New places seeded safely
    expect(urvashi.isSeen, isTrue); // Existing tick kept!
    expect(logs.length, 1); // Existing log kept!
    expect(logs.first.movie, 'Kantara');
    expect(logs.first.amountSpent, 0.0); // Defaulted cleanly

    await v3Db.close();
    await tempDir.delete(recursive: true);
  });

  test('dashboard calculates yearly spent, movies count, unique theatres and INR formatting', () async {
    final env = await createEnv();
    final ctrl = CinemaController(
      repository: env.repo,
      backupService: BackupService(env.db),
    );
    ctrl.theatres = await env.repo.loadTheatres();

    final urvashi = ctrl.theatreById('urvashi-lalbagh')!;
    final pvr = ctrl.theatreById('pvr-nexus-koramangala')!;
    final temple = ctrl.theatres.firstWhere((t) => t.placeType == 'temple');

    await ctrl.logVisit(
      theatreId: urvashi.id,
      screenId: urvashi.screens.first.id,
      movie: 'Movie A',
      watchedDate: '2026-03-10',
      amountSpent: 300,
    );
    await ctrl.logVisit(
      theatreId: urvashi.id, // Same theatre repeated in 2026
      screenId: urvashi.screens.first.id,
      movie: 'Movie B',
      watchedDate: '2026-08-14',
      amountSpent: 500,
    );
    await ctrl.logVisit(
      theatreId: pvr.id,
      screenId: pvr.screens.first.id,
      movie: 'Movie C',
      watchedDate: '2025-11-01',
      amountSpent: 700,
    );
    await ctrl.logVisit(
      theatreId: temple.id,
      screenId: temple.screens.first.id,
      movie: 'Darshan',
      purpose: 'Darshan',
      watchedDate: '2026-05-01',
      amountSpent: 150,
    );

    ctrl.setDashboardYear(2026);
    final d2026 = ctrl.dashboardStats;
    expect(d2026.moviesCount, 2);
    expect(d2026.uniqueTheatresInPeriod, 1); // Urvashi counted once
    expect(d2026.movieSpent, 800);
    expect(d2026.otherSpent, 150);
    expect(d2026.totalSpent, 950);
    expect(d2026.avgMovieCost, 400);

    ctrl.setDashboardYear(null); // All Time
    final all = ctrl.dashboardStats;
    expect(all.moviesCount, 3);
    expect(all.uniqueTheatresInPeriod, 2);
    expect(all.totalSpent, 1650);

    expect(CinemaController.formatInr(450), '₹450');
    expect(CinemaController.formatInr(12500), '₹12,500');
    expect(CinemaController.formatInr(123456), '₹1,23,456');

    await env.db.close();
  });

  test('ticking individual multiplex screens updates partial/complete counts accurately', () async {
    final env = await createEnv();
    final superplex = (await env.repo.loadTheatres())
        .firstWhere((t) => t.id == 'pvr-superplex-forum-kanakapura');

    expect(superplex.screens.length, 12);
    await env.repo.toggleScreenSeen(superplex, superplex.screens[0]);
    await env.repo.toggleScreenSeen(superplex, superplex.screens[1]);

    final partial = (await env.repo.loadTheatres()).firstWhere((t) => t.id == superplex.id);
    expect(partial.isPartial, isTrue);
    expect(partial.seenScreensCount, 2);

    await env.repo.setAllScreensSeen(partial, true);
    final completed = (await env.repo.loadTheatres()).firstWhere((t) => t.id == superplex.id);
    expect(completed.isCompleted, isTrue);
    expect(completed.seenScreensCount, 12);

    await env.db.close();
  });
}
