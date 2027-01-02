import 'dart:io' show InternetAddress;
import 'dart:math';

import 'l10n.dart';

/// What a card holds, detected from its link: each kind gets its own icon and colour.
enum LinkKind { none, youtube, music, github, maps, doc, mail, phone, web }

// Punctuation closing the sentence is not part of the link; balanced brackets, as in "/Foo_(bar)", are. "<" and ">" never are.
// An email is only looked for at the start of a word: trying from every letter of a long one takes seconds.
final _urlRe = RegExp(
  r'''\b(https?://|www\.|mailto:|tel:)(\([^\s()<>]*\)|[^\s()<>])*(\([^\s()<>]*\)|[^\s().,;:!?'"»”\]<>])|(?<![\w.+-])[\w.+-]+@[\w-]+(\.[\w-]+)+''',
  caseSensitive: false,
);
final _emailRe = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');
final _phoneRe = RegExp(r'^\+?[\d\s().-]{6,}$');
final _rand = Random();

/// "192.168.1.10" is an address, not a number to call.
bool _isPhone(String s) => _phoneRe.hasMatch(s) && InternetAddress.tryParse(s) == null;

String newId() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rand.nextInt(1 << 32).toRadixString(36)}';

/// Makes a typed link openable: `https://` for bare `www.`, `mailto:` for a bare email.
String? normalizeUrl(String? raw) {
  final url = raw?.trim() ?? '';
  if (url.isEmpty) return null;
  if (RegExp(r'^([a-z][a-z0-9+.-]*://|mailto:|tel:)', caseSensitive: false).hasMatch(url)) return url;
  if (_emailRe.hasMatch(url)) return 'mailto:$url';
  if (_isPhone(url)) return 'tel:${url.replaceAll(RegExp(r'[^\d+]'), '')}';
  return 'https://$url';
}

bool _isHost(String host, List<String> domains) => domains.any((d) => host == d || host.endsWith('.$d'));

LinkKind linkKindOf(String? url) {
  if (url == null || url.isEmpty) return LinkKind.none;
  final u = Uri.tryParse(url);
  final scheme = u?.scheme.toLowerCase() ?? '';
  if (scheme == 'mailto') return LinkKind.mail;
  if (scheme == 'tel') return LinkKind.phone;
  final host = u?.host.toLowerCase() ?? '';
  final path = u?.path.toLowerCase() ?? '';
  if (_isHost(host, ['youtube.com', 'youtu.be'])) return LinkKind.youtube;
  if (_isHost(host, ['spotify.com', 'soundcloud.com', 'music.apple.com', 'bandcamp.com', 'deezer.com'])) return LinkKind.music;
  if (_isHost(host, ['github.com', 'gitlab.com', 'codeberg.org'])) return LinkKind.github;
  if (_isHost(host, ['maps.google.com', 'maps.app.goo.gl', 'openstreetmap.org', 'maps.apple.com']) ||
      (_isHost(host, ['google.com']) && path.startsWith('/maps'))) {
    return LinkKind.maps;
  }
  if (_isHost(host, ['docs.google.com', 'drive.google.com', 'notion.so', 'dropbox.com']) || RegExp(r'\.(pdf|docx?|xlsx?|pptx?|odt|txt|md)$').hasMatch(path)) {
    return LinkKind.doc;
  }
  return LinkKind.web;
}

/// Short readable form of a URL, used as title when only a link is pasted.
String prettyUrl(String url) {
  final u = Uri.tryParse(url);
  if (u != null && (u.scheme == 'mailto' || u.scheme == 'tel')) return u.path;
  if (u == null || u.host.isEmpty) return url;
  final host = u.host.replaceFirst(RegExp(r'^www\.'), '');
  final path = u.path == '/' ? '' : u.path;
  return '$host$path';
}

/// The link as people write it: no `mailto:` or `tel:` in front.
String shownUrl(String url) => url.replaceFirst(RegExp(r'^(mailto|tel):', caseSensitive: false), '');

/// Links, emails and phones inside free text, for highlighting.
Iterable<RegExpMatch> linkMatches(String text) => _urlRe.allMatches(text);

/// Where a task sits inside its group.
enum Section { pending, snoozed, done, trash }

enum Priority { low, mid, high }

String priorityLabel(Priority p) => switch (p) {
  Priority.low => tr('Baja', 'Low'),
  Priority.mid => tr('Media', 'Mid'),
  Priority.high => tr('Alta', 'High'),
};

