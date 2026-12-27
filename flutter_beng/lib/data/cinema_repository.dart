import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/theatre.dart';
import 'cloud_sync_service.dart';
import 'local_database.dart';

/// Offline-first repository for `flutter beng`:
/// 1. Every read/write hits Local SQLite immediately (works with zero internet).
/// 2. Every write is queued in `sync_queue`.
/// 3. Whenever internet connectivity is available (and Firebase is configured),
///    it automatically pushes pending local changes and merges remote updates
///    permanently into Firebase Cloud Firestore.
class CinemaRepository {
  CinemaRepository({
    required this.localDb,
    required this.cloudSync,
    Connectivity? connectivity,
  }) : _connectivity = connectivity ?? Connectivity();

  static const String _lastSyncPrefKey = 'flutter_beng_last_sync_ms';

  final LocalDatabase localDb;
  final CloudSyncService cloudSync;
  final Connectivity _connectivity;

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _isSyncing = false;
  bool _isOnline = false;
  DateTime? _lastSyncedAt;

  final _syncController = StreamController<SyncState>.broadcast();
  Stream<SyncState> get syncStream => _syncController.stream;
  SyncState _currentSyncState = const SyncState();
  SyncState get currentSyncState => _currentSyncState;

  Future<void> initialize({String? seedJsonOverride}) async {
    await localDb.seedIfEmpty(rawJsonOverride: seedJsonOverride);

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastMs = prefs.getInt(_lastSyncPrefKey);
      if (lastMs != null) {
        _lastSyncedAt = DateTime.fromMillisecondsSinceEpoch(lastMs);
      }
    } catch (_) {
      // Safe fallback during headless unit tests
    }

