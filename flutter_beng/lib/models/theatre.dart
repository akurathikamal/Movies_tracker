import 'package:flutter/foundation.dart';

const List<String> kCities = [
  'Bengaluru',
  'Hyderabad',
  'Chennai',
  'Mumbai',
  'Delhi NCR',
  'Kolkata',
  'Pune',
  'Kochi',
  'Ahmedabad',
  'Jaipur',
];

const List<String> kPlaceTypes = [
  'theatre',
  'temple',
  'food',
  'beautiful',
];

const Map<String, String> kPlaceTypeLabels = {
  'theatre': 'Theatres',
  'temple': 'Temples',
  'food': 'Food Places',
  'beautiful': 'Beautiful Places',
};

const Map<String, String> kPlaceTypeIcons = {
  'theatre': '🎬',
  'temple': '🛕',
  'food': '🍽',
  'beautiful': '🌄',
};

const Map<String, String> kPurposeHints = {
  'theatre': 'Movie Title (e.g., Kantara, Interstellar)',
  'temple': 'For What? (e.g., Morning Darshan, Festival Pooja)',
  'food': 'What Did You Eat / Occasion? (e.g., Masala Dosa, Biryani)',
  'beautiful': 'For What? (e.g., Sunset Walk, Weekend Trip, Photos)',
};

const Map<String, List<String>> kPurposeSuggestions = {
  'theatre': ['First Day First Show', 'IMAX Experience', 'Family Outing', 'Friends Hangout'],
  'temple': ['Darshan', 'Festival Pooja', 'Family Visit', 'Peace & Prayers', 'Prasadam'],
  'food': ['Breakfast', 'Lunch', 'Dinner', 'Coffee / Chai', 'Family Treat', 'Friends Meetup'],
  'beautiful': ['Sunset View', 'Sunrise Trip', 'Weekend Walk', 'Photography', 'Family Outing'],
};

const List<String> kSingleGroups = [
  'Central Bengaluru',
  'South Bengaluru',
  'West Bengaluru',
  'North Bengaluru',
  'East Bengaluru',
];

const List<String> kMultiplexGroups = [
  'PVR & INOX',
  'Cinépolis',
  'Other Multiplexes',
];

const Map<String, List<String>> kDefaultGroupsByType = {
  'temple': ['Heritage & Sacred'],
  'food': ['Iconic Tiffin & Classics', 'Meals, Biryani & Cafes', 'Street Food & Markets'],
  'beautiful': ['Monuments & Heritage', 'Lakes, Parks & Nature', 'Beaches & Coast', 'Day Trips'],
};

final RegExp kSpecialFormatRegex = RegExp(
  r'(imax|4dx|mx4d|screenx|ice|dolby cinema|onyx|p\[xl\]|bigpix|macro xe|gold class|luxe|insignia|vip|pcx|epiq)',
  caseSensitive: false,
);

@immutable
class ScreenItem {
  const ScreenItem({
    required this.id,
    required this.theatreId,
    required this.name,
    this.format = '',
    this.isSeen = false,
    this.sortOrder = 0,
    this.updatedAt = 0,
  });

  final String id;
  final String theatreId;
  final String name;
  final String format;
  final bool isSeen;
  final int sortOrder;
  final int updatedAt;

  bool get isSpecialFormat => format.isNotEmpty && kSpecialFormatRegex.hasMatch(format);

  ScreenItem copyWith({
    String? id,
    String? theatreId,
    String? name,
    String? format,
    bool? isSeen,
    int? sortOrder,
    int? updatedAt,
  }) {
    return ScreenItem(
      id: id ?? this.id,
      theatreId: theatreId ?? this.theatreId,
      name: name ?? this.name,
      format: format ?? this.format,
      isSeen: isSeen ?? this.isSeen,
      sortOrder: sortOrder ?? this.sortOrder,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'theatre_id': theatreId,
      'name': name,
      'format': format,
      'is_seen': isSeen ? 1 : 0,
      'sort_order': sortOrder,
      'updated_at': updatedAt,
    };
  }

  Map<String, dynamic> toCloudMap() {
    return {
      'id': id,
      'theatreId': theatreId,
      'name': name,
      'format': format,
      'isSeen': isSeen,
      'sortOrder': sortOrder,
      'updatedAt': updatedAt,
    };
  }

  Map<String, dynamic> toWebJson() {
    return {
      'id': id,
      'name': name,
      'format': format,
    };
  }

