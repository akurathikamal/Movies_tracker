import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/backup_service.dart';
import '../data/cinema_repository.dart';
import '../data/local_database.dart';
import '../models/theatre.dart';

enum SortMode { directory, name, seenFirst, unseenFirst, mostScreens }

class CinemaController extends ChangeNotifier {
  CinemaController({
    required this.repository,
    required this.backupService,
  });

  static const String _themePrefKey = 'flutter_beng_theme_mode';

  final CinemaRepository repository;
  final BackupService backupService;

  StreamSubscription<SyncState>? _syncSub;

  bool isLoading = true;
  ThemeMode themeMode = ThemeMode.dark;
  SyncState syncState = const SyncState();

  List<Theatre> theatres = [];
  List<MovieLog> logs = [];

  // Directory filters
  String search = '';
  String selectedCity = 'all'; // 'all' or city name
  String selectedPlaceType = 'all'; // 'all' | 'theatre' | 'temple' | 'food' | 'beautiful'
  String status = 'all'; // 'all' | 'unseen' | 'seen' | 'completed'
  String group = 'all';
  SortMode sortMode = SortMode.directory;

  // Dashboard period filter (defaults to current year; null = All Time)
  int? dashboardYear = DateTime.now().year;

  // Diary filters
  String diarySearch = '';
  String diaryCity = 'all';
  String diaryPlaceType = 'all';

