import 'package:flutter/material.dart';

/// Priority levels for a task.
enum TaskPriorityLevel {
  high,
  medium,
  low;

  String get label {
    switch (this) {
      case TaskPriorityLevel.high:
        return 'High';
      case TaskPriorityLevel.medium:
        return 'Medium';
      case TaskPriorityLevel.low:
        return 'Low';
    }
  }

  Color get badgeBg {
    switch (this) {
      case TaskPriorityLevel.high:
        return const Color(0xFFFF5E4D);
      case TaskPriorityLevel.medium:
        return const Color(0xFFFBBF24);
      case TaskPriorityLevel.low:
        return const Color(0xFF6EE7B7);
    }
  }

  Color get badgeText {
    switch (this) {
      case TaskPriorityLevel.high:
        return Colors.white;
      case TaskPriorityLevel.medium:
        return const Color(0xFF1F2937);
      case TaskPriorityLevel.low:
        return const Color(0xFF064E3B);
    }
  }

  static TaskPriorityLevel fromString(String value) {
    final lower = value.trim().toLowerCase();
    if (lower.contains('high')) return TaskPriorityLevel.high;
    if (lower.contains('medium') || lower.contains('med')) return TaskPriorityLevel.medium;
    return TaskPriorityLevel.low;
  }
}

/// Visual tag / category badge on task cards.
class TaskTagModel {
  final String label;
  final Color backgroundColor;
  final Color textColor;

  const TaskTagModel({
    required this.label,
    required this.backgroundColor,
    this.textColor = Colors.white,
  });
}

/// Rich domain model representing a single task in IMPAL Task Manager.
///
/// Designed to support both collapsed summaries in the task list
/// and the detailed expanded view ("card nya memanjang").
class TaskItemModel {
  final String id;
  final String title;
  final TaskPriorityLevel priority;
  final String durationBadge; // e.g. '12h', '13h', '20h'
  final Color durationBadgeColor;
  final Color durationTextColor;
  final String? subtitle; // e.g. 'Team members' or 'Membuat video perkenalan'
  final String? teamName; // e.g. 'Kelompok IMPAL'
  final DateTime deadlineDate;
  final String formattedDeadline; // e.g. 'Sat 11 Oct 2026, 23: 59 WIB'
  final List<Color> memberAvatars;
  final int? progressPercent; // e.g. 98 -> 98% circular ring
  final List<TaskTagModel> tags;
  final List<String> groupMembers;
  final String course;
  final String dateCreated;
  final String centroidDefuzzification;
  final String centroidScale;
  final String warningNotice;
  final String notes;
  final bool isAutomaticWeight;
  final bool isAssignedToUser;
  final bool isCollegeTask;
  final bool isAlertEnabled;
  final bool isCompleted;
  final String? rubricCourseId;
  final String? rubricComponentId;
  final String? rubricComponentName;
  final int? gradeWeightPercent;

  const TaskItemModel({
    required this.id,
    required this.title,
    this.priority = TaskPriorityLevel.high,
    this.durationBadge = '12h',
    this.durationBadgeColor = const Color(0xFF5B93FF),
    this.durationTextColor = Colors.white,
    this.subtitle,
    this.teamName,
    required this.deadlineDate,
    required this.formattedDeadline,
    this.memberAvatars = const [],
    this.progressPercent,
    this.tags = const [],
    this.groupMembers = const [],
    this.course = 'SSIF-04-REG • Software Testing & Implementation',
    this.dateCreated = 'Monday, 30 Sep 2026',
    this.centroidDefuzzification = 'z* = 28.6',
    this.centroidScale = 'scale(0-100)',
    this.warningNotice = '*This task is asigned to you, and you can’t delete',
    this.notes = '',
    this.isAutomaticWeight = true,
    this.isAssignedToUser = true,
    this.isCollegeTask = true,
    this.isAlertEnabled = true,
    this.isCompleted = false,
    this.rubricCourseId,
    this.rubricComponentId,
    this.rubricComponentName,
    this.gradeWeightPercent,
  });

