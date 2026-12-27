import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../models/theatre.dart';

class CloudSnapshot {
  const CloudSnapshot({
    required this.theatres,
    required this.screens,
    required this.logs,
  });

  final List<Theatre> theatres;
  final List<ScreenItem> screens;
  final List<MovieLog> logs;
}

/// Abstract cloud sync layer so local SQLite always stays fast and offline-first,
/// while syncing permanently to Firebase Cloud Firestore whenever internet is available.
abstract class CloudSyncService {
  bool get isConfigured;
  String? get userId;
  String? get userEmail;
  bool get isAnonymous;

  Future<void> ensureSignedIn();
  Future<void> signInWithEmail(String email, String password);
  Future<void> registerWithEmail(String email, String password);
  Future<void> signOut();

  Future<void> pushUpsertTheatre(Theatre theatre);
  Future<void> pushUpsertScreen(ScreenItem screen);
  Future<void> pushDeleteScreen(String screenId);
  Future<void> pushUpsertLog(MovieLog log);
  Future<CloudSnapshot> pullAll();
}

/// Safe fallback used when Firebase config (`google-services.json` /
/// `GoogleService-Info.plist` / `firebase_options.dart`) has not been added yet.
/// The app continues working 100% locally in SQLite with zero crashes.
class UnconfiguredCloudSyncService implements CloudSyncService {
  @override
  bool get isConfigured => false;

  @override
  String? get userId => null;

  @override
  String? get userEmail => null;

  @override
  bool get isAnonymous => false;

  @override
  Future<void> ensureSignedIn() async {}

  @override
  Future<void> signInWithEmail(String email, String password) async {
    throw StateError('Firebase is not configured yet. Follow README.md to add your free Firebase project.');
  }

  @override
  Future<void> registerWithEmail(String email, String password) async {
    throw StateError('Firebase is not configured yet. Follow README.md to add your free Firebase project.');
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<void> pushUpsertTheatre(Theatre theatre) async {}

  @override
  Future<void> pushUpsertScreen(ScreenItem screen) async {}

  @override
  Future<void> pushDeleteScreen(String screenId) async {}

  @override
  Future<void> pushUpsertLog(MovieLog log) async {}

  @override
  Future<CloudSnapshot> pullAll() async {
    return const CloudSnapshot(theatres: [], screens: [], logs: []);
  }
}

/// Permanent cloud backup adapter powered by **Firebase Cloud Firestore (Spark free tier)**.
/// Unlike Supabase free tier, Firebase Spark never pauses projects for inactivity.
class FirebaseCloudSyncService implements CloudSyncService {
  FirebaseCloudSyncService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Attempts to initialize Firebase using `.env` (`flutter_dotenv`) first,
  /// then falls back to native platform config (`google-services.json`).
  /// Returns [UnconfiguredCloudSyncService] cleanly if neither is available.
  static Future<CloudSyncService> tryCreate() async {
    try {
      if (Firebase.apps.isEmpty) {
        final options = _optionsFromEnv();
        if (options != null) {
          await Firebase.initializeApp(options: options);
        } else {
          await Firebase.initializeApp();
        }
      }
      final service = FirebaseCloudSyncService();
      // Turn on Firestore's built-in disk cache as a second offline safety net.
      service._firestore.settings = const Settings(persistenceEnabled: true);
      return service;
    } catch (_) {
      return UnconfiguredCloudSyncService();
    }
  }

  static FirebaseOptions? _optionsFromEnv() {
    if (!dotenv.isInitialized) return null;

    String? read(String key) {
      final value = dotenv.env[key]?.trim();
      if (value == null || value.isEmpty || value.startsWith('your_')) return null;
      return value;
    }

    final apiKey = read('FIREBASE_API_KEY');
    final appId = read('FIREBASE_APP_ID');
    final senderId = read('FIREBASE_MESSAGING_SENDER_ID');
    final projectId = read('FIREBASE_PROJECT_ID');
    final storageBucket = read('FIREBASE_STORAGE_BUCKET');

    if (apiKey == null || appId == null || senderId == null || projectId == null) {
      return null;
    }

    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      storageBucket: storageBucket,
    );
  }

  @override
  bool get isConfigured => true;

  @override
  String? get userId => _auth.currentUser?.uid;

  @override
  String? get userEmail => _auth.currentUser?.email;

  @override
  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? false;

  DocumentReference<Map<String, dynamic>> get _userDoc {
    final uid = userId;
    if (uid == null) {
      throw StateError('Not signed in to Firebase yet.');
    }
    return _firestore.collection('users').doc(uid);
  }

  @override
  Future<void> ensureSignedIn() async {
    if (_auth.currentUser != null) return;
    // Automatically sign in anonymously so cloud backup starts immediately
    // with zero friction. Users can upgrade to Email/Password anytime for
    // cross-device / reinstall permanence.
    await _auth.signInAnonymously();
  }

  @override
  Future<void> signInWithEmail(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  }

  @override
  Future<void> registerWithEmail(String email, String password) async {
    final current = _auth.currentUser;
    final credential = EmailAuthProvider.credential(
      email: email.trim(),
      password: password,
    );
    if (current != null && current.isAnonymous) {
      // Link keeps the exact same UID so existing cloud ticks stay attached!
      await current.linkWithCredential(credential);
    } else {
      await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
  }

  @override
  Future<void> pushUpsertTheatre(Theatre theatre) async {
    await _userDoc.collection('theatres').doc(theatre.id).set(
          theatre.toCloudMap(),
          SetOptions(merge: true),
        );
  }

  @override
  Future<void> pushUpsertScreen(ScreenItem screen) async {
    await _userDoc.collection('screens').doc(screen.id).set(
          screen.toCloudMap(),
          SetOptions(merge: true),
        );
  }

  @override
  Future<void> pushDeleteScreen(String screenId) async {
    await _userDoc.collection('screens').doc(screenId).delete();
  }

  @override
  Future<void> pushUpsertLog(MovieLog log) async {
    await _userDoc.collection('logs').doc(log.id).set(
          log.toCloudMap(),
          SetOptions(merge: true),
        );
  }

  @override
  Future<CloudSnapshot> pullAll() async {
    final tSnap = await _userDoc.collection('theatres').get();
    final sSnap = await _userDoc.collection('screens').get();
    final lSnap = await _userDoc.collection('logs').get();

    return CloudSnapshot(
      theatres: tSnap.docs.map((d) => Theatre.fromCloudMap(d.data())).toList(),
      screens: sSnap.docs.map((d) => ScreenItem.fromCloudMap(d.data())).toList(),
      logs: lSnap.docs.map((d) => MovieLog.fromCloudMap(d.data())).toList(),
    );
  }
}
