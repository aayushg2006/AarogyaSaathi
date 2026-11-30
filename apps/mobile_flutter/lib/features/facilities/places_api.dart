import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'osm_direct.dart';

class Place {
  Place.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      kind = j['kind'] as String,
      lat = (j['latitude'] as num).toDouble(),
      lng = (j['longitude'] as num).toDouble(),
      distanceKm = (j['distance_km'] as num?)?.toDouble(),
      address = j['address'] as String?,
      phone = j['phone'] as String?,
      website = j['website'] as String?,
      hoursListed = j['opening_hours_listed'] as String?,
      isDemo = j['is_demo'] as bool? ?? false;

  final String id;
  final String name;
  final String kind; // lab | hospital | clinic | pharmacy
  final double lat;
  final double lng;
  final double? distanceKm;
  final String? address;
  final String? phone;
  final String? website;
  final String? hoursListed;
  final bool isDemo;
}

class GeoHit {
  GeoHit(this.label, this.lat, this.lng);
  final String label;
  final double lat;
  final double lng;
}

class PlacesApi {
  PlacesApi(this._ref);
  final Ref _ref;
  final _direct = OsmDirect();

  /// Phone -> OpenStreetMap directly first (works where our hosted server is
  /// blocked by the public map service); our API is the fallback.
  Future<List<Place>> search(
    double lat,
    double lng,
    String kind, {
    double radiusKm = 5,
  }) async {
    try {
      final direct = await _direct.search(lat, lng, kind, radiusKm: radiusKm);
      if (direct.isNotEmpty) return direct;
    } catch (_) {}
    final r = await _ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>(
          '/api/v1/places/search',
          queryParameters: {
            'lat': lat,
            'lng': lng,
            'kind': kind,
            'radius_km': radiusKm,
            'limit': 50,
          },
        );
    return [
      for (final p in (r.data!['results'] as List))
        Place.fromJson(Map<String, dynamic>.from(p as Map)),
    ];
  }

  Future<List<GeoHit>> geocode(String q) async {
    final r = await _ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>(
          '/api/v1/places/geocode',
          queryParameters: {'q': q},
        );
    return [
      for (final h in (r.data!['results'] as List))
        GeoHit(
          h['label'] as String,
          (h['latitude'] as num).toDouble(),
          (h['longitude'] as num).toDouble(),
        ),
    ];
  }

  Future<String?> areaName(double lat, double lng) async {
    try {
      final r = await _ref
          .read(apiClientProvider)
          .get<Map<String, dynamic>>(
            '/api/v1/places/reverse',
            queryParameters: {'lat': lat, 'lng': lng},
          );
      return r.data!['area'] as String?;
    } catch (_) {
      return null;
    }
  }
}

final placesApiProvider = Provider<PlacesApi>(PlacesApi.new);
