/// What kind of notification it is.
enum NotifKind {
  /// A daily task: normal notification with sound.
  task,

  /// A deadline: rings like an alarm clock.
  alarm,
}

/// Stable id derived from what the reminder is about, so the same reminder
/// always has the same id and re-planning only touches what changed.
abstract final class NotifIds {
  static const int test = 3;

  static int hashed(String key) {
    var h = 0x811c9dc5; // FNV-1a
    for (final unit in key.codeUnits) {
      h = ((h ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return 100000 + h % 1000000000;
  }
}

class Notif {
  Notif({
    required this.kind,
    required this.title,
    required this.body,
    this.idKey,
    this.id,
    this.at,
  }) : assert(id != null || idKey != null, 'a notification needs an id');

  final NotifKind kind;
  final String title;
  final String body;
  final int? id;
  final String? idKey;

  /// When it should appear (null = right now).
  final DateTime? at;

  int get resolvedId => id ?? NotifIds.hashed(idKey!);

  /// Changes whenever anything about the notification changes.
  String get signature =>
      '${kind.name}|$title|$body|${at?.millisecondsSinceEpoch}';
}