  factory ScreenItem.fromDbMap(Map<String, dynamic> map) {
    return ScreenItem(
      id: map['id'] as String,
      theatreId: map['theatre_id'] as String,
      name: map['name'] as String,
      format: (map['format'] as String?) ?? '',
      isSeen: (map['is_seen'] as int? ?? 0) == 1,
      sortOrder: (map['sort_order'] as int?) ?? 0,
      updatedAt: (map['updated_at'] as int?) ?? 0,
    );
  }

  factory ScreenItem.fromCloudMap(Map<String, dynamic> map) {
    return ScreenItem(
      id: map['id'] as String,
      theatreId: map['theatreId'] as String,
      name: map['name'] as String,
      format: (map['format'] as String?) ?? '',
      isSeen: (map['isSeen'] as bool?) ?? false,
      sortOrder: (map['sortOrder'] as int?) ?? 0,
      updatedAt: (map['updatedAt'] as int?) ?? 0,
    );
  }
}

/// Unified model for Theatres, Temples, Food Places, and Beautiful Places
/// across major Indian metropolitan cities.
@immutable
class Theatre {
  const Theatre({
    required this.id,
    required this.name,
    required this.area,
    this.city = 'Bengaluru',
    this.placeType = 'theatre',
    required this.category,
    required this.groupName,
    this.note = '',
    this.sortOrder = 0,
    this.seenDirect = false,
    this.updatedAt = 0,
    this.screens = const [],
  });

  final String id;
  final String name;
  final String area;
  final String city;
  /// 'theatre' | 'temple' | 'food' | 'beautiful'
  final String placeType;
  /// For theatres: 'single' | 'multiplex'. For others: same as placeType.
  final String category;
  final String groupName;
  final String note;
  final int sortOrder;
  /// True when a user ticked a multi-screen theatre without selecting an exact screen yet.
  final bool seenDirect;
  final int updatedAt;
  final List<ScreenItem> screens;

  bool get isTheatre => placeType == 'theatre';

  bool get isMultiScreen => isTheatre && screens.length > 1;

  int get seenScreensCount => screens.where((s) => s.isSeen).length;

  bool get isSeen => seenScreensCount > 0 || seenDirect;

  bool get isCompleted => screens.isNotEmpty && seenScreensCount == screens.length;

  bool get isPartial => isMultiScreen && seenScreensCount > 0 && seenScreensCount < screens.length;

  String get placeTypeLabel => kPlaceTypeLabels[placeType] ?? placeType;

  String get placeTypeEmoji => kPlaceTypeIcons[placeType] ?? '📍';

  List<String> get specialFormatHighlights {
    if (!isTheatre) return const [];
    final seen = <String>[];
    for (final s in screens) {
      if (s.isSpecialFormat && !seen.contains(s.format)) {
        seen.add(s.format);
        if (seen.length == 3) break;
      }
    }
    return seen;
  }

  Theatre copyWith({
    String? id,
    String? name,
    String? area,
    String? city,
    String? placeType,
    String? category,
    String? groupName,
    String? note,
    int? sortOrder,
    bool? seenDirect,
    int? updatedAt,
    List<ScreenItem>? screens,
  }) {
    return Theatre(
      id: id ?? this.id,
      name: name ?? this.name,
      area: area ?? this.area,
      city: city ?? this.city,
      placeType: placeType ?? this.placeType,
      category: category ?? this.category,
      groupName: groupName ?? this.groupName,
      note: note ?? this.note,
      sortOrder: sortOrder ?? this.sortOrder,
      seenDirect: seenDirect ?? this.seenDirect,
      updatedAt: updatedAt ?? this.updatedAt,
      screens: screens ?? this.screens,
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'name': name,
      'area': area,
      'city': city,
      'place_type': placeType,
      'category': category,
      'group_name': groupName,
      'note': note,
      'sort_order': sortOrder,
      'seen_direct': seenDirect ? 1 : 0,
      'updated_at': updatedAt,
    };
  }

  Map<String, dynamic> toCloudMap() {
    return {
      'id': id,
      'name': name,
      'area': area,
      'city': city,
      'placeType': placeType,
      'category': category,
      'groupName': groupName,
      'note': note,
      'sortOrder': sortOrder,
      'seenDirect': seenDirect,
      'updatedAt': updatedAt,
    };
  }

