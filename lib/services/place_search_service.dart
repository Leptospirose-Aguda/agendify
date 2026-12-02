// lib/services/place_search_service.dart
//
// Busca de locais com OpenStreetMap (gratuito, sem chave de API).
// - Busca principal: Photon (photon.komoot.io), bom para autocompletar.
// - Reserva: Nominatim (nominatim.openstreetmap.org).
// - Locais recentes salvos no aparelho (SharedPreferences) para uso offline.
//
// Funciona em Android, Windows e Web (as duas APIs aceitam CORS).

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class PlaceSuggestion {
  const PlaceSuggestion({
    required this.name,
    required this.address,
    this.latitude,
    this.longitude,
    this.isRecent = false,
  });

  /// Nome curto (ex.: "Itaipu Binacional").
  final String name;

  /// Endereço complementar (ex.: "Foz do Iguaçu, Paraná, Brasil").
  final String address;
  final double? latitude;
  final double? longitude;
  final bool isRecent;

  /// Texto salvo no campo "Localização" do evento.
  String get label => address.isEmpty ? name : '$name, $address';

  bool get hasCoordinates => latitude != null && longitude != null;

  Map<String, dynamic> toJson() => {
        'name': name,
        'address': address,
        'lat': latitude,
        'lng': longitude,
      };

  factory PlaceSuggestion.fromJson(Map<String, dynamic> m, {bool recent = false}) {
    return PlaceSuggestion(
      name: m['name'] as String? ?? '',
      address: m['address'] as String? ?? '',
      latitude: (m['lat'] as num?)?.toDouble(),
      longitude: (m['lng'] as num?)?.toDouble(),
      isRecent: recent,
    );
  }
}

class PlaceSearchService {
  PlaceSearchService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _recentKey = 'recent_places';
  static const _maxRecent = 15;
  static const _timeout = Duration(seconds: 6);

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Accept-Language': 'pt-BR,pt;q=0.9',
        // O navegador não permite definir User-Agent; nas outras plataformas
        // a política do Nominatim exige um identificador do app.
        if (!kIsWeb) 'User-Agent': 'Agendify/1.0 (app de agenda academico)',
      };

  // ───────────────────────── Busca online ─────────────────────────

  /// Busca locais pelo texto. Lança exceção se estiver sem internet.
  Future<List<PlaceSuggestion>> search(String query, {double? nearLat, double? nearLng}) async {
    final q = query.trim();
    if (q.length < 3) return [];
    try {
      return await _searchPhoton(q, nearLat: nearLat, nearLng: nearLng);
    } catch (e) {
      debugPrint('PlaceSearchService: Photon falhou ($e), tentando Nominatim');
      return _searchNominatim(q);
    }
  }

  Future<List<PlaceSuggestion>> _searchPhoton(String q, {double? nearLat, double? nearLng}) async {
    final uri = Uri.https('photon.komoot.io', '/api/', {
      'q': q,
      'limit': '6',
      if (nearLat != null && nearLng != null) ...{
        'lat': nearLat.toString(),
        'lon': nearLng.toString(),
      },
    });
    final res = await _client.get(uri, headers: _headers).timeout(_timeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');

    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final features = (data['features'] as List?) ?? [];
    final results = <PlaceSuggestion>[];
    final seen = <String>{};

    for (final f in features) {
      final p = (f['properties'] as Map?)?.cast<String, dynamic>() ?? {};
      final coords = (f['geometry']?['coordinates'] as List?) ?? [];
      final street = [p['street'], p['housenumber']].whereType<String>().join(', ');
      final name = (p['name'] as String?) ?? street;
      if (name.isEmpty) continue;

      final addressParts = <String>[
        if (p['name'] != null && street.isNotEmpty) street,
        if (p['district'] != null) p['district'] as String,
        if (p['city'] != null && p['city'] != name) p['city'] as String,
        if (p['state'] != null) p['state'] as String,
        if (p['country'] != null) p['country'] as String,
      ];
      final s = PlaceSuggestion(
        name: name,
        address: addressParts.join(', '),
        longitude: coords.isNotEmpty ? (coords[0] as num).toDouble() : null,
        latitude: coords.length > 1 ? (coords[1] as num).toDouble() : null,
      );
      if (seen.add(s.label)) results.add(s);
    }
    return results;
  }

  Future<List<PlaceSuggestion>> _searchNominatim(String q) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': q,
      'format': 'jsonv2',
      'limit': '6',
      'addressdetails': '1',
      'accept-language': 'pt-BR',
    });
    final res = await _client.get(uri, headers: _headers).timeout(_timeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');

    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
    return list.map((item) {
      final m = (item as Map).cast<String, dynamic>();
      final display = m['display_name'] as String? ?? '';
      final name = (m['name'] as String?)?.isNotEmpty == true
          ? m['name'] as String
          : display.split(',').first;
      final rest = display.startsWith(name)
          ? display.substring(name.length).replaceFirst(RegExp(r'^,\s*'), '')
          : display;
      return PlaceSuggestion(
        name: name,
        address: rest,
        latitude: double.tryParse('${m['lat']}'),
        longitude: double.tryParse('${m['lon']}'),
      );
    }).toList();
  }

  /// Converte coordenadas em endereço (usado na "minha localização" e na Web).
  Future<String?> reverse(double lat, double lng) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': lat.toString(),
        'lon': lng.toString(),
        'format': 'jsonv2',
        'zoom': '18',
        'accept-language': 'pt-BR',
      });
      final res = await _client.get(uri, headers: _headers).timeout(_timeout);
      if (res.statusCode != 200) return null;
      final m = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final a = (m['address'] as Map?)?.cast<String, dynamic>() ?? {};
      final parts = <String>[
        if (m['name'] is String && (m['name'] as String).isNotEmpty) m['name'] as String,
        [a['road'], a['house_number']].whereType<String>().join(', '),
        (a['suburb'] ?? a['neighbourhood'] ?? '') as String,
        (a['city'] ?? a['town'] ?? a['village'] ?? '') as String,
        (a['state'] ?? '') as String,
      ].where((s) => s.isNotEmpty).toList();
      return parts.isEmpty ? m['display_name'] as String? : parts.toSet().join(', ');
    } catch (e) {
      debugPrint('PlaceSearchService.reverse: $e');
      return null;
    }
  }

  /// Busca só a melhor coordenada de um texto (usado ao voltar online).
  Future<PlaceSuggestion?> geocode(String text) async {
    try {
      final r = await search(text);
      return r.isEmpty ? null : r.first;
    } catch (_) {
      return null;
    }
  }

  // ───────────────────────── Recentes (offline) ─────────────────────────

  Future<List<PlaceSuggestion>> getRecent({String filter = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_recentKey) ?? [];
    final f = filter.trim().toLowerCase();
    return raw
        .map((s) {
          try {
            return PlaceSuggestion.fromJson(
              jsonDecode(s) as Map<String, dynamic>,
              recent: true,
            );
          } catch (_) {
            return null;
          }
        })
        .whereType<PlaceSuggestion>()
        .where((p) => f.isEmpty || p.label.toLowerCase().contains(f))
        .toList();
  }

  Future<void> saveRecent(PlaceSuggestion place) async {
    if (place.name.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final current = await getRecent();
    final list = [
      place,
      ...current.where((p) => p.label != place.label),
    ].take(_maxRecent);
    await prefs.setStringList(
      _recentKey,
      list.map((p) => jsonEncode(p.toJson())).toList(),
    );
  }
}
