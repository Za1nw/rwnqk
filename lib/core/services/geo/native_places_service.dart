import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';

class NativePlaceSuggestion {
  final String title;
  final String subtitle;
  final String? placeId;
  final double? lat;
  final double? lng;

  const NativePlaceSuggestion({
    required this.title,
    required this.subtitle,
    this.placeId,
    this.lat,
    this.lng,
  });
}

class NativePlaceDetails {
  final double lat;
  final double lng;
  final String? formattedAddress;

  const NativePlaceDetails({
    required this.lat,
    required this.lng,
    this.formattedAddress,
  });
}

/// خدمة البحث الجغرافي عبر Native Places SDK و Geocoder المدمج في النظام (بدون Dio)
class NativePlacesService {
  static const MethodChannel _channel = MethodChannel('com.rwnaqk.app/places');

  const NativePlacesService();

  Future<List<NativePlaceSuggestion>> searchPlaces(String query) async {
    final trimmed = query.trim();
    final rc = FirebaseRemoteConfigService.instance.current;
    if (trimmed.length < rc.placesMinQueryChars) return const [];

    try {
      final rawList = await _channel.invokeMethod<List<dynamic>>(
        'searchPlaces',
        {
          'query': trimmed,
          'usePaidPlaces': rc.placesPaidSdkEnabled,
          'countries': rc.placesAllowedCountries,
        },
      );
      if (rawList == null) return const [];

      return rawList
          .whereType<Map>()
          .map(
            (m) => NativePlaceSuggestion(
              title: (m['title'] ?? '').toString(),
              subtitle: (m['subtitle'] ?? 'اليمن').toString(),
              placeId: m['placeId']?.toString(),
              lat: (m['lat'] as num?)?.toDouble(),
              lng: (m['lng'] as num?)?.toDouble(),
            ),
          )
          .where((e) => e.title.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<NativePlaceDetails?> getPlaceDetails({
    required String placeId,
    String? fallbackQuery,
  }) async {
    final rc = FirebaseRemoteConfigService.instance.current;
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getPlaceDetails',
        {
          'placeId': placeId.trim(),
          'fallbackQuery': fallbackQuery?.trim() ?? '',
          'usePaidPlaces': rc.placesPaidSdkEnabled,
        },
      );
      if (raw == null) return null;

      final lat = (raw['lat'] as num?)?.toDouble();
      final lng = (raw['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;

      return NativePlaceDetails(
        lat: lat,
        lng: lng,
        formattedAddress: raw['formattedAddress']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }
}
