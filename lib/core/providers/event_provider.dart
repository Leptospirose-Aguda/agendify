// lib/core/providers/event_provider.dart
//
// Provider de eventos — ciente do modo offline.
// Relatório Semanal #08 — 24/11/2026

import 'package:flutter/material.dart';
import '../../models/event_model.dart';
import '../../services/event_service.dart';
import '../../services/connectivity_service.dart';
import '../../services/place_search_service.dart';

class EventProvider extends ChangeNotifier {
  EventProvider(this._eventService, this._connectivity) {
    _connectivity.addListener(_onConnectivityChanged);
    loadEvents();
  }

  final EventService _eventService;
  final ConnectivityService _connectivity;

  List<EventModel> _events = [];
  bool _loading = false;

  List<EventModel> get events => _events;
  bool get loading => _loading;
  bool get isOffline => !_connectivity.isOnline;

  void _onConnectivityChanged() {
    // Recarrega quando voltar online (os dados do Firebase têm prioridade)
    if (_connectivity.isOnline) {
      loadEvents();
    }
    notifyListeners();
  }

  Future<void> loadEvents() async {
    _loading = true;
    notifyListeners();
    _events = await _eventService.getEvents();
    _loading = false;
    notifyListeners();
    if (_connectivity.isOnline) _fillMissingCoordinates();
  }

  Future<void> addEvent(EventModel event) async {
    await _eventService.createEvent(event);
    // Otimista: adiciona localmente sem esperar reload completo
    if (!_events.any((e) => e.id == event.id)) {
      _events = [..._events, event];
      _events.sort((a, b) => a.start.compareTo(b.start));
    }
    notifyListeners();
  }

  Future<void> updateEvent(EventModel event) async {
    await _eventService.updateEvent(event);
    _events = _events.map((e) => e.id == event.id ? event : e).toList();
    notifyListeners();
  }

  Future<void> deleteEvent(String eventId) async {
    await _eventService.deleteEvent(eventId);
    _events = _events.where((e) => e.id != eventId).toList();
    notifyListeners();
  }

  bool _geocoding = false;

  /// Ao voltar online: busca no OpenStreetMap as coordenadas dos locais
  /// digitados sem internet (no máximo 5 por vez, 1 por segundo).
  Future<void> _fillMissingCoordinates() async {
    if (_geocoding || !_connectivity.isOnline) return;
    _geocoding = true;
    try {
      final service = PlaceSearchService();
      final pending = _events
          .where((e) => (e.location ?? '').trim().length >= 3 && !e.hasCoordinates)
          .take(5)
          .toList();
      for (final e in pending) {
        if (!_connectivity.isOnline) break;
        final place = await service.geocode(e.location!);
        if (place != null && place.hasCoordinates) {
          await updateEvent(e.copyWith(
            latitude: place.latitude,
            longitude: place.longitude,
          ));
        }
        await Future<void>.delayed(const Duration(milliseconds: 1100));
      }
    } catch (e) {
      debugPrint('EventProvider._fillMissingCoordinates: $e');
    } finally {
      _geocoding = false;
    }
  }

  List<EventModel> getEventsForDay(DateTime day) {
    return _events.where((e) => e.occursOn(day)).toList();
  }

  @override
  void dispose() {
    _connectivity.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