  String get priorityLabel {
    switch (priority) {
      case TaskPriorityLevel.high:
        return 'High';
      case TaskPriorityLevel.medium:
        return 'Medium';
      case TaskPriorityLevel.low:
        return 'Low';
    }
  }

  Color get priorityBadgeColor {
    switch (priority) {
      case TaskPriorityLevel.high:
        return const Color(0xFFFF5E4D);
      case TaskPriorityLevel.medium:
        return const Color(0xFFFBBF24);
      case TaskPriorityLevel.low:
        return const Color(0xFF6EE7B7);
    }
  }

  Color get priorityTextColor {
    switch (priority) {
      case TaskPriorityLevel.high:
        return Colors.white;
      case TaskPriorityLevel.medium:
        return const Color(0xFF1F2937);
      case TaskPriorityLevel.low:
        return const Color(0xFF064E3B);
    }
  }

  bool get isTeamTask =>
      (teamName != null && teamName!.trim().isNotEmpty) ||
      memberAvatars.isNotEmpty ||
      tags.any((t) {
        final l = t.label.trim().toLowerCase();
        return l == 'kelompok' || l == 'team' || l == 'group';
      }) ||
      groupMembers.length > 1;

  /// Whether this task has passed its submission deadline.
  bool get isOverdue {
    if (durationBadge.toLowerCase() == 'overdue') return true;
    final now = DateTime.now();
    return deadlineDate.isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Effective team or group name displayed under the title on Task Page.
  String get effectiveTeamName {
    if (teamName != null && teamName!.trim().isNotEmpty) {
      return teamName!.trim();
    }
    if (course.toLowerCase().contains('impal')) {
      return 'Kelompok IMPAL';
    }
    return 'Kelompok IMPAL';
  }

  /// Formats a DateTime into standardized UI format (e.g. 'Sat 11 Oct 2026, 23: 59 WIB').
  /// Computes remaining time badge and color from [deadline] vs [now].
  static ({String label, Color bgColor, Color textColor}) computeDueBadge(
    DateTime deadline, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final diff = deadline.difference(ref);
    if (diff.isNegative) {
      return (
        label: 'Overdue',
        bgColor: const Color(0xFFFF7D65),
        textColor: Colors.white,
      );
    }
    final totalMinutes = diff.inMinutes;
    final String label;
    if (totalMinutes < 60) {
      label = '${totalMinutes > 0 ? totalMinutes : 1}m';
    } else if (diff.inHours < 24) {
      label = '${diff.inHours}h';
    } else {
      label = '${diff.inDays}d';
    }
    final isUrgent = diff.inHours <= 12;
    return (
      label: label,
      bgColor: isUrgent ? const Color(0xFFFF7D65) : const Color(0xFF5B93FF),
      textColor: Colors.white,
    );
  }

  static String formatDeadlineDateTime(DateTime dt) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final dayName = days[dt.weekday - 1];
    final monthName = months[dt.month - 1];
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$dayName ${dt.day} $monthName ${dt.year}, $h: $m WIB';
  }

  static final RegExp _gradeTagSuffixRegex = RegExp(r'\(\d+%\)$');

