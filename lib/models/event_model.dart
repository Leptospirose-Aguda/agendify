/// Frequências de repetição suportadas.
enum Recurrence {
  daily('daily', 'Todos os dias'),
  weekly('weekly', 'Semanal'),
  biweekly('biweekly', 'Quinzenal'),
  monthly('monthly', 'Mensal');

  const Recurrence(this.value, this.label);
  final String value;
  final String label;

  static Recurrence? fromValue(String? v) {
    for (final r in Recurrence.values) {
      if (r.value == v) return r;
    }
    return null;
  }
}

class EventModel {
  const EventModel({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    this.description,
    this.location,
    this.category,
    this.notes,
    this.isRecurring = false,
    this.recurrence,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String title;
  final DateTime start;
  final DateTime end;
  final String? description;
  final String? location;
  final String? category;
  final String? notes;
  final bool isRecurring;

  /// Frequência quando [isRecurring] é true. Eventos antigos recorrentes
  /// sem frequência salva são tratados como semanais.
  final Recurrence? recurrence;

  /// Coordenadas do local (preenchidas ao escolher uma sugestão do mapa).
  final double? latitude;
  final double? longitude;

  bool get hasCoordinates => latitude != null && longitude != null;

  Duration get duration => end.difference(start);

  Recurrence? get effectiveRecurrence =>
      isRecurring ? (recurrence ?? Recurrence.weekly) : null;

  /// Indica se o evento acontece no [day] informado (considera a recorrência).
  bool occursOn(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final s = DateTime(start.year, start.month, start.day);
    if (d == s) return true;

    final rec = effectiveRecurrence;
    if (rec == null || d.isBefore(s)) return false;

    // Diferença em dias usando UTC para evitar problemas com horário de verão.
    final diff = DateTime.utc(d.year, d.month, d.day)
        .difference(DateTime.utc(s.year, s.month, s.day))
        .inDays;

    switch (rec) {
      case Recurrence.daily:
        return true;
      case Recurrence.weekly:
        return diff % 7 == 0;
      case Recurrence.biweekly:
        return diff % 14 == 0;
      case Recurrence.monthly:
        // Mesmo dia do mês; se o mês não tiver esse dia (ex.: 31), usa o último dia.
        final lastDay = DateTime(d.year, d.month + 1, 0).day;
        final target = s.day > lastDay ? lastDay : s.day;
        return d.day == target;
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'start': start.toIso8601String(),
      'end': end.toIso8601String(),
      'description': description,
      'location': location,
      'category': category,
      'notes': notes,
      'isRecurring': isRecurring,
      'recurrence': isRecurring ? recurrence?.value : null,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  factory EventModel.fromJson(Map<String, dynamic> map) {
    return EventModel(
      id: map['id'] as String,
      title: map['title'] as String,
      start: DateTime.parse(map['start'] as String),
      end: DateTime.parse(map['end'] as String),
      description: map['description'] as String?,
      location: map['location'] as String?,
      category: map['category'] as String?,
      notes: map['notes'] as String?,
      isRecurring: map['isRecurring'] as bool? ?? false,
      recurrence: Recurrence.fromValue(map['recurrence'] as String?),
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
    );
  }

  EventModel copyWith({
    String? title,
    DateTime? start,
    DateTime? end,
    String? location,
    double? latitude,
    double? longitude,
    bool clearCoordinates = false,
  }) {
    return EventModel(
      id: id,
      title: title ?? this.title,
      start: start ?? this.start,
      end: end ?? this.end,
      description: description,
      location: location ?? this.location,
      category: category,
      notes: notes,
      isRecurring: isRecurring,
      recurrence: recurrence,
      latitude: clearCoordinates ? null : (latitude ?? this.latitude),
      longitude: clearCoordinates ? null : (longitude ?? this.longitude),
    );
  }
}
