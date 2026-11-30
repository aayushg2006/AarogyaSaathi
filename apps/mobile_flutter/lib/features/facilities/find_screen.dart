import 'package:dio/dio.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/location.dart';
import '../../core/settings.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import 'places_api.dart';

const _kinds = {
  'lab': Icons.biotech_outlined,
  'hospital': Icons.local_hospital_outlined,
  'clinic': Icons.medical_services_outlined,
  'pharmacy': Icons.medication_outlined,
};

/// "Khojein" — real labs, hospitals, clinics and pharmacies near the patient
/// (OpenStreetMap), on a map and as cards with Call + Directions.
/// Location: GPS (asked at the point of use) or a typed area. Never stored on the server.
class FindScreen extends ConsumerStatefulWidget {
  const FindScreen({super.key, this.initialKind, this.forTest});

  final String? initialKind;
  final String? forTest; // e.g. "Thyroid Profile" from the Today card

  @override
  ConsumerState<FindScreen> createState() => _FindScreenState();
}

class _FindScreenState extends ConsumerState<FindScreen> {
  final _area = TextEditingController();
  final _map = MapController();
  late String _kind = _kinds.containsKey(widget.initialKind)
      ? widget.initialKind!
      : 'lab';
  double _radius = 5;
  List<Place>? _results;
  String? _errorKey;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final here = ref.read(locationProvider);
      if (here != null) {
        _search();
      } else if (ref.read(settingsProvider).useGps) {
        _useGps();
      }
    });
  }

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  Future<void> _useGps() async {
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    final r = await ref.read(locationProvider.notifier).useGps();
    if (!mounted) return;
    if (r != GpsResult.ok) {
      setState(() {
        _busy = false;
        _errorKey = 'find.permission';
      });
      return;
    }
    final p = ref.read(locationProvider)!;
    final area = await ref.read(placesApiProvider).areaName(p.lat, p.lng);
    if (area != null) {
      ref
          .read(locationProvider.notifier)
          .set(SearchPoint(p.lat, p.lng, area, fromGps: true));
    }
    await _search();
  }

  Future<void> _searchArea(String q) async {
    if (q.trim().length < 2) return;
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      final hits = await ref.read(placesApiProvider).geocode(q.trim());
      if (hits.isEmpty) {
        setState(() {
          _busy = false;
          _results = const [];
        });
        return;
      }
      final h = hits.first;
      ref
          .read(locationProvider.notifier)
          .set(SearchPoint(h.lat, h.lng, q.trim()));
      await _search();
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _search() async {
    final p = ref.read(locationProvider);
    if (p == null) return;
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      final results = await ref
          .read(placesApiProvider)
          .search(p.lat, p.lng, _kind, radiusKm: _radius);
      if (!mounted) return;
      setState(() {
        _results = results;
        _busy = false;
      });
      try {
        _map.move(LatLng(p.lat, p.lng), _radius <= 3 ? 14 : 13);
      } catch (_) {}
    } catch (e) {
      _fail(e);
    }
  }

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _errorKey = e is DioException && e.response == null
          ? 'voice.err.network'
          : 'find.unavailable';
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final here = ref.watch(locationProvider);
    final results = _results ?? const <Place>[];

    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'find.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AsSpace.page,
          AsSpace.sm,
          AsSpace.page,
          120,
        ),
        children: [
          if (widget.forTest != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AsSpace.sm),
              child: Text(
                '${tr(lang, 'find.forTest')} ${widget.forTest}',
                style: t.titleMedium,
              ),
            ),
          // Where we search from.
          if (here == null)
            ..._locationPicker(lang)
          else
            Row(
              children: [
                const Icon(Icons.my_location, size: 20, color: AsColors.neel),
                const SizedBox(width: AsSpace.sm),
                Expanded(
                  child: Text(
                    '${tr(lang, 'find.near')} ${here.label.isEmpty ? '${here.lat.toStringAsFixed(3)}, ${here.lng.toStringAsFixed(3)}' : here.label}',
                    style: t.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    ref.read(locationProvider.notifier).clear();
                    _results = null;
                  }),
                  child: Text(tr(lang, 'find.change')),
                ),
              ],
            ),
          const SizedBox(height: AsSpace.sm),
          Wrap(
            spacing: AsSpace.sm,
            runSpacing: AsSpace.sm,
            children: [
              for (final e in _kinds.entries)
                ChoiceChip(
                  avatar: Icon(e.value, size: 18),
                  label: Text(tr(lang, 'find.kind.${e.key}')),
                  selected: _kind == e.key,
                  onSelected: (_) {
                    setState(() => _kind = e.key);
                    _search();
                  },
                ),
            ],
          ),
          Row(
            children: [
              Text(
                '${tr(lang, 'find.radius')}: ${_radius.round()} km',
                style: t.bodySmall,
              ),
              Expanded(
                child: Slider(
                  value: _radius,
                  min: 2,
                  max: 15,
                  divisions: 13,
                  onChanged: (v) => setState(() => _radius = v),
                  onChangeEnd: (_) => _search(),
                ),
              ),
            ],
          ),
          if (here != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AsRadius.md),
              child: SizedBox(
                height: 240,
                child: FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: LatLng(here.lat, here.lng),
                    initialZoom: 13,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'in.aarogyasaathi.aarogya_saathi',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: LatLng(here.lat, here.lng),
                          width: 22,
                          height: 22,
                          child: const Icon(
                            Icons.my_location,
                            color: AsColors.neel,
                            size: 22,
                          ),
                        ),
                        for (final p in results)
                          Marker(
                            point: LatLng(p.lat, p.lng),
                            width: 30,
                            height: 30,
                            child: Icon(
                              Icons.location_on,
                              color: AsColors.mitti,
                              size: 30,
                              semanticLabel: p.name,
                            ),
                          ),
                      ],
                    ),
                    const SimpleAttributionWidget(
                      source: Text('OpenStreetMap contributors'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AsSpace.sm),
            Text(
              tr(lang, 'find.note'),
              style: t.bodySmall?.copyWith(color: AsColors.inkSoft),
            ),
          ],
          if (_busy)
            Padding(
              padding: const EdgeInsets.all(AsSpace.lg),
              child: Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: AsSpace.sm),
                  Text(tr(lang, 'find.searching'), style: t.bodyMedium),
                ],
              ),
            ),
          if (_errorKey != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AsSpace.md),
              child: Text(
                tr(lang, _errorKey!),
                style: t.bodyMedium?.copyWith(color: AsColors.mitti),
              ),
            ),
          if (!_busy && _results != null && results.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AsSpace.lg),
              child: Text(
                tr(lang, 'find.none'),
                style: t.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ),
          if (!_busy && results.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AsSpace.md),
              child: Text(
                '${results.length} ${tr(lang, 'find.count')}',
                style: t.titleSmall,
              ),
            ),
          for (final p in results) ...[
            const SizedBox(height: AsSpace.md),
            _PlaceCard(place: p, lang: lang),
          ],
        ],
      ),
    );
  }

  List<Widget> _locationPicker(AppLang lang) => [
    FilledButton.icon(
      onPressed: _busy ? null : _useGps,
      icon: const Icon(Icons.my_location),
      label: Text(tr(lang, 'find.useGps')),
    ),
    const SizedBox(height: AsSpace.sm),
    TextField(
      controller: _area,
      textInputAction: TextInputAction.search,
      onSubmitted: _searchArea,
      decoration: InputDecoration(
        hintText: tr(lang, 'find.typeArea'),
        prefixIcon: const Icon(Icons.search),
        suffixIcon: IconButton(
          tooltip: tr(lang, 'find.typeArea'),
          icon: const Icon(Icons.arrow_forward),
          onPressed: () => _searchArea(_area.text),
        ),
      ),
    ),
  ];
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({required this.place, required this.lang});

  final Place place;
  final AppLang lang;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = place;
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _kinds[p.kind] ?? Icons.place_outlined,
                color: AsColors.neel,
              ),
              const SizedBox(width: AsSpace.sm),
              Expanded(child: Text(p.name, style: t.titleMedium)),
              if (p.isDemo) DemoBadge(tr(lang, 'demo.badge')),
            ],
          ),
          const SizedBox(height: AsSpace.xs),
          if (p.distanceKm != null)
            Text(
              '~${p.distanceKm!.toStringAsFixed(1)} km (${tr(lang, 'find.approx')})',
              style: t.bodySmall,
            ),
          if (p.address != null && p.address!.isNotEmpty)
            Text(p.address!, style: t.bodySmall),
          if (p.hoursListed != null)
            Text(
              '${tr(lang, 'find.osm')}: ${p.hoursListed}',
              style: t.bodySmall,
            ),
          if (p.phone != null)
            Padding(
              padding: const EdgeInsets.only(top: AsSpace.xs),
              child: Row(
                children: [
                  const Icon(Icons.call, size: 16, color: AsColors.inkSoft),
                  const SizedBox(width: AsSpace.xs),
                  SelectableText(p.phone!, style: t.bodyMedium),
                ],
              ),
            ),
          const SizedBox(height: AsSpace.md),
          Row(
            children: [
              Expanded(
                child: p.phone != null
                    ? FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, AsSize.minTap),
                        ),
                        onPressed: () => launchUrl(
                          Uri(
                            scheme: 'tel',
                            path: p.phone!.replaceAll(RegExp(r'[^0-9+]'), ''),
                          ),
                        ),
                        icon: const Icon(Icons.call_outlined),
                        label: Text(tr(lang, 'find.call')),
                      )
                    // No number on OpenStreetMap: the Google Maps listing
                    // usually shows the phone, hours and reviews.
                    : OutlinedButton.icon(
                        onPressed: () => launchUrl(
                          Uri.https('www.google.com', '/maps/search/', {
                            'api': '1',
                            'query': [
                              p.name,
                              if (p.address != null && p.address!.isNotEmpty)
                                p.address!,
                            ].join(', '),
                          }),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.call_outlined),
                        label: Text(
                          tr(lang, 'find.mapsListing'),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                        ),
                      ),
              ),
              const SizedBox(width: AsSpace.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => launchUrl(
                    Uri.https('www.google.com', '/maps/dir/', {
                      'api': '1',
                      'destination': '${p.lat},${p.lng}',
                    }),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.directions_outlined),
                  label: Text(tr(lang, 'find.directions')),
                ),
              ),
            ],
          ),
          if (p.website != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  final w = p.website!;
                  final uri = Uri.tryParse(
                    w.startsWith('http') ? w : 'https://$w',
                  );
                  if (uri != null) {
                    launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                icon: const Icon(Icons.language, size: 18),
                label: Text(tr(lang, 'find.website')),
              ),
            ),
        ],
      ),
    );
  }
}
