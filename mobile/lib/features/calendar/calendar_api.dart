import '../../core/api_client.dart';
import '../../core/format.dart';

/// One row on the calendar, from any of five tables. Mirrors CalendarItem in src/types/calendar.ts.
class CalendarItem {
  CalendarItem({
    required this.kind,
    required this.id,
    required this.date,
    required this.time,
    required this.title,
    required this.subtitle,
    required this.link,
    required this.done,
  });

  factory CalendarItem.fromJson(Map<String, dynamic> j) => CalendarItem(
        kind: j['kind'] as String? ?? 'event',
        id: j['id'] as String,
        date: parseDate(j['date'] as String?) ?? today(),
        time: j['time'] as String?,
        title: j['title'] as String? ?? '',
        subtitle: j['subtitle'] as String? ?? '',
        link: j['link'] as String?,
        done: j['done'] as bool? ?? false,
      );

  final String kind; // event | task | project_start | project_deadline | invoice_due
  final String id;
  final DateTime date;
  final String? time; // 'HH:MM', or null for all day
  final String title;
  final String subtitle; // client or project name
  final String? link; // '/projects/<id>' or '/invoices/<id>'; null for events
  final bool done; // task done, project completed, invoice paid
}

/// One of your own events (meetings, calls...), editable. Mirrors CalendarEvent.
class CalendarEvent {
  CalendarEvent({
    required this.id,
    required this.title,
    required this.date,
    required this.time,
    required this.clientId,
    required this.projectId,
    required this.notes,
  });

  factory CalendarEvent.fromJson(Map<String, dynamic> j) => CalendarEvent(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        date: parseDate(j['date'] as String?) ?? today(),
        time: j['time'] as String?,
        clientId: j['clientId'] as String?,
        projectId: j['projectId'] as String?,
        notes: j['notes'] as String? ?? '',
      );

  final String id;
  final String title;
  final DateTime date;
  final String? time;
  final String? clientId;
  final String? projectId;
  final String notes;
}

/// What POST and PUT /api/events take.
class EventInput {
  EventInput({required this.title, required this.date, this.time, this.clientId, this.projectId, this.notes = ''});
  final String title;
  final DateTime date;
  final String? time;
  final String? clientId;
  final String? projectId;
  final String notes;

  Map<String, dynamic> toJson() => {
        'title': title,
        'date': isoDate(date),
        'time': time,
        'clientId': clientId,
        'projectId': projectId,
        'notes': notes,
      };
}

class CalendarRange {
  CalendarRange({required this.items, required this.events});
  final List<CalendarItem> items; // sorted by date, then all-day first, then time
  final List<CalendarEvent> events;
}

/// GET /api/calendar and /api/events.
class CalendarApi {
  CalendarApi(this._api);
  final ApiClient _api;

  /// Everything from [from] to [to], both included. The API allows at most 62 days.
  Future<CalendarRange> range(DateTime from, DateTime to) async {
    final data = await _api.get('/calendar', query: {'from': isoDate(from), 'to': isoDate(to)});
    return CalendarRange(
      items: [for (final i in data['items'] as List) CalendarItem.fromJson(i as Map<String, dynamic>)],
      events: [for (final e in data['events'] as List) CalendarEvent.fromJson(e as Map<String, dynamic>)],
    );
  }

  Future<CalendarEvent> create(EventInput input) async =>
      CalendarEvent.fromJson((await _api.post('/events', input.toJson()))['event'] as Map<String, dynamic>);

  Future<CalendarEvent> update(String id, EventInput input) async =>
      CalendarEvent.fromJson((await _api.put('/events/$id', input.toJson()))['event'] as Map<String, dynamic>);

  Future<void> delete(String id) => _api.delete('/events/$id');
}