  Map<String, dynamic> toWebJson() {
    return {
      'id': id,
      'name': name,
      'area': area,
      'city': city,
      'placeType': placeType,
      'category': category,
      'group': groupName,
      'note': note,
      'screens': screens.map((s) => s.toWebJson()).toList(),
    };
  }

  factory Theatre.fromDbMap(Map<String, dynamic> map, List<ScreenItem> screens) {
    return Theatre(
      id: map['id'] as String,
      name: map['name'] as String,
      area: map['area'] as String,
      city: (map['city'] as String?) ?? 'Bengaluru',
      placeType: (map['place_type'] as String?) ?? 'theatre',
      category: map['category'] as String,
      groupName: map['group_name'] as String,
      note: (map['note'] as String?) ?? '',
      sortOrder: (map['sort_order'] as int?) ?? 0,
      seenDirect: (map['seen_direct'] as int? ?? 0) == 1,
      updatedAt: (map['updated_at'] as int?) ?? 0,
      screens: screens,
    );
  }

  factory Theatre.fromCloudMap(Map<String, dynamic> map) {
    return Theatre(
      id: map['id'] as String,
      name: map['name'] as String,
      area: map['area'] as String,
      city: (map['city'] as String?) ?? 'Bengaluru',
      placeType: (map['placeType'] as String?) ?? 'theatre',
      category: map['category'] as String,
      groupName: map['groupName'] as String,
      note: (map['note'] as String?) ?? '',
      sortOrder: (map['sortOrder'] as int?) ?? 0,
      seenDirect: (map['seenDirect'] as bool?) ?? false,
      updatedAt: (map['updatedAt'] as int?) ?? 0,
    );
  }
}

/// Visit log entry — stores movie watched (for theatres) or "for what / purpose"
/// (for temples, food places, and beautiful places), date, amount spent (₹),
/// rating, and notes.
@immutable
class MovieLog {
  const MovieLog({
    required this.id,
    required this.theatreId,
    this.screenId = '',
    required this.movie,
    this.purpose = '',
    this.watchedDate = '',
    this.amountSpent = 0.0,
    this.rating,
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
  });

  final String id;
  final String theatreId;
  final String screenId;
  /// Primary title (Movie title for theatres, or "for what" / reason for other places)
  final String movie;
  /// Optional explicit purpose/occasion label (e.g., Darshan, Breakfast, Sunset Walk)
  final String purpose;
  final String watchedDate;
  /// Money spent during this movie/visit in Indian Rupees (₹).
  final double amountSpent;
  final int? rating;
  final String note;
  final int createdAt;
  final int updatedAt;
  final bool isDeleted;

  String get displayReason => purpose.isNotEmpty ? purpose : movie;

  int? get year {
    if (watchedDate.length >= 4) {
      return int.tryParse(watchedDate.substring(0, 4));
    }
    return null;
  }

  static double _parseAmount(dynamic raw) {
    if (raw == null) return 0.0;
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim()) ?? 0.0;
    return 0.0;
  }

  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'theatre_id': theatreId,
      'screen_id': screenId,
      'movie': movie,
      'purpose': purpose,
      'watched_date': watchedDate,
      'amount_spent': amountSpent,
      'rating': rating,
      'note': note,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  Map<String, dynamic> toCloudMap() {
    return {
      'id': id,
      'theatreId': theatreId,
      'screenId': screenId,
      'movie': movie,
      'purpose': purpose,
      'watchedDate': watchedDate,
      'amountSpent': amountSpent,
      'rating': rating,
      'note': note,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'isDeleted': isDeleted,
    };
  }

  Map<String, dynamic> toWebJson() {
    return {
      'id': id,
      'theatreId': theatreId,
      'screenId': screenId,
      'movie': movie,
      'purpose': purpose,
      'date': watchedDate,
      'amountSpent': amountSpent,
      'rating': rating?.toString() ?? '',
      'note': note,
      'createdAt': createdAt,
    };
  }

  factory MovieLog.fromDbMap(Map<String, dynamic> map) {
    final mv = map['movie'] as String;
    return MovieLog(
      id: map['id'] as String,
      theatreId: map['theatre_id'] as String,
      screenId: (map['screen_id'] as String?) ?? '',
      movie: mv,
      purpose: (map['purpose'] as String?) ?? '',
      watchedDate: (map['watched_date'] as String?) ?? '',
      amountSpent: _parseAmount(map['amount_spent']),
      rating: map['rating'] as int?,
      note: (map['note'] as String?) ?? '',
      createdAt: (map['created_at'] as int?) ?? 0,
      updatedAt: (map['updated_at'] as int?) ?? 0,
      isDeleted: (map['is_deleted'] as int? ?? 0) == 1,
    );
  }

  factory MovieLog.fromCloudMap(Map<String, dynamic> map) {
    return MovieLog(
      id: map['id'] as String,
      theatreId: map['theatreId'] as String,
      screenId: (map['screenId'] as String?) ?? '',
      movie: map['movie'] as String,
      purpose: (map['purpose'] as String?) ?? '',
      watchedDate: (map['watchedDate'] as String?) ?? '',
      amountSpent: _parseAmount(map['amountSpent']),
      rating: map['rating'] as int?,
      note: (map['note'] as String?) ?? '',
      createdAt: (map['createdAt'] as int?) ?? 0,
      updatedAt: (map['updatedAt'] as int?) ?? 0,
      isDeleted: (map['isDeleted'] as bool?) ?? false,
    );
  }
}

