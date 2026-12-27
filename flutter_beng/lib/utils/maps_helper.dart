import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/theatre.dart';

/// Zero-API-key Google Maps helper for all theatres, temples, food places,
/// and beautiful places across India.
class MapsHelper {
  static String queryFor(Theatre place) {
    return '${place.name}, ${place.area}, ${place.city}, India';
  }

  /// Opens the exact place pin in Google Maps (photos, ratings, timings, info).
  static Uri buildSearchUri(Theatre place) {
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': queryFor(place),
    });
  }

  /// Opens Google Maps directly in turn-by-turn Directions mode from GPS location.
  static Uri buildDirectionsUri(Theatre place) {
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': queryFor(place),
    });
  }

  static Future<void> openInGoogleMaps(BuildContext context, Theatre place) async {
    await _launch(context, buildSearchUri(place), 'Google Maps');
  }

  static Future<void> openDirections(BuildContext context, Theatre place) async {
    await _launch(context, buildDirectionsUri(place), 'Google Maps Directions');
  }

  static Future<void> _launch(BuildContext context, Uri uri, String label) async {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $label. Make sure Google Maps or a browser is installed.')),
      );
    }
  }
}
