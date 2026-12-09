import '../../config/db.dart';

abstract class Agenda {
  final String agendaId;
  final String title;
  final DateTime startTime;
  final DateTime endTime;
  final String location;
  final String agendaType;
  final String? meetingUrl;
  final bool isAlertEnabled;
  final bool hasAlertColumn;
  final bool isRepeat;
  final bool hasRepeatColumn;

  Agenda({
    required this.agendaId,
    required this.title,
    required this.startTime,
    required this.endTime,
    required this.location,
    required this.agendaType,
    this.meetingUrl,
    this.isAlertEnabled = true,
    this.hasAlertColumn = true,
    this.isRepeat = false,
    this.hasRepeatColumn = false,
  });

  static bool _alertColumnAvailable = false;
  static bool _meetingUrlColumnAvailable = false;
  static bool _repeatColumnAvailable = false;

  static Future<bool> supportsRepeatColumn({DbTransaction? tx}) async {
    if (_repeatColumnAvailable) return true;
    const sql = '''
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'agenda'
        AND column_name = 'is_repeat'
      LIMIT 1
    ''';
    final res = tx != null ? await tx.query(sql, {}) : await Database.query(sql, {});
    if (res.rows.isNotEmpty) {
      _repeatColumnAvailable = true;
    }
    return _repeatColumnAvailable;
  }

  static bool parseRepeatFlag(dynamic raw, {bool fallback = false}) {
    if (raw == null) return fallback;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    final s = raw.toString().trim().toLowerCase();
    if (s == 'true' || s == '1' || s == 't') return true;
    if (s == 'false' || s == '0' || s == 'f') return false;
    return fallback;
  }

  static Future<bool> supportsAlertColumn({DbTransaction? tx}) async {
    if (_alertColumnAvailable) return true;
    const sql = '''
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'agenda'
        AND column_name = 'is_alert_enabled'
      LIMIT 1
    ''';
    final res = tx != null ? await tx.query(sql, {}) : await Database.query(sql, {});
    if (res.rows.isNotEmpty) {
      _alertColumnAvailable = true;
    }
    return _alertColumnAvailable;
  }

  static Future<bool> supportsMeetingUrlColumn({DbTransaction? tx}) async {
    if (_meetingUrlColumnAvailable) return true;
    const sql = '''
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'agenda'
        AND column_name = 'meeting_url'
      LIMIT 1
    ''';
    final res = tx != null ? await tx.query(sql, {}) : await Database.query(sql, {});
    if (res.rows.isNotEmpty) {
      _meetingUrlColumnAvailable = true;
    }
    return _meetingUrlColumnAvailable;
  }

  static bool parseAlertFlag(dynamic raw) {
    if (raw == null) return true;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    final s = raw.toString().trim().toLowerCase();
    return s != 'false' && s != '0' && s != 'f';
  }

  int getDurationMinutes() {
    return endTime.difference(startTime).inMinutes;
  }

  bool checkConflict(Agenda otherAgenda) {
    return startTime.isBefore(otherAgenda.endTime) && endTime.isAfter(otherAgenda.startTime);
  }
}