enum TaskFilter { high, mid, low, optional, required, day, link, note }

/// Choices about one attribute add up (high or mid); different attributes all have to hold.
bool matchesFilters(Task t, Set<TaskFilter> on) {
  bool holds(TaskFilter f) => switch (f) {
    TaskFilter.high => t.priority == Priority.high,
    TaskFilter.mid => t.priority == Priority.mid,
    TaskFilter.low => t.priority == Priority.low,
    TaskFilter.optional => t.optional,
    TaskFilter.required => !t.optional,
    TaskFilter.day => t.day != null,
    TaskFilter.link => t.url != null,
    TaskFilter.note => t.note.isNotEmpty,
  };
  return const [
    [TaskFilter.high, TaskFilter.mid, TaskFilter.low],
    [TaskFilter.optional, TaskFilter.required],
    [TaskFilter.day],
    [TaskFilter.link],
    [TaskFilter.note],
  ].every((attribute) {
    final chosen = attribute.where(on.contains);
    return chosen.isEmpty || chosen.any(holds);
  });
}

class Task {
  Task({
    required this.id,
    required this.title,
    this.url,
    this.note = '',
    this.place,
    this.progress = 0,
    this.day,
    this.doneAt,
    this.snoozed = false,
    this.wakeAt,
    this.deletedAt,
    this.priority,
    this.optional = false,
    required this.createdAt,
  });

  factory Task.create({
    required String title,
    String? url,
    String note = '',
    String? place,
    int progress = 0,
    DateTime? day,
    Priority? priority,
    bool optional = false,
  }) => Task(
    id: newId(),
    title: title,
    url: normalizeUrl(url),
    note: note,
    place: place,
    progress: progress,
    day: day,
    priority: priority,
    optional: optional,
    createdAt: DateTime.now(),
  );

  /// Quick-add parsing: a pasted URL becomes the task's link, the rest its title.
  factory Task.fromInput(String input) {
    final text = input.trim();
    final m = _urlRe.firstMatch(text);
    if (m == null) {
      // 9 to 15 digits: long enough not to be a date, short enough to be a real number.
      final digits = text.replaceAll(RegExp(r'\D'), '').length;
      return Task.create(title: text, url: _isPhone(text) && digits >= 9 && digits <= 15 ? text : null);
    }
    final url = normalizeUrl(m.group(0))!;
    var before = text.substring(0, m.start), after = text.substring(m.end);
    final open = RegExp(r'[(\[<«“]\s*$'), close = RegExp(r'^\s*[)\]>»”]');
    if (open.hasMatch(before) && close.hasMatch(after)) {
      before = before.replaceFirst(open, '');
      after = after.replaceFirst(close, '');
    }
    after = after.replaceFirst(RegExp(r'^[.,;:!?]+(?=\s|$)'), '');
    final title = '$before $after'.replaceAll(RegExp(r'\s+'), ' ').trim();
    return Task.create(title: title.isEmpty ? prettyUrl(url) : title, url: url);
  }

  /// Multiline quick-add: one task per non-empty line, each parsed like [Task.fromInput].
  static List<Task> fromLines(String input) => [
    for (final line in input.split(RegExp(r'\r?\n')))
      if (line.trim().isNotEmpty) Task.fromInput(line),
  ];

  final String id;
  String title;
  String? url;
  String note;

  /// Free-text location ("Calle Mayor 3"); shown highlighted on the card, opens in maps.
  String? place;

  /// Percent done, 0-100 (0 = not tracked). Independent of completing the task.
  int progress;
  DateTime? day;
  DateTime? doneAt;

  /// Hidden from the pending list; comes back at [wakeAt], or stays until moved when that is null.
  bool snoozed;
  DateTime? wakeAt;

  /// When it went to the trash; [doneAt] and the snooze are kept so restoring puts it back.
  DateTime? deletedAt;
  Priority? priority;

  /// Nice to have: marked on the card.
  bool optional;
  final DateTime createdAt;