  /// Deserializes a backend JSON Map (from GET /api/task or POST /api/task) into TaskItemModel.
  factory TaskItemModel.fromBackendJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is DateTime) return val;
      return DateTime.tryParse(val.toString()) ?? DateTime.now();
    }

    final id = json['id_task']?.toString() ?? json['id']?.toString() ?? '';
    final title = json['task_title']?.toString() ?? json['title']?.toString() ?? 'Untitled Task';
    final course = json['course_code']?.toString() ?? json['course']?.toString() ?? '';
    final notes = json['description']?.toString() ?? json['notes']?.toString() ?? '';
    final dt = parseDate(json['deadline']);
    final isCompleted = json['is_completed'] == 1 || json['is_completed'] == true;
    final isAutomaticWeight = json['is_fuzzy_auto'] != false && json['is_fuzzy_auto'] != 0;
    final priority = TaskPriorityLevel.fromString(json['priority']?.toString() ?? 'medium');

    final computedDue = computeDueBadge(dt);
    final isPastDeadline = computedDue.label == 'Overdue';
    final durationBadge = computedDue.label;
    final durationBadgeColor = computedDue.bgColor;

    final tags = <TaskTagModel>[
      if (course.isNotEmpty)
        TaskTagModel(
          label: course.length > 20 ? course.substring(0, 20) : course,
          backgroundColor: const Color(0xFF786FA6),
          textColor: Colors.white,
        ),
    ];

    final rawCustomTags = json['tags'];
    if (rawCustomTags is List) {
      for (final item in rawCustomTags) {
        if (item is Map) {
          final label = (item['label'] ?? '').toString().trim();
          if (label.isEmpty) continue;
          final already = tags.any((t) => t.label.toLowerCase() == label.toLowerCase());
          if (!already) {
            final isGradeTag = _gradeTagSuffixRegex.hasMatch(label);
            tags.add(
              TaskTagModel(
                label: label,
                backgroundColor: isGradeTag
                    ? const Color(0xFF5B93FF)
                    : Color((item['background_color'] as num?)?.toInt() ?? 0xFF778BEB),
                textColor: isGradeTag
                    ? Colors.white
                    : Color((item['text_color'] as num?)?.toInt() ?? 0xFF1E296B),
              ),
            );
          }
        }
      }
    }

    final score = (json['priority_score'] as num?)?.toDouble() ?? 0.0;
    final centroidStr = isPastDeadline
        ? 'N/A (Overdue)'
        : (score > 0.0 ? 'z* = ${score.toStringAsFixed(1)}' : 'z* = 32.4');
    final gradeWeight = (json['grade_weight'] as num?)?.round();
    final rawAlert = json['is_alert_enabled'] ?? json['isAlertEnabled'];
    final isAlertEnabled = rawAlert == null
        ? true
        : (rawAlert == true || rawAlert == 1 || rawAlert == 'true');
    final rubricCourseId =
        (json['rubric_course_id'] ?? json['rubricCourseId'])?.toString();
    final rubricComponentId =
        (json['rubric_component_id'] ?? json['rubricComponentId'])?.toString();
    final rubricComponentName =
        (json['rubric_component_name'] ?? json['rubricComponentName'])
            ?.toString();

    return TaskItemModel(
      id: id,
      title: title,
      priority: priority,
      durationBadge: durationBadge,
      durationBadgeColor: durationBadgeColor,
      durationTextColor: Colors.white,
      deadlineDate: dt,
      formattedDeadline: formatDeadlineDateTime(dt),
      tags: tags,
      course: course,
      notes: notes,
      isAutomaticWeight: isAutomaticWeight,
      isAlertEnabled: isAlertEnabled,
      isCompleted: isCompleted,
      isCollegeTask: course.isNotEmpty ||
          tags.any((t) => t.label.trim().toLowerCase() == 'college'),
      centroidDefuzzification: centroidStr,
      centroidScale: 'scale(0-100)',
      warningNotice: '*This task is assigned to you',
      dateCreated: 'Created',
      rubricCourseId: rubricCourseId,
      rubricComponentId: rubricComponentId,
      rubricComponentName: rubricComponentName,
      gradeWeightPercent: gradeWeight,
    );
  }

  /// Serializes TaskItemModel into backend compatible JSON payload.
  Map<String, dynamic> toBackendJson() {
    final trimmedCourse = course.trim();
    final safeCourse = trimmedCourse.length > 100
        ? trimmedCourse.substring(0, 100)
        : trimmedCourse;
    return {
      'id_task': id,
      'task_title': title,
      'description': notes,
      'course_code': safeCourse,
      'deadline': deadlineDate.toIso8601String(),
      'priority': priority.label.toUpperCase(),
      'is_fuzzy_auto': isAutomaticWeight,
      'is_completed': isCompleted,
      'is_alert_enabled': isAlertEnabled,
      if (rubricCourseId != null && rubricCourseId!.isNotEmpty)
        'rubric_course_id': rubricCourseId,
      if (rubricComponentId != null && rubricComponentId!.isNotEmpty)
        'rubric_component_id': rubricComponentId,
      if (rubricComponentName != null && rubricComponentName!.isNotEmpty)
        'rubric_component_name': rubricComponentName,
      'grade_weight': (gradeWeightPercent != null ? gradeWeightPercent!.toDouble() : 0.0),
      'tags': tags
          .map((t) {
            final trimmedLabel = t.label.trim();
            final safeLabel = trimmedLabel.length > 32
                ? trimmedLabel.substring(0, 32)
                : trimmedLabel;
            return {
              'label': safeLabel,
              'background_color': t.backgroundColor.toARGB32(),
              'text_color': t.textColor.toARGB32(),
            };
          })
          .where((m) => (m['label'] as String).isNotEmpty)
          .toList(),
    };
  }

  TaskItemModel copyWith({
    String? id,
    String? title,
    TaskPriorityLevel? priority,
    String? durationBadge,
    Color? durationBadgeColor,
    Color? durationTextColor,
    String? subtitle,
    String? teamName,
    DateTime? deadlineDate,
    String? formattedDeadline,
    List<Color>? memberAvatars,
    int? progressPercent,
    List<TaskTagModel>? tags,
    List<String>? groupMembers,
    String? course,
    String? dateCreated,
    String? centroidDefuzzification,
    String? centroidScale,
    String? warningNotice,
    String? notes,
    bool? isAutomaticWeight,
    bool? isAssignedToUser,
    bool? isCollegeTask,
    bool? isAlertEnabled,
    bool? isCompleted,
    String? rubricCourseId,
    String? rubricComponentId,
    String? rubricComponentName,
    int? gradeWeightPercent,
  }) {
    return TaskItemModel(
      id: id ?? this.id,
      title: title ?? this.title,
      priority: priority ?? this.priority,
      durationBadge: durationBadge ?? this.durationBadge,
      durationBadgeColor: durationBadgeColor ?? this.durationBadgeColor,
      durationTextColor: durationTextColor ?? this.durationTextColor,
      subtitle: subtitle ?? this.subtitle,
      teamName: teamName ?? this.teamName,
      deadlineDate: deadlineDate ?? this.deadlineDate,
      formattedDeadline: formattedDeadline ?? this.formattedDeadline,
      memberAvatars: memberAvatars ?? this.memberAvatars,
      progressPercent: progressPercent ?? this.progressPercent,
      tags: tags ?? this.tags,
      groupMembers: groupMembers ?? this.groupMembers,
      course: course ?? this.course,
      dateCreated: dateCreated ?? this.dateCreated,
      centroidDefuzzification:
          centroidDefuzzification ?? this.centroidDefuzzification,
      centroidScale: centroidScale ?? this.centroidScale,
      warningNotice: warningNotice ?? this.warningNotice,
      notes: notes ?? this.notes,
      isAutomaticWeight: isAutomaticWeight ?? this.isAutomaticWeight,
      isAssignedToUser: isAssignedToUser ?? this.isAssignedToUser,
      isCollegeTask: isCollegeTask ?? this.isCollegeTask,
      isAlertEnabled: isAlertEnabled ?? this.isAlertEnabled,
      isCompleted: isCompleted ?? this.isCompleted,
      rubricCourseId: rubricCourseId ?? this.rubricCourseId,
      rubricComponentId: rubricComponentId ?? this.rubricComponentId,
      rubricComponentName: rubricComponentName ?? this.rubricComponentName,
      gradeWeightPercent: gradeWeightPercent ?? this.gradeWeightPercent,
    );
  }

  /// Helper comparator to sort tasks by priority (High -> Medium -> Low)
  /// and then by nearest deadline first.
  static int compareTaskDeadlines(TaskItemModel a, TaskItemModel b) {
    final priorityCmp = a.priority.index.compareTo(b.priority.index);
    if (priorityCmp != 0) return priorityCmp;

    int getHours(String badge, TaskPriorityLevel p) {
      final clean = badge.trim().toLowerCase();
      if (clean == 'overdue') return -1;
      if (clean.endsWith('m')) return 0;
      if (clean.endsWith('h')) {
        return int.tryParse(clean.replaceAll('h', '')) ?? 24;
      }
      if (clean.endsWith('d')) {
        return (int.tryParse(clean.replaceAll('d', '')) ?? 1) * 24;
      }
      switch (p) {
        case TaskPriorityLevel.high:
          return 12;
        case TaskPriorityLevel.medium:
          return 24;
        case TaskPriorityLevel.low:
          return 48;
      }
    }

    final aHours = getHours(a.durationBadge, a.priority);
    final bHours = getHours(b.durationBadge, b.priority);

    if (aHours != bHours) {
      return aHours.compareTo(bHours);
    }

    final dateCmp = a.deadlineDate.compareTo(b.deadlineDate);
    if (dateCmp != 0) return dateCmp;

    final titleCmp =
        a.title.trim().toLowerCase().compareTo(b.title.trim().toLowerCase());
    if (titleCmp != 0) return titleCmp;

    return a.id.compareTo(b.id);
  }

  /// Default mock tasks reflecting the exact Figma design screenshots.
  static List<TaskItemModel> get defaultTasks => [
        TaskItemModel(
          id: 'task_1',
          title: 'AI System Final Project',
          teamName: 'Kelompok IMPAL',
          priority: TaskPriorityLevel.high,
          durationBadge: '12h',
          durationBadgeColor: const Color(0xFF5B93FF),
          durationTextColor: Colors.white,
          deadlineDate: DateTime(2026, 10, 11, 23, 59),
          formattedDeadline: 'Sat 11 Oct 2026, 23: 59 WIB',
          memberAvatars: const [
            Color(0xFFF3A683),
            Color(0xFF786FA6),
            Color(0xFF63CDDA),
          ],
          progressPercent: 98,
          tags: const [
            TaskTagModel(
              label: 'Team',
              backgroundColor: Color(0xFF786FA6),
              textColor: Color(0xFF4A3C8C),
            ),
            TaskTagModel(
              label: 'Code',
              backgroundColor: Color(0xFF778BEB),
              textColor: Color(0xFF4056C0),
            ),
          ],
          groupMembers: const [
            'Andi sukamoto (Leader)',
            'Rayya Gemintang Nusasntarra',
            'Kafi Rijal Perkasa Situmorang',
            'Jarvis (You)',
          ],
          course: 'SSIF-04-REG • Software Testing & Implementation',
          dateCreated: 'Monday, 30 Sep 2026',
          centroidDefuzzification: 'z* = 28.6',
          centroidScale: 'scale(0-100)',
          warningNotice: '*This task is asigned to you, and you can’t delete',
          notes: 'Implementation of Mamdani fuzzy inference system in AI prediction model.',
          isAutomaticWeight: true,
          isAssignedToUser: true,
        ),
        TaskItemModel(
          id: 'task_2',
          title: 'Linguistics Presentation Video',
          priority: TaskPriorityLevel.medium,
          durationBadge: '13h',
          durationBadgeColor: const Color(0xFF5B93FF),
          durationTextColor: Colors.white,
          subtitle: 'Introduction video presentation',
          deadlineDate: DateTime(2026, 10, 11, 23, 59),
          formattedDeadline: 'Sat 11 Oct 2026, 23: 59 WIB',
          memberAvatars: const [],
          progressPercent: null,
          tags: const [
            TaskTagModel(
              label: 'Personal',
              backgroundColor: Color(0xFF786FA6),
              textColor: Color(0xFF4A3C8C),
            ),
            TaskTagModel(
              label: 'Video',
              backgroundColor: Color(0xFF63CDDA),
              textColor: Color(0xFF1C636D),
            ),
          ],
          groupMembers: const [
            'Personal Task • Jarvis',
          ],
          course: 'LING-02 • Linguistics & Communication',
          dateCreated: 'Tuesday, 01 Oct 2026',
          centroidDefuzzification: 'z* = 45.2',
          centroidScale: 'scale(0-100)',
          warningNotice: '*This task is asigned to you, and you can’t delete',
          notes: 'Formal presentation recording (duration 3-5 minutes).',
          isAutomaticWeight: false,
          isCollegeTask: false,
        ),
        TaskItemModel(
          id: 'task_3',
          title: 'Paragraph Text Analysis',
          teamName: 'Kelompok IMPAL',
          priority: TaskPriorityLevel.medium,
          durationBadge: '20h',
          durationBadgeColor: const Color(0xFFFF7D65),
          durationTextColor: Colors.white,
          deadlineDate: DateTime(2026, 10, 15, 23, 59),
          formattedDeadline: 'Wed 15 Oct 2026, 23: 59 WIB',
          memberAvatars: const [
            Color(0xFFF3A683),
            Color(0xFF778BEB),
          ],
          progressPercent: null,
          tags: const [
            TaskTagModel(
              label: 'Team',
              backgroundColor: Color(0xFF786FA6),
              textColor: Color(0xFF4A3C8C),
            ),
            TaskTagModel(
              label: 'Analysis',
              backgroundColor: Color(0xFF778BEB),
              textColor: Color(0xFF4056C0),
            ),
          ],
          groupMembers: const [
            'Andi sukamoto (Leader)',
            'Kafi Rijal Perkasa Situmorang',
          ],
          course: 'LING-02 • Linguistics & Communication',
          dateCreated: 'Wednesday, 02 Oct 2026',
          centroidDefuzzification: 'z* = 18.4',
          centroidScale: 'scale(0-100)',
          warningNotice: '*This task is asigned to you, and you can’t delete',
          notes: 'Analysis of deductive and inductive paragraph structures in editorial articles.',
          isAutomaticWeight: true,
          isAssignedToUser: false,
        ),
        TaskItemModel(
          id: 'task_4',
          title: 'Mobile App Testing Report',
          priority: TaskPriorityLevel.high,
          durationBadge: '6h',
          durationBadgeColor: const Color(0xFF5B93FF),
          durationTextColor: Colors.white,
          subtitle: 'Unit testing & widget test coverage',
          deadlineDate: DateTime(2026, 10, 11, 18, 00),
          formattedDeadline: 'Sat 11 Oct 2026, 18: 00 WIB',
          memberAvatars: const [],
          progressPercent: null,
          tags: const [
            TaskTagModel(
              label: 'College',
              backgroundColor: Color(0xFF786FA6),
              textColor: Color(0xFF4A3C8C),
            ),
            TaskTagModel(
              label: 'Testing',
              backgroundColor: Color(0xFFFF7D65),
              textColor: Color(0xFF991B1B),
            ),
          ],
          groupMembers: const [
            'Personal Task • Jarvis',
          ],
          course: 'SSIF-04-REG • Software Testing & Implementation',
          dateCreated: 'Monday, 07 Oct 2026',
          centroidDefuzzification: 'z* = 87.5',
          centroidScale: 'scale(0-100)',
          warningNotice: '*This task is assigned to you, and you can’t delete',
          notes: 'Execute widget test suite and collect coverage reports.',
          isAutomaticWeight: true,
          isCollegeTask: true,
        ),
        TaskItemModel(
          id: 'task_5',
          title: 'Academic Advisory Consultation',
          priority: TaskPriorityLevel.low,
          durationBadge: '2d',
          durationBadgeColor: const Color(0xFF5B93FF),
          durationTextColor: Colors.white,
          subtitle: 'Semester study plan discussion',
          deadlineDate: DateTime(2026, 10, 13, 14, 00),
          formattedDeadline: 'Mon 13 Oct 2026, 14: 00 WIB',
          memberAvatars: const [],
          progressPercent: null,
          tags: const [
            TaskTagModel(
              label: 'Personal',
              backgroundColor: Color(0xFF786FA6),
              textColor: Color(0xFF4A3C8C),
            ),
            TaskTagModel(
              label: 'Advising',
              backgroundColor: Color(0xFF6EE7B7),
              textColor: Color(0xFF064E3B),
            ),
          ],
          groupMembers: const [
            'Personal Task • Jarvis',
          ],
          course: 'ADVISING • Faculty of Informatics',
          dateCreated: 'Tuesday, 08 Oct 2026',
          centroidDefuzzification: 'z* = 12.0',
          centroidScale: 'scale(0-100)',
          warningNotice: '*This task is assigned to you, and you can’t delete',
          notes: 'Prepare transcript and draft curriculum plan for consultation.',
          isAutomaticWeight: false,
          isCollegeTask: false,
        ),
        TaskItemModel(
          id: 'task_figma',
          title: 'IMPAL Figma Design',
          priority: TaskPriorityLevel.medium,
          durationBadge: '6d',
          durationBadgeColor: const Color(0xFF5B93FF),
          durationTextColor: Colors.white,
          subtitle: 'Create team UI page',
          deadlineDate: DateTime(2026, 10, 11, 23, 59),
          formattedDeadline: 'Sat 11 Oct 2026, 23: 59 WIB',
          memberAvatars: const [],
          progressPercent: null,
          tags: const [
            TaskTagModel(
              label: 'Personal',
              backgroundColor: Color(0xFF778BEB),
              textColor: Color(0xFF2E3E8C),
            ),
            TaskTagModel(
              label: 'Figma',
              backgroundColor: Color(0xFF778BEB),
              textColor: Color(0xFF2E3E8C),
            ),
          ],
          groupMembers: const [
            'Personal Task • Jarvis',
          ],
          course: 'SSIF-04-REG • Software Testing & Implementation',
          dateCreated: 'Tuesday, 01 Oct 2026',
          centroidDefuzzification: 'z* = 34.2',
          centroidScale: 'scale(0-100)',
          warningNotice: '*This task is assigned to you, and you can’t delete',
          notes: 'Figma mockups for team and task pages.',
          isAutomaticWeight: false,
          isCollegeTask: false,
        ),
        TaskItemModel(
          id: 'task_frontend',
          title: 'IMPAL Frontend Slicing',
          priority: TaskPriorityLevel.low,
          durationBadge: '17d',
          durationBadgeColor: const Color(0xFF5B93FF),
          durationTextColor: Colors.white,
          subtitle: 'Dashboard UI implementation',
          deadlineDate: DateTime(2026, 10, 11, 23, 59),
          formattedDeadline: 'Sat 11 Oct 2026, 23: 59 WIB',
          memberAvatars: const [],
          progressPercent: null,
          tags: const [
            TaskTagModel(
              label: 'Personal',
              backgroundColor: Color(0xFF778BEB),
              textColor: Color(0xFF2E3E8C),
            ),
            TaskTagModel(
              label: 'Code',
              backgroundColor: Color(0xFF63CDDA),
              textColor: Color(0xFF1C636D),
            ),
          ],
          groupMembers: const [
            'Personal Task • Jarvis',
          ],
          course: 'SSIF-04-REG • Software Testing & Implementation',
          dateCreated: 'Thursday, 03 Oct 2026',
          centroidDefuzzification: 'z* = 19.8',
          centroidScale: 'scale(0-100)',
          warningNotice: '*This task is assigned to you, and you can’t delete',
          notes: 'Flutter frontend slicing for dashboard.',
          isAutomaticWeight: false,
          isCollegeTask: false,
        ),
      ];
}