  final Set<String> expandedTheatreIds = {};

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedTheme = prefs.getString(_themePrefKey);
      if (savedTheme == 'light') themeMode = ThemeMode.light;
    } catch (_) {}

    _syncSub = repository.syncStream.listen((next) {
      syncState = next;
      notifyListeners();
    });

    await repository.initialize();
    syncState = repository.currentSyncState;
    await reload();
    isLoading = false;
    notifyListeners();
  }

  Future<void> reload() async {
    theatres = await repository.loadTheatres();
    logs = await repository.loadLogs();
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    themeMode = themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themePrefKey, themeMode == ThemeMode.dark ? 'dark' : 'light');
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Filters
  // ---------------------------------------------------------------------------
  void setSearch(String value) {
    search = value;
    notifyListeners();
  }

  void setCity(String value) {
    selectedCity = value;
    if (group != 'all') {
      final stillValid = theatres.any(
        (t) =>
            (selectedCity == 'all' || t.city == selectedCity) &&
            (selectedPlaceType == 'all' || t.placeType == selectedPlaceType) &&
            t.groupName == group,
      );
      if (!stillValid) group = 'all';
    }
    notifyListeners();
  }

  void setPlaceType(String value) {
    selectedPlaceType = value;
    if (group != 'all') {
      final stillValid = theatres.any(
        (t) =>
            (selectedCity == 'all' || t.city == selectedCity) &&
            (selectedPlaceType == 'all' || t.placeType == selectedPlaceType) &&
            t.groupName == group,
      );
      if (!stillValid) group = 'all';
    }
    notifyListeners();
  }

  void setStatus(String value) {
    status = value;
    notifyListeners();
  }

  void setGroup(String value) {
    group = value;
    notifyListeners();
  }

  void setSortMode(SortMode mode) {
    sortMode = mode;
    notifyListeners();
  }

  void setDiarySearch(String value) {
    diarySearch = value;
    notifyListeners();
  }

  void setDiaryCity(String value) {
    diaryCity = value;
    notifyListeners();
  }

  void setDiaryPlaceType(String value) {
    diaryPlaceType = value;
    notifyListeners();
  }

  void setDashboardYear(int? year) {
    dashboardYear = year;
    notifyListeners();
  }

  /// Formats rupee values cleanly (e.g., 450 -> "₹450", 12500.5 -> "₹12,500.50").
  static String formatInr(double amount) {
    final roundedWhole = amount == amount.roundToDouble();
    final digits = roundedWhole ? amount.round().toString() : amount.toStringAsFixed(2);
    final parts = digits.split('.');
    final intPart = parts[0];
    final neg = intPart.startsWith('-');
    final raw = neg ? intPart.substring(1) : intPart;

    // Indian grouping (e.g., 1,23,456)
    String formatted;
    if (raw.length <= 3) {
      formatted = raw;
    } else {
      final last3 = raw.substring(raw.length - 3);
      var rest = raw.substring(0, raw.length - 3);
      final chunks = <String>[];
      while (rest.length > 2) {
        chunks.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) chunks.insert(0, rest);
      formatted = '${chunks.join(',')},$last3';
    }
    if (neg) formatted = '-$formatted';
    if (parts.length > 1) return '₹$formatted.${parts[1]}';
    return '₹$formatted';
  }

  void resetFilters() {
    search = '';
    selectedCity = 'all';
    selectedPlaceType = 'all';
    status = 'all';
    group = 'all';
    sortMode = SortMode.directory;
    notifyListeners();
  }

  void toggleExpanded(String theatreId) {
    if (!expandedTheatreIds.remove(theatreId)) {
      expandedTheatreIds.add(theatreId);
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Queries & Stats
  // ---------------------------------------------------------------------------
  List<String> get availableCities {
    final ordered = <String>[...kCities];
    for (final t in theatres) {
      if (!ordered.contains(t.city)) ordered.add(t.city);
    }
    return ordered.where((c) => theatres.any((t) => t.city == c)).toList();
  }

  /// Current year plus every distinct year present in saved visit logs (newest first).
  List<int> get availableLogYears {
    final years = <int>{DateTime.now().year};
    for (final l in logs) {
      final y = l.year;
      if (y != null && y >= 1990 && y <= 2100) years.add(y);
    }
    final list = years.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  DashboardStats get dashboardStats {
    var totalSpent = 0.0;
    var movieSpent = 0.0;
    var otherSpent = 0.0;
    var moviesCount = 0;
    var visitsCount = 0;
    final uniqueTheatres = <String>{};
    final uniquePlaces = <String>{};

    for (final l in logs) {
      if (dashboardYear != null && l.year != dashboardYear) continue;
      visitsCount++;
      uniquePlaces.add(l.theatreId);
      totalSpent += l.amountSpent;

      final t = theatreById(l.theatreId);
      if (t == null || t.isTheatre) {
        moviesCount++;
        movieSpent += l.amountSpent;
        uniqueTheatres.add(l.theatreId);
      } else {
        otherSpent += l.amountSpent;
      }
    }

    return DashboardStats(
      selectedYear: dashboardYear,
      totalSpent: totalSpent,
      movieSpent: movieSpent,
      otherSpent: otherSpent,
      moviesCount: moviesCount,
      visitsCount: visitsCount,
      uniqueTheatresInPeriod: uniqueTheatres.length,
      uniquePlacesInPeriod: uniquePlaces.length,
    );
  }

  OverallStats get stats {
    var seenPlaces = 0;
    var totalScreens = 0;
    var seenScreens = 0;
    var theatresSeen = 0;
    var theatresTotal = 0;
    var templesSeen = 0;
    var templesTotal = 0;
    var foodSeen = 0;
    var foodTotal = 0;
    var beautifulSeen = 0;
    var beautifulTotal = 0;

    for (final t in theatres) {
      if (t.isSeen) seenPlaces++;
      if (t.isTheatre) {
        theatresTotal++;
        if (t.isSeen) theatresSeen++;
        totalScreens += t.screens.length;
        seenScreens += t.seenScreensCount;
      } else if (t.placeType == 'temple') {
        templesTotal++;
        if (t.isSeen) templesSeen++;
      } else if (t.placeType == 'food') {
        foodTotal++;
        if (t.isSeen) foodSeen++;
      } else if (t.placeType == 'beautiful') {
        beautifulTotal++;
        if (t.isSeen) beautifulSeen++;
      }
    }

    var totalSpentAll = 0.0;
    var movieSpentAll = 0.0;
    var otherSpentAll = 0.0;
    var moviesAll = 0;
    final uniqueTheatresAll = <String>{};

    for (final l in logs) {
      totalSpentAll += l.amountSpent;
      final t = theatreById(l.theatreId);
      if (t == null || t.isTheatre) {
        moviesAll++;
        movieSpentAll += l.amountSpent;
        uniqueTheatresAll.add(l.theatreId);
      } else {
        otherSpentAll += l.amountSpent;
      }
    }

    return OverallStats(
      placesSeen: seenPlaces,
      placesTotal: theatres.length,
      screensSeen: seenScreens,
      screensTotal: totalScreens,
      theatresSeen: theatresSeen,
      theatresTotal: theatresTotal,
      templesSeen: templesSeen,
      templesTotal: templesTotal,
      foodSeen: foodSeen,
      foodTotal: foodTotal,
      beautifulSeen: beautifulSeen,
      beautifulTotal: beautifulTotal,
      visitsLogged: logs.length,
      totalSpentAllTime: totalSpentAll,
      movieSpentAllTime: movieSpentAll,
      otherSpentAllTime: otherSpentAll,
      moviesLoggedAllTime: moviesAll,
      uniqueTheatresLoggedAllTime: uniqueTheatresAll.length,
    );
  }

  List<String> get availableGroups {
    final set = <String>{};
    for (final t in theatres) {
      if (selectedCity != 'all' && t.city != selectedCity) continue;
      if (selectedPlaceType != 'all' && t.placeType != selectedPlaceType) continue;
      set.add(t.groupName);
    }
    return set.toList();
  }

  List<Theatre> get filteredTheatres {
    final q = search.trim().toLowerCase();

    final list = theatres.where((t) {
      if (selectedCity != 'all' && t.city != selectedCity) return false;
      if (selectedPlaceType != 'all' && t.placeType != selectedPlaceType) return false;
      if (group != 'all' && t.groupName != group) return false;

      if (status == 'seen' && !t.isSeen) return false;
      if (status == 'unseen' && t.isSeen) return false;
      if (status == 'completed' && !t.isCompleted) return false;

      if (q.isNotEmpty) {
        final screenText = t.screens.map((s) => '${s.name} ${s.format}').join(' ');
        final logText = logs
            .where((l) => l.theatreId == t.id)
            .map((l) => '${l.movie} ${l.purpose} ${l.note}')
            .join(' ');
        final haystack =
            '${t.name} ${t.area} ${t.city} ${t.placeTypeLabel} ${t.groupName} ${t.note} $screenText $logText'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();

    switch (sortMode) {
      case SortMode.directory:
        list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        break;
      case SortMode.name:
        list.sort((a, b) => a.name.compareTo(b.name));
        break;
      case SortMode.seenFirst:
        list.sort((a, b) {
          final cmp = (b.isSeen ? 1 : 0).compareTo(a.isSeen ? 1 : 0);
          return cmp != 0 ? cmp : a.name.compareTo(b.name);
        });
        break;
      case SortMode.unseenFirst:
        list.sort((a, b) {
          final cmp = (a.isSeen ? 1 : 0).compareTo(b.isSeen ? 1 : 0);
          return cmp != 0 ? cmp : a.name.compareTo(b.name);
        });
        break;
      case SortMode.mostScreens:
        list.sort((a, b) {
          final cmp = b.screens.length.compareTo(a.screens.length);
          return cmp != 0 ? cmp : a.name.compareTo(b.name);
        });
        break;
    }

    return list;
  }

  Theatre? theatreById(String id) {
    for (final t in theatres) {
      if (t.id == id) return t;
    }
    return null;
  }

  ScreenItem? screenById(Theatre? t, String screenId) {
    if (t == null) return null;
    for (final s in t.screens) {
      if (s.id == screenId) return s;
    }
    return null;
  }

  List<MovieLog> get filteredLogs {
    final q = diarySearch.trim().toLowerCase();
    return logs.where((l) {
      final t = theatreById(l.theatreId);
      if (diaryCity != 'all' && (t == null || t.city != diaryCity)) return false;
      if (diaryPlaceType != 'all' && (t == null || t.placeType != diaryPlaceType)) return false;
      if (q.isEmpty) return true;
      final s = screenById(t, l.screenId);
      final hay = '${l.movie} ${l.purpose} ${l.note} ${t?.name ?? ''} ${t?.area ?? ''} ${t?.city ?? ''} ${s?.name ?? ''}'
          .toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  MovieLog? latestLogForTheatre(String theatreId) {
    final matches = logs.where((l) => l.theatreId == theatreId).toList();
    if (matches.isEmpty) return null;
    matches.sort((a, b) {
      final d = b.watchedDate.compareTo(a.watchedDate);
      return d != 0 ? d : b.createdAt.compareTo(a.createdAt);
    });
    return matches.first;
  }

  MovieLog? latestLogForScreen(String screenId) {
    final matches = logs.where((l) => l.screenId == screenId).toList();
    if (matches.isEmpty) return null;
    matches.sort((a, b) {
      final d = b.watchedDate.compareTo(a.watchedDate);
      return d != 0 ? d : b.createdAt.compareTo(a.createdAt);
    });
    return matches.first;
  }

  List<MovieLog> logsForScreen(String theatreId, String screenId) {
    return logs
        .where((l) => l.theatreId == theatreId && (screenId.isEmpty || l.screenId == screenId))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Mutations (all write locally to SQLite first, then auto-sync if online)
  // ---------------------------------------------------------------------------
  Future<void> toggleTheatreSeen(Theatre theatre) async {
    await repository.toggleTheatreSeen(theatre);
    if (theatre.isMultiScreen && !theatre.isSeen) {
      expandedTheatreIds.add(theatre.id);
    }
    await reload();
  }

  Future<void> toggleScreenSeen(Theatre theatre, ScreenItem screen) async {
    await repository.toggleScreenSeen(theatre, screen);
    await reload();
  }

  Future<void> setAllScreensSeen(Theatre theatre, bool markSeen) async {
    await repository.setAllScreensSeen(theatre, markSeen);
    await reload();
  }

  Future<void> addPlace({
    required String name,
    required String area,
    required String city,
    required String placeType,
    required String groupName,
    int screenCount = 1,
    String note = '',
  }) async {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    final id =
        '${city.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}-$placeType-${slug.isEmpty ? 'place' : slug}-${DateTime.now().millisecondsSinceEpoch % 100000}';
    final now = DateTime.now().millisecondsSinceEpoch;
    final count = placeType == 'theatre' ? screenCount.clamp(1, 30) : 1;

    final screens = List<ScreenItem>.generate(
      count,
      (i) => ScreenItem(
        id: placeType == 'theatre' ? '$id-s${i + 1}' : '$id-v1',
        theatreId: id,
        name: placeType == 'theatre'
            ? (count == 1 ? 'Main Screen' : 'Screen ${i + 1}')
            : 'Visit',
        format: placeType == 'theatre' && count == 1 ? 'Single Screen' : '',
        sortOrder: i,
        updatedAt: now,
      ),
    );

    final category = placeType == 'theatre'
        ? (count >= 3 ? 'multiplex' : 'single')
        : placeType;

    final entry = Theatre(
      id: id,
      name: name,
      area: area,
      city: city,
      placeType: placeType,
      category: category,
      groupName: groupName,
      note: note,
      sortOrder: theatres.length,
      updatedAt: now,
      screens: screens,
    );

    await repository.addTheatre(entry);
    if (placeType == 'theatre' && count > 1) expandedTheatreIds.add(id);
    await reload();
  }

  Future<void> addScreen(Theatre theatre, String name, String format) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final screen = ScreenItem(
      id: '${theatre.id}-s-$now',
      theatreId: theatre.id,
      name: name,
      format: format,
      sortOrder: theatre.screens.length,
      updatedAt: now,
    );
    await repository.upsertScreen(screen);
    expandedTheatreIds.add(theatre.id);
    await reload();
  }

  Future<void> updateScreen(ScreenItem screen, {String? name, String? format}) async {
    await repository.upsertScreen(
      screen.copyWith(
        name: name ?? screen.name,
        format: format ?? screen.format,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await reload();
  }

  Future<void> deleteScreen(String screenId) async {
    await repository.deleteScreen(screenId);
    await reload();
  }

  Future<void> logVisit({
    required String theatreId,
    required String screenId,
    required String movie,
    String purpose = '',
    required String watchedDate,
    double amountSpent = 0.0,
    int? rating,
    String note = '',
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final log = MovieLog(
      id: 'log-$now',
      theatreId: theatreId,
      screenId: screenId,
      movie: movie,
      purpose: purpose,
      watchedDate: watchedDate,
      amountSpent: amountSpent,
      rating: rating,
      note: note,
      createdAt: now,
      updatedAt: now,
    );
    await repository.logMovieAndMarkSeen(log);
    await reload();
  }

  Future<void> deleteLog(String logId) async {
    await repository.deleteLog(logId);
    await reload();
  }

  Future<void> syncNow() async {
    await repository.syncNow();
    await reload();
  }

  Future<void> exportBackup() => backupService.exportAndShareBackup();

  Future<bool> importBackup() async {
    final imported = await backupService.pickAndImportBackup();
    if (imported) {
      await reload();
      unawaited(repository.syncNow());
    }
    return imported;
  }

  Future<void> resetProgressOnly() async {
    await repository.resetProgressOnly();
    await reload();
  }

  Future<void> restoreDefaultDirectory() async {
    final raw = await rootBundle.loadString(LocalDatabase.seedAssetPath);
    await repository.restoreDefaultDirectory(raw);
    expandedTheatreIds.clear();
    await reload();
  }

  Future<void> signInWithEmail(String email, String password) async {
    await repository.signInWithEmail(email, password);
    await reload();
  }

  Future<void> registerWithEmail(String email, String password) async {
    await repository.registerWithEmail(email, password);
    await reload();
  }

  Future<void> signOut() async {
    await repository.signOut();
    notifyListeners();
  }

  @override
  void dispose() {
    _syncSub?.cancel();
    repository.dispose();
    super.dispose();
  }
}