  bool get done => doneAt != null;
  LinkKind get kind => linkKindOf(url);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    if (url != null) 'url': url,
    if (note.isNotEmpty) 'note': note,
    if (place != null) 'place': place,
    if (progress > 0) 'progress': progress,
    if (day != null) 'day': day!.toIso8601String(),
    if (doneAt != null) 'doneAt': doneAt!.toIso8601String(),
    if (snoozed) 'snoozed': true,
    if (wakeAt != null) 'wakeAt': wakeAt!.toIso8601String(),
    if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
    if (priority != null) 'priority': priority!.name,
    if (optional) 'optional': true,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Task.fromJson(Map<String, dynamic> j) => Task(
    id: j['id'] as String,
    title: j['title'] as String,
    url: j['url'] as String?,
    note: (j['note'] as String?) ?? '',
    place: j['place'] as String?,
    progress: ((j['progress'] as num?) ?? 0).round().clamp(0, 100),
    day: j['day'] == null ? null : DateTime.parse(j['day'] as String),
    doneAt: j['doneAt'] == null ? null : DateTime.parse(j['doneAt'] as String),
    snoozed: j['snoozed'] as bool? ?? false,
    wakeAt: j['wakeAt'] == null ? null : DateTime.parse(j['wakeAt'] as String),
    deletedAt: j['deletedAt'] == null ? null : DateTime.parse(j['deletedAt'] as String),
    priority: Priority.values.asNameMap()[j['priority']],
    optional: j['optional'] as bool? ?? false,
    createdAt: DateTime.parse(j['createdAt'] as String),
  );
}

class Group {
  Group({required this.id, required this.name, this.color = 'blue', this.parent, List<Task>? tasks, List<Task>? snoozed, List<Task>? done, List<Task>? trash})
    : tasks = tasks ?? [],
      snoozed = snoozed ?? [],
      done = done ?? [],
      trash = trash ?? [];

  final String id;
  String name;

  /// Id of the group this one is a subgroup of; null at the top level.
  String? parent;

  /// Key into `groupColors` (theme.dart): the group's dot.
  String color;

  /// Pending tasks, in the user's order.
  final List<Task> tasks;

  final List<Task> snoozed;

  /// Completed tasks, most recently completed first.
  final List<Task> done;

  /// Deleted tasks, most recently deleted first; purged after `AppStore.trashDays`.
  final List<Task> trash;

  List<Task> list(Section s) => switch (s) {
    Section.pending => tasks,
    Section.snoozed => snoozed,
    Section.done => done,
    Section.trash => trash,
  };

  /// Null once [t] is gone for good.
  Section? sectionOf(Task t) {
    for (final s in Section.values) {
      if (list(s).contains(t)) return s;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'color': color,
    if (parent != null) 'parent': parent,
    'tasks': tasks.map((t) => t.toJson()).toList(),
    'snoozed': snoozed.map((t) => t.toJson()).toList(),
    'done': done.map((t) => t.toJson()).toList(),
    'trash': trash.map((t) => t.toJson()).toList(),
  };

  factory Group.fromJson(Map<String, dynamic> j) {
    List<Task> read(String key) => [for (final t in (j[key] as List? ?? [])) Task.fromJson(t as Map<String, dynamic>)];
    return Group(
      id: j['id'] as String,
      name: j['name'] as String,
      color: (j['color'] as String?) ?? 'blue',
      parent: j['parent'] as String?,
      tasks: read('tasks'),
      snoozed: read('snoozed'),
      done: read('done'),
      trash: read('trash'),
    );
  }
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

const _monthsFull = {
  'es': ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'],
  'en': ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
};
const _months = {
  'es': ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'],
  'en': ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
};
const _weekdays = {
  'es': ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'],
  'en': ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
};

/// "diciembre 2026" / "December 2026".
String monthYear(DateTime d) => '${_monthsFull[lang]![d.month - 1]} ${d.year}';

/// "Hoy", "Mañana", "Ayer", or "lunes 21 dic" / "Monday, Dec 21" (year added when not this year).
String dayLabel(DateTime day, {DateTime? now}) {
  final today = now ?? DateTime.now();
  // In UTC every day has 24 hours; the local day the clocks go forward has 23.
  final diff = DateTime.utc(day.year, day.month, day.day).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  if (diff == 0) return tr('Hoy', 'Today');
  if (diff == 1) return tr('Mañana', 'Tomorrow');
  if (diff == -1) return tr('Ayer', 'Yesterday');
  final wd = _weekdays[lang]![day.weekday - 1], mo = _months[lang]![day.month - 1];
  final base = tr('$wd ${day.day} $mo', '$wd, $mo ${day.day}');
  return day.year == today.year ? base : '$base ${day.year}';
}
