class MeetingSchedule {
  String _meetingId;
  String _groupId;
  String _title;
  String? _description;
  DateTime _startTime;
  String _platformLocation;
  String? _meetingUrl;
  bool _isAlertEnabled;

  MeetingSchedule({
    required String meetingId,
    String groupId = '',
    required String title,
    String? description,
    required DateTime startTime,
    required String platformLocation,
    String? meetingUrl,
    bool isAlertEnabled = true,
  })  : _meetingId = meetingId,
        _groupId = groupId,
        _title = title,
        _description = description,
        _startTime = startTime,
        _platformLocation = platformLocation,
        _meetingUrl = meetingUrl,
        _isAlertEnabled = isAlertEnabled;

  factory MeetingSchedule.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is DateTime) return val;
      return DateTime.tryParse(val.toString()) ?? DateTime.now();
    }

    bool parseAlert(dynamic val) {
      if (val == null) return true;
      if (val is bool) return val;
      if (val is num) return val != 0;
      final s = val.toString().trim().toLowerCase();
      return s != 'false' && s != '0' && s != 'f';
    }

    return MeetingSchedule(
      meetingId: json['id_meeting']?.toString() ?? '',
      groupId: json['id_group']?.toString() ?? json['groupId']?.toString() ?? '',
      title: json['meeting_title']?.toString() ?? json['title']?.toString() ?? '',
      description: json['description']?.toString(),
      startTime: parseDate(json['start_time']),
      platformLocation: json['platform_location']?.toString() ?? '',
      meetingUrl: (json['meeting_url'] ?? json['meetingUrl'])?.toString(),
      isAlertEnabled: parseAlert(json['is_alert_enabled'] ?? json['isAlertEnabled']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_meeting': _meetingId,
      'id_group': _groupId,
      'meeting_title': _title,
      'description': _description,
      'start_time': _startTime.toIso8601String(),
      'platform_location': _platformLocation,
      'meeting_url': _meetingUrl,
      'meetingUrl': _meetingUrl,
      'is_alert_enabled': _isAlertEnabled,
      'isAlertEnabled': _isAlertEnabled,
    };
  }

  String get meetingId => _meetingId;
  String get groupId => _groupId;
  String get title => _title;
  String? get description => _description;
  DateTime get startTime => _startTime;
  String get platformLocation => _platformLocation;
  String? get meetingUrl => _meetingUrl;
  bool get isAlertEnabled => _isAlertEnabled;

  set groupId(String val) => _groupId = val;

  String getMeetingDetails() {
    return '$_title pada $_startTime di $_platformLocation';
  }
}