/// Yearly / All-Time spending & visit metrics shown on the Home Screen Dashboard.
@immutable
class DashboardStats {
  const DashboardStats({
    required this.selectedYear,
    required this.totalSpent,
    required this.movieSpent,
    required this.otherSpent,
    required this.moviesCount,
    required this.visitsCount,
    required this.uniqueTheatresInPeriod,
    required this.uniquePlacesInPeriod,
  });

  /// Null means "All Time"; otherwise a 4-digit year such as 2026.
  final int? selectedYear;
  final double totalSpent;
  final double movieSpent;
  final double otherSpent;
  final int moviesCount;
  final int visitsCount;
  final int uniqueTheatresInPeriod;
  final int uniquePlacesInPeriod;

  double get avgMovieCost => moviesCount == 0 ? 0.0 : movieSpent / moviesCount;
}

@immutable
class OverallStats {
  const OverallStats({
    required this.placesSeen,
    required this.placesTotal,
    required this.screensSeen,
    required this.screensTotal,
    required this.theatresSeen,
    required this.theatresTotal,
    required this.templesSeen,
    required this.templesTotal,
    required this.foodSeen,
    required this.foodTotal,
    required this.beautifulSeen,
    required this.beautifulTotal,
    required this.visitsLogged,
    required this.totalSpentAllTime,
    required this.movieSpentAllTime,
    required this.otherSpentAllTime,
    required this.moviesLoggedAllTime,
    required this.uniqueTheatresLoggedAllTime,
  });

  final int placesSeen;
  final int placesTotal;
  final int screensSeen;
  final int screensTotal;
  final int theatresSeen;
  final int theatresTotal;
  final int templesSeen;
  final int templesTotal;
  final int foodSeen;
  final int foodTotal;
  final int beautifulSeen;
  final int beautifulTotal;
  final int visitsLogged;
  final double totalSpentAllTime;
  final double movieSpentAllTime;
  final double otherSpentAllTime;
  final int moviesLoggedAllTime;
  final int uniqueTheatresLoggedAllTime;

  double get placeRatio => placesTotal == 0 ? 0 : placesSeen / placesTotal;
  double get screenRatio => screensTotal == 0 ? 0 : screensSeen / screensTotal;
}

@immutable
class SyncQueueEntry {
  const SyncQueueEntry({
    required this.id,
    required this.entity,
    required this.entityId,
    required this.operation,
    required this.createdAt,
  });

  final int id;
  /// 'theatre' | 'screen' | 'log'
  final String entity;
  final String entityId;
  /// 'upsert' | 'delete'
  final String operation;
  final int createdAt;

  factory SyncQueueEntry.fromDbMap(Map<String, dynamic> map) {
    return SyncQueueEntry(
      id: map['id'] as int,
      entity: map['entity'] as String,
      entityId: map['entity_id'] as String,
      operation: map['operation'] as String,
      createdAt: map['created_at'] as int,
    );
  }
}

enum SyncPhase {
  localOnly,
  offlinePending,
  syncing,
  synced,
  error,
}

@immutable
class SyncState {
  const SyncState({
    this.phase = SyncPhase.localOnly,
    this.cloudConfigured = false,
    this.isOnline = false,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.userEmail,
    this.isAnonymous = false,
    this.message = 'Saved locally in SQLite',
  });

  final SyncPhase phase;
  final bool cloudConfigured;
  final bool isOnline;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? userEmail;
  final bool isAnonymous;
  final String message;
}
