import 'dart:math';

/// How a task's link is shown: each kind gets its own icon and accent colour.
enum LinkKind { none, youtube, web }

final _urlRe = RegExp(r'(https?://|www\.)[^\s]+', caseSensitive: false);
final _rand = Random();

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rand.nextInt(1 << 32).toRadixString(36)}';

/// Adds `https://` to bare `www.` links so they can be opened.
String? normalizeUrl(String? raw) {
  final url = raw?.trim() ?? '';
  if (url.isEmpty) return null;
  if (RegExp(r'^[a-z][a-z0-9+.-]*://', caseSensitive: false).hasMatch(url)) return url;
  return 'https://$url';
}

LinkKind linkKindOf(String? url) {
  if (url == null || url.isEmpty) return LinkKind.none;
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  if (host == 'youtu.be' || host == 'youtube.com' || host.endsWith('.youtube.com')) {
    return LinkKind.youtube;
  }
  return LinkKind.web;
}

/// Short readable form of a URL, used as title when only a link is pasted.
String prettyUrl(String url) {
  final u = Uri.tryParse(url);
  if (u == null || u.host.isEmpty) return url;
  final host = u.host.replaceFirst(RegExp(r'^www\.'), '');
  final path = u.path == '/' ? '' : u.path;
  return '$host$path';
}

class Task {
  Task({
    required this.id,
    required this.title,
    this.url,
    this.note = '',
    this.day,
    this.doneAt,
    required this.createdAt,
  });

  factory Task.create({required String title, String? url, String note = '', DateTime? day}) =>
      Task(id: newId(), title: title, url: normalizeUrl(url), note: note, day: day, createdAt: DateTime.now());

  /// Quick-add parsing: a pasted URL becomes the task's link, the rest its title.
  factory Task.fromInput(String input) {
    final text = input.trim();
    final m = _urlRe.firstMatch(text);
    if (m == null) return Task.create(title: text);
    final url = normalizeUrl(m.group(0))!;
    final title = (text.substring(0, m.start) + text.substring(m.end)).trim();
    return Task.create(title: title.isEmpty ? prettyUrl(url) : title, url: url);
  }

  final String id;
  String title;
  String? url;
  String note;
  DateTime? day;
  DateTime? doneAt;
  final DateTime createdAt;

  bool get done => doneAt != null;
  LinkKind get kind => linkKindOf(url);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (url != null) 'url': url,
        if (note.isNotEmpty) 'note': note,
        if (day != null) 'day': day!.toIso8601String(),
        if (doneAt != null) 'doneAt': doneAt!.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'] as String,
        title: j['title'] as String,
        url: j['url'] as String?,
        note: (j['note'] as String?) ?? '',
        day: j['day'] == null ? null : DateTime.parse(j['day'] as String),
        doneAt: j['doneAt'] == null ? null : DateTime.parse(j['doneAt'] as String),
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class Group {
  Group({required this.id, required this.name, this.color = 'blue', List<Task>? tasks, List<Task>? done})
      : tasks = tasks ?? [],
        done = done ?? [];

  final String id;
  String name;
  /// Key into `groupColors` (theme.dart): the group's dot.
  String color;

  /// Pending tasks, in the user's order.
  final List<Task> tasks;

  /// Completed tasks, most recently completed first.
  final List<Task> done;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'done': done.map((t) => t.toJson()).toList(),
      };

  factory Group.fromJson(Map<String, dynamic> j) => Group(
        id: j['id'] as String,
        name: j['name'] as String,
        color: (j['color'] as String?) ?? 'blue',
        tasks: [for (final t in (j['tasks'] as List? ?? [])) Task.fromJson(t as Map<String, dynamic>)],
        done: [for (final t in (j['done'] as List? ?? [])) Task.fromJson(t as Map<String, dynamic>)],
      );
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

const _monthsFull = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

/// "diciembre 2026".
String monthYear(DateTime d) => '${_monthsFull[d.month - 1]} ${d.year}';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

/// "Hoy", "Mañana", "Ayer", or "lunes 21 dic" (year added when not this year).
String dayLabel(DateTime day, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  final diff = dateOnly(day).difference(today).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == 1) return 'Mañana';
  if (diff == -1) return 'Ayer';
  final base = '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';
  return day.year == today.year ? base : '$base ${day.year}';
}