    if (cloudSync.isConfigured) {
      await _checkConnectivityAndWatch();
    } else {
      await _emitSyncState(
        phase: SyncPhase.localOnly,
        message: 'Saved locally in SQLite · Connect Firebase for cloud sync',
      );
    }
  }

  Future<void> _checkConnectivityAndWatch() async {
    try {
      final initial = await _connectivity.checkConnectivity();
      _isOnline = _hasConnection(initial);
    } catch (_) {
      _isOnline = false;
    }

    if (_isOnline) {
      unawaited(syncNow());
    } else {
      await _emitIdleState();
    }

    _connSub?.cancel();
    _connSub = _connectivity.onConnectivityChanged.listen((results) {
      final onlineNow = _hasConnection(results);
      final cameOnline = !_isOnline && onlineNow;
      _isOnline = onlineNow;
      if (cameOnline) {
        // Internet just became available — flush local changes permanently to cloud!
        unawaited(syncNow());
      } else {
        unawaited(_emitIdleState());
      }
    });
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> _emitSyncState({
    required SyncPhase phase,
    required String message,
  }) async {
    final pending = await localDb.getPendingSyncCount();
    _currentSyncState = SyncState(
      phase: phase,
      cloudConfigured: cloudSync.isConfigured,
      isOnline: _isOnline,
      pendingCount: pending,
      lastSyncedAt: _lastSyncedAt,
      userEmail: cloudSync.userEmail,
      isAnonymous: cloudSync.isAnonymous,
      message: message,
    );
    if (!_syncController.isClosed) {
      _syncController.add(_currentSyncState);
    }
  }

  Future<void> _emitIdleState() async {
    final pending = await localDb.getPendingSyncCount();
    if (!cloudSync.isConfigured) {
      await _emitSyncState(
        phase: SyncPhase.localOnly,
        message: 'Saved locally in SQLite · Connect Firebase for cloud sync',
      );
    } else if (!_isOnline) {
      await _emitSyncState(
        phase: SyncPhase.offlinePending,
        message: pending > 0
            ? 'Offline · $pending change${pending == 1 ? '' : 's'} queued for cloud backup'
            : 'Offline · Saved locally in SQLite',
      );
    } else if (pending > 0) {
      await _emitSyncState(
        phase: SyncPhase.offlinePending,
        message: '$pending change${pending == 1 ? '' : 's'} waiting to sync',
      );
    } else {
      await _emitSyncState(
        phase: SyncPhase.synced,
        message: 'Backed up locally & in Firebase Cloud',
      );
    }
  }

  /// Flushes every queued local change to Firebase Firestore and merges any
  /// newer remote records back into SQLite (last-write-wins by `updatedAt`).
  Future<void> syncNow() async {
    if (!cloudSync.isConfigured) {
      await _emitIdleState();
      return;
    }
    if (_isSyncing) return;

    _isSyncing = true;
    await _emitSyncState(phase: SyncPhase.syncing, message: 'Syncing with Firebase Cloud...');

    try {
      await cloudSync.ensureSignedIn();

      // 1. Push pending local queue entries
      final entries = await localDb.loadPendingSyncEntries();
      final doneIds = <int>[];
      for (final entry in entries) {
        switch (entry.entity) {
          case 'theatre':
            final t = await localDb.getTheatreById(entry.entityId);
            if (t != null) await cloudSync.pushUpsertTheatre(t);
            doneIds.add(entry.id);
            break;
          case 'screen':
            if (entry.operation == 'delete') {
              await cloudSync.pushDeleteScreen(entry.entityId);
            } else {
              final s = await localDb.getScreenById(entry.entityId);
              if (s != null) await cloudSync.pushUpsertScreen(s);
            }
            doneIds.add(entry.id);
            break;
          case 'log':
            final l = await localDb.getLogById(entry.entityId);
            if (l != null) await cloudSync.pushUpsertLog(l);
            doneIds.add(entry.id);
            break;
        }
      }
      await localDb.removeSyncEntries(doneIds);

      // 2. Pull remote cloud state & merge newer records into SQLite
      final remote = await cloudSync.pullAll();
      await _mergeRemoteIntoLocal(remote);

      _lastSyncedAt = DateTime.now();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_lastSyncPrefKey, _lastSyncedAt!.millisecondsSinceEpoch);
      } catch (_) {}

      await _emitSyncState(
        phase: SyncPhase.synced,
        message: 'Backed up locally & in Firebase Cloud',
      );
    } catch (e) {
      await _emitSyncState(
        phase: SyncPhase.error,
        message: 'Cloud sync paused — local data is safe ($e)',
      );
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _mergeRemoteIntoLocal(CloudSnapshot remote) async {
    final localTheatres = await localDb.loadAllTheatres();
    final localTheatreMap = {for (final t in localTheatres) t.id: t};
    final localScreenMap = {
      for (final t in localTheatres)
        for (final s in t.screens) s.id: s,
    };

    for (final rt in remote.theatres) {
      final lt = localTheatreMap[rt.id];
      if (lt == null || rt.updatedAt > lt.updatedAt) {
        await localDb.upsertTheatre(rt, enqueueSync: false);
      }
    }

    for (final rs in remote.screens) {
      final ls = localScreenMap[rs.id];
      if (ls == null || rs.updatedAt > ls.updatedAt) {
        await localDb.upsertScreen(rs, enqueueSync: false);
      }
    }

    final localLogs = await localDb.loadAllLogs(includeDeleted: true);
    final localLogMap = {for (final l in localLogs) l.id: l};
    for (final rl in remote.logs) {
      final ll = localLogMap[rl.id];
      if (ll == null || rl.updatedAt > ll.updatedAt) {
        await localDb.upsertLog(rl, enqueueSync: false);
      }
    }
  }

  void _triggerAutoSync() {
    if (cloudSync.isConfigured && _isOnline) {
      unawaited(syncNow());
    } else {
      unawaited(_emitIdleState());
    }
  }

  // ---------------------------------------------------------------------------
  // Public Data Operations (always local-first)
  // ---------------------------------------------------------------------------
  Future<List<Theatre>> loadTheatres() => localDb.loadAllTheatres();
  Future<List<MovieLog>> loadLogs() => localDb.loadAllLogs(includeDeleted: false);

  Future<void> toggleTheatreSeen(Theatre theatre) async {
    if (theatre.screens.length == 1) {
      final s = theatre.screens.first;
      await localDb.setScreenSeen(s.id, !s.isSeen);
      if (theatre.seenDirect) {
        await localDb.setTheatreSeenDirect(theatre.id, false);
      }
    } else {
      if (theatre.isSeen) {
        await localDb.setTheatreSeenDirect(theatre.id, false);
        for (final s in theatre.screens) {
          if (s.isSeen) await localDb.setScreenSeen(s.id, false);
        }
      } else {
        await localDb.setTheatreSeenDirect(theatre.id, true);
      }
    }
    _triggerAutoSync();
  }

  Future<void> toggleScreenSeen(Theatre theatre, ScreenItem screen) async {
    final nextSeen = !screen.isSeen;
    await localDb.setScreenSeen(screen.id, nextSeen);
    if (nextSeen && theatre.seenDirect) {
      await localDb.setTheatreSeenDirect(theatre.id, false);
    }
    _triggerAutoSync();
  }

  Future<void> setAllScreensSeen(Theatre theatre, bool markSeen) async {
    await localDb.setTheatreSeenDirect(theatre.id, false);
    for (final s in theatre.screens) {
      if (s.isSeen != markSeen) {
        await localDb.setScreenSeen(s.id, markSeen);
      }
    }
    _triggerAutoSync();
  }

  Future<void> addTheatre(Theatre theatre) async {
    await localDb.upsertTheatre(theatre);
    _triggerAutoSync();
  }

  Future<void> upsertScreen(ScreenItem screen) async {
    await localDb.upsertScreen(screen);
    _triggerAutoSync();
  }

  Future<void> deleteScreen(String screenId) async {
    await localDb.deleteScreen(screenId);
    _triggerAutoSync();
  }

  Future<void> logMovieAndMarkSeen(MovieLog log) async {
    await localDb.upsertLog(log);
    if (log.screenId.isNotEmpty) {
      await localDb.setScreenSeen(log.screenId, true);
      await localDb.setTheatreSeenDirect(log.theatreId, false);
    } else {
      await localDb.setTheatreSeenDirect(log.theatreId, true);
    }
    _triggerAutoSync();
  }

  Future<void> deleteLog(String logId) async {
    await localDb.softDeleteLog(logId);
    _triggerAutoSync();
  }

  Future<void> resetProgressOnly() async {
    await localDb.resetProgressOnly();
    _triggerAutoSync();
  }

  Future<void> restoreDefaultDirectory(String rawSeedJson) async {
    await localDb.restoreDefaultDirectory(rawSeedJson);
    await _emitIdleState();
  }

  Future<void> signInWithEmail(String email, String password) async {
    await cloudSync.signInWithEmail(email, password);
    await syncNow();
  }

  Future<void> registerWithEmail(String email, String password) async {
    await cloudSync.registerWithEmail(email, password);
    await syncNow();
  }

  Future<void> signOut() async {
    await cloudSync.signOut();
    await _emitIdleState();
  }

  void dispose() {
    _connSub?.cancel();
    _syncController.close();
  }
}
