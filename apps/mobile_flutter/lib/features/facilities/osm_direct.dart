import 'dart:math' as math;

import 'package:dio/dio.dart';

import 'places_api.dart';

/// Nearby places straight from the phone to OpenStreetMap (Photon + OSM API).
///
/// The public Photon server refuses connections from shared cloud IPs (our hosted
/// API on Render), but works from a phone, just like the map tiles. Same logic as
/// `services/api/app/services/places.py`; the server is the fallback.
/// Coordinates go only to these public map services, never to our server or logs.
class OsmDirect {
  OsmDirect([Dio? dio])
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
              headers: {
                'User-Agent': 'health-journey-demo/1.0 (hackathon prototype)',
              },
            ),
          );

  final Dio _dio;

  static const _photon = 'https://photon.komoot.io';
  static const _osmApi = 'https://api.openstreetmap.org/api/0.6';

  static const tags = <String, List<String>>{
    'lab': [
      'healthcare:laboratory',
      'healthcare:sample_collection',
      'amenity:clinic',
      'amenity:hospital',
      'amenity:doctors',
      'healthcare:clinic',
      'healthcare:centre',
    ],
    'hospital': ['amenity:hospital', 'healthcare:hospital'],
    'clinic': [
      'amenity:clinic',
      'amenity:doctors',
      'healthcare:clinic',
      'healthcare:doctor',
      'healthcare:centre',
      'amenity:dentist',
    ],
    'pharmacy': [
      'amenity:pharmacy',
      'healthcare:pharmacy',
      'shop:chemist',
      'shop:medical_supply',
    ],
  };
  static const words = <String, List<String>>{
    'lab': ['diagnostic', 'pathology', 'laboratory', 'lab'],
    'hospital': ['hospital'],
    'clinic': [],
    'pharmacy': ['medical store', 'chemist', 'pharmacy'],
  };
  static final labName = RegExp(
    r'diagnos|patholog|imaging|radiolog|pathlab|\bscans?\b|x-?ray|\bmri\b|\blab(s|oratory|oratories)?\b',
    caseSensitive: false,
  );

  static String kindOf(String name, String type, String wanted) {
    if (labName.hasMatch(name) ||
        type == 'laboratory' ||
        type == 'sample_collection') {
      return 'lab';
    }
    if (const {'pharmacy', 'chemist', 'medical_supply'}.contains(type)) {
      return 'pharmacy';
    }
    if (type == 'hospital') return 'hospital';
    if (const {
      'clinic',
      'doctors',
      'doctor',
      'centre',
      'dentist',
    }.contains(type)) {
      return 'clinic';
    }
    return wanted;
  }

  static bool keep(String found, String wanted) => switch (wanted) {
    'lab' => found == 'lab' || found == 'hospital',
    'clinic' => found == 'clinic' || found == 'lab',
    _ => found == wanted,
  };

  static double km(double lat1, double lng1, double lat2, double lng2) {
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) *
            math.cos(rad(lat2)) *
            math.pow(math.sin(dLng / 2), 2);
    return 6371 * 2 * math.asin(math.sqrt(a));
  }

  Future<List<Map<String, dynamic>>> _features(
    String path,
    Map<String, dynamic> params,
  ) async {
    final r = await _dio.get<Map<String, dynamic>>(
      '$_photon/$path',
      queryParameters: params,
      options: Options(listFormat: ListFormat.multi), // osm_tag=a&osm_tag=b
    );
    return [
      for (final f in (r.data?['features'] as List? ?? const []))
        Map<String, dynamic>.from(f as Map),
    ];
  }

  Future<List<Place>> search(
    double lat,
    double lng,
    String kind, {
    double radiusKm = 5,
    int limit = 50,
  }) async {
    final d = radiusKm / 111.0;
    final bbox = '${lng - d},${lat - d},${lng + d},${lat + d}';
    final calls = <Future<List<Map<String, dynamic>>>>[
      _features('reverse', {
        'lat': lat,
        'lon': lng,
        'radius': radiusKm,
        'limit': 50,
        'osm_tag': tags[kind],
      }),
      for (final w in words[kind]!)
        _features('api/', {
          'q': w,
          'lat': lat,
          'lon': lng,
          'limit': 50,
          'bbox': bbox,
        }),
    ];
    final features = <Map<String, dynamic>>[];
    var failures = 0;
    for (final c in calls) {
      try {
        features.addAll(await c);
      } catch (_) {
        failures++;
      }
    }
    if (features.isEmpty && failures > 0) {
      throw StateError('photon unavailable');
    }

    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final f in features) {
      final p = Map<String, dynamic>.from(f['properties'] as Map? ?? const {});
      final c = ((f['geometry'] as Map?)?['coordinates'] as List?) ?? const [];
      final name = (p['name'] as String? ?? '').trim();
      final id = '${p['osm_type']}/${p['osm_id']}';
      if (c.length < 2 || name.isEmpty || !seen.add(id)) continue;
      final found = kindOf(name, p['osm_value'] as String? ?? '', kind);
      if (!keep(found, kind)) continue;
      final plng = (c[0] as num).toDouble(), plat = (c[1] as num).toDouble();
      final dist = km(lat, lng, plat, plng);
      if (dist > radiusKm * 1.5) continue;
      out.add({
        'id': 'osm:$id',
        'name': name,
        'kind': found,
        'latitude': plat,
        'longitude': plng,
        'distance_km': (dist * 10).round() / 10,
        'address': <String>{
          for (final k in [
            'housenumber',
            'street',
            'locality',
            'district',
            'city',
          ])
            if ((p[k] as String?)?.isNotEmpty ?? false) p[k] as String,
        }.take(4).join(', '),
        'phone': null,
        'website': null,
        'opening_hours_listed': null,
        'is_demo': false,
      });
    }
    out.sort((a, b) {
      if (kind == 'lab' && (a['kind'] == 'lab') != (b['kind'] == 'lab')) {
        return a['kind'] == 'lab' ? -1 : 1;
      }
      return (a['distance_km'] as double).compareTo(b['distance_km'] as double);
    });
    final top = out.take(limit).toList();
    await _addContacts(top);
    return [for (final m in top) Place.fromJson(m)];
  }

  /// Phone / website / listed hours from the OSM API, batched. Best effort.
  Future<void> _addContacts(List<Map<String, dynamic>> rows) async {
    const types = {'N': 'node', 'W': 'way', 'R': 'relation'};
    final want = <String, List<String>>{};
    final byId = <String, Map<String, dynamic>>{};
    for (final r in rows) {
      final parts = (r['id'] as String).substring(4).split('/');
      final t = types[parts[0]];
      if (t == null || parts.length < 2) continue;
      want.putIfAbsent(t, () => []).add(parts[1]);
      byId['$t/${parts[1]}'] = r;
    }
    await Future.wait([
      for (final e in want.entries)
        _dio
            .get<Map<String, dynamic>>(
              '$_osmApi/${e.key}s.json',
              queryParameters: {'${e.key}s': e.value.take(100).join(',')},
            )
            .then((resp) {
              for (final el in (resp.data?['elements'] as List? ?? const [])) {
                final m = Map<String, dynamic>.from(el as Map);
                final r = byId['${m['type']}/${m['id']}'];
                final t = Map<String, dynamic>.from(m['tags'] as Map? ?? {});
                if (r == null) continue;
                final phone =
                    (t['phone'] ??
                            t['contact:phone'] ??
                            t['contact:mobile'] ??
                            t['mobile'])
                        as String?;
                r['phone'] = phone?.split(';').first.trim();
                r['website'] = t['website'] ?? t['contact:website'];
                r['opening_hours_listed'] = t['opening_hours'];
              }
            })
            .catchError((Object _) {}),
    ]);
  }
}
