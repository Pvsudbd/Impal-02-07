import 'dart:convert';
import 'package:flutter/material.dart';
import '../../task/models/tag_repository.dart';
import '../../task/models/task_item_model.dart';
import 'team_member_model.dart';

/// Priority level for team tasks
enum TaskPriority {
  high,
  medium,
  low;

  String get label {
    switch (this) {
      case TaskPriority.high:
        return 'High';
      case TaskPriority.medium:
        return 'Medium';
      case TaskPriority.low:
        return 'Low';
    }
  }
}

/// Model representing a task in the team dashboard
class TeamTaskModel {
  final String id;
  final String title;
  final TaskPriority priority;
  final String assignedTo;
  final String? assignedMemberId;
  final Color assigneeColor;
  final List<Color>? assigneeColors;
  final String timeRange;
  final bool isDone;
  final String? description;
  final DateTime? deadline;
  final String? dueBadge;
  final bool isAlertEnabled;
  final bool isFuzzyAuto;
  final String? rubricComponentId;
  final String? rubricComponentName;
  final int? gradeWeightPercent;
  final List<TaskTagModel> tags;

  const TeamTaskModel({
    required this.id,
    required this.title,
    required this.priority,
    required this.assignedTo,
    this.assignedMemberId,
    required this.assigneeColor,
    this.assigneeColors,
    required this.timeRange,
    this.isDone = false,
    this.description,
    this.deadline,
    this.dueBadge,
    this.isAlertEnabled = true,
    this.isFuzzyAuto = true,
    this.rubricComponentId,
    this.rubricComponentName,
    this.gradeWeightPercent,
    this.tags = const [],
  });

  /// Remaining time until deadline badge (e.g. '5h', '18h', '2d', 'Overdue').
  String get effectiveDueBadge {
    if (deadline != null) {
      final now = DateTime.now();
      final difference = deadline!.difference(now);
      if (difference.isNegative) {
        return 'Overdue';
      }
      if (difference.inDays > 0) {
        return '${difference.inDays}d';
      }
      if (difference.inHours > 0) {
        return '${difference.inHours}h';
      }
      final mins = difference.inMinutes;
      return '${mins > 0 ? mins : 1}m';
    }
    if (dueBadge != null && dueBadge!.trim().isNotEmpty) {
      return dueBadge!.trim();
    }
    switch (priority) {
      case TaskPriority.high:
        return '12h';
      case TaskPriority.medium:
        return '18h';
      case TaskPriority.low:
        return '2d';
    }
  }

  /// Whether this task has an urgent deadline or high priority.
  bool get isUrgent {
    if (priority == TaskPriority.high) return true;
    final badge = effectiveDueBadge.toLowerCase();
    if (badge == 'overdue') return true;
    if (badge.endsWith('h')) {
      final h = int.tryParse(badge.replaceAll('h', '')) ?? 24;
      return h <= 12;
    }
    return false;
  }

  /// Returns the list of colors for assigned members.
  List<Color> get colors {
    if (assigneeColors != null && assigneeColors!.isNotEmpty) {
      return assigneeColors!;
    }
    return [assigneeColor];
  }

  TeamTaskModel copyWith({
    String? id,
    String? title,
    TaskPriority? priority,
    String? assignedTo,
    String? assignedMemberId,
    Color? assigneeColor,
    List<Color>? assigneeColors,
    String? timeRange,
    bool? isDone,
    String? description,
    DateTime? deadline,
    String? dueBadge,
    bool? isAlertEnabled,
    bool? isFuzzyAuto,
    String? rubricComponentId,
    String? rubricComponentName,
    int? gradeWeightPercent,
    bool clearRubric = false,
    List<TaskTagModel>? tags,
  }) {
    return TeamTaskModel(
      id: id ?? this.id,
      title: title ?? this.title,
      priority: priority ?? this.priority,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedMemberId: assignedMemberId ?? this.assignedMemberId,
      assigneeColor: assigneeColor ?? this.assigneeColor,
      assigneeColors: assigneeColors ?? this.assigneeColors,
      timeRange: timeRange ?? this.timeRange,
      isDone: isDone ?? this.isDone,
      description: description ?? this.description,
      deadline: deadline ?? this.deadline,
      dueBadge: dueBadge ?? this.dueBadge,
      isAlertEnabled: isAlertEnabled ?? this.isAlertEnabled,
      isFuzzyAuto: isFuzzyAuto ?? this.isFuzzyAuto,
      rubricComponentId:
          clearRubric ? null : (rubricComponentId ?? this.rubricComponentId),
      rubricComponentName:
          clearRubric ? null : (rubricComponentName ?? this.rubricComponentName),
      gradeWeightPercent:
          clearRubric ? null : (gradeWeightPercent ?? this.gradeWeightPercent),
      tags: tags ?? this.tags,
    );
  }

  /// Creates a [TeamTaskModel] from a backend API map (group_task row).
  factory TeamTaskModel.fromMap(Map<String, dynamic> map) {
    final priorityRaw = (map['priority'] as String? ?? 'MEDIUM').toUpperCase();
    final priority = priorityRaw == 'HIGH'
        ? TaskPriority.high
        : (priorityRaw == 'LOW' ? TaskPriority.low : TaskPriority.medium);

    DateTime? deadline;
    final rawDeadline = map['deadline'];
    if (rawDeadline != null) {
      deadline = DateTime.tryParse(rawDeadline.toString());
    }

    final picName = map['pic_name']?.toString();
    final rawAssignedTo = map['assigned_to']?.toString();
    final rawIdAssignedTo = (map['id_assigned_to'] ?? map['assigned_to_id'])?.toString();

    final assignedName = (picName != null && picName.isNotEmpty)
        ? picName
        : ((rawAssignedTo != null && rawAssignedTo.isNotEmpty)
            ? rawAssignedTo
            : (rawIdAssignedTo ?? ''));

    const tagColors = [
      Color(0xFF778BEB),
      Color(0xFF63CDDA),
      Color(0xFFF3A683),
      Color(0xFF786FA6),
      Color(0xFFE77F67),
    ];
    var rawTags = map['tags'];
    if (rawTags is String && rawTags.trim().startsWith('[')) {
      try {
        rawTags = jsonDecode(rawTags);
      } catch (_) {}
    }
    final parsedTags = <TaskTagModel>[];
    if (rawTags is List) {
      for (final item in rawTags) {
        if (item is String) {
          var label = item.trim();
          if (label.isEmpty) continue;
          if (label.startsWith('{') && label.contains('label:')) {
            final labelMatch = RegExp(r'label:\s*([^,}]+)').firstMatch(label);
            final bgMatch = RegExp(r'background_color:\s*(\d+)').firstMatch(label);
            final fgMatch = RegExp(r'text_color:\s*(\d+)').firstMatch(label);
            final parsedLabel = labelMatch?.group(1)?.trim() ?? '';
            if (parsedLabel.isNotEmpty) {
              final bgInt = int.tryParse(bgMatch?.group(1) ?? '');
              final fgInt = int.tryParse(fgMatch?.group(1) ?? '');
              final matched = TaskTagRepository().findByLabel(parsedLabel);
              parsedTags.add(
                TaskTagModel(
                  label: parsedLabel,
                  backgroundColor: bgInt != null
                      ? Color(bgInt)
                      : (matched?.backgroundColor ?? const Color(0xFF778BEB)),
                  textColor: fgInt != null
                      ? Color(fgInt)
                      : (matched?.textColor ?? const Color(0xFF1E296B)),
                ),
              );
              continue;
            }
          }
          final matched = TaskTagRepository().findByLabel(label);
          if (matched != null) {
            parsedTags.add(matched.toTaskTagModel());
          } else {
            final color = tagColors[label.hashCode.abs() % tagColors.length];
            parsedTags.add(
              TaskTagModel(
                label: label,
                backgroundColor: color.withValues(alpha: 0.22),
                textColor: color,
              ),
            );
          }
        } else if (item is Map) {
          final label = (item['label'] ?? '').toString().trim();
          if (label.isEmpty) continue;
          parsedTags.add(
            TaskTagModel(
              label: label,
              backgroundColor: Color((item['background_color'] as num?)?.toInt() ?? 0xFF778BEB),
              textColor: Color((item['text_color'] as num?)?.toInt() ?? 0xFF1E296B),
            ),
          );
        }
      }
    }

    final rawGradeWeight =
        double.tryParse((map['gradeWeight'] ?? map['grade_weight'] ?? '').toString());
    int? parsedWeightPercent;
    if (rawGradeWeight != null && rawGradeWeight > 0) {
      parsedWeightPercent = rawGradeWeight <= 1.0
          ? (rawGradeWeight * 100).round()
          : rawGradeWeight.round();
    }

    final rawFuzzy = map['isFuzzyAuto'] ?? map['is_fuzzy_auto'];
    final parsedFuzzyAuto = rawFuzzy == null
        ? (parsedWeightPercent != null && parsedWeightPercent > 0)
        : (rawFuzzy == true || rawFuzzy == 1 || rawFuzzy == 'true');

    final rawAlert = map['is_alert_enabled'] ?? map['isAlertEnabled'];
    final parsedAlert = rawAlert == null
        ? true
        : (rawAlert == true || rawAlert == 1 || rawAlert == 'true');

    return TeamTaskModel(
      id: (map['id_group_task'] ?? map['idGroupTask'] ?? '').toString(),
      title: (map['task_title'] ?? map['taskTitle'] ?? map['title'] ?? '').toString(),
      priority: priority,
      assignedTo: assignedName,
      assignedMemberId: rawIdAssignedTo,
      assigneeColor: TeamMemberModel.distinctColorFor(assignedName),
      timeRange: deadline != null
          ? '${deadline.hour.toString().padLeft(2, '0')}:${deadline.minute.toString().padLeft(2, '0')} WIB'
          : '--:-- WIB',
      isDone: (map['is_completed'] == true || map['is_completed'] == 1 || map['is_completed'] == 'true' || map['isCompleted'] == true),
      description: map['description']?.toString(),
      deadline: deadline,
      isAlertEnabled: parsedAlert,
      isFuzzyAuto: parsedFuzzyAuto,
      rubricComponentId:
          (map['rubric_component_id'] ?? map['rubricComponentId'])?.toString(),
      rubricComponentName:
          (map['rubric_component_name'] ?? map['rubricComponentName'])
              ?.toString(),
      gradeWeightPercent: parsedWeightPercent,
      tags: parsedTags,
    );
  }

  /// Converts this model to a map for sending to backend API.
  Map<String, dynamic> toApiMap() {
    return {
      'id_group_task': id,
      'task_title': title,
      'description': description ?? '',
      'deadline': deadline?.toIso8601String() ?? DateTime.now().toIso8601String(),
      'grade_weight': gradeWeightPercent != null ? gradeWeightPercent! / 100.0 : 0.0,
      'is_fuzzy_auto': isFuzzyAuto,
      'is_alert_enabled': isAlertEnabled,
      if (rubricComponentId != null && rubricComponentId!.isNotEmpty)
        'rubric_component_id': rubricComponentId,
      if (rubricComponentName != null && rubricComponentName!.isNotEmpty)
        'rubric_component_name': rubricComponentName,
      'priority': priority.name.toUpperCase(),
      'is_completed': isDone ? 1 : 0,
      if (assignedMemberId != null && assignedMemberId!.trim().isNotEmpty)
        'id_assigned_to': assignedMemberId!.trim(),
      if (assignedTo.trim().isNotEmpty)
        'assigned_to': assignedTo.trim(),
      'tags': tags
          .map(
            (t) => {
              'label': t.label,
              'background_color': t.backgroundColor.toARGB32(),
              'text_color': t.textColor.toARGB32(),
            },
          )
          .toList(),
    };
  }

  /// Helper comparator to sort team tasks by nearest deadline first.
  static int compareTeamTaskDeadlines(TeamTaskModel a, TeamTaskModel b) {
    int getHours(String badge, TaskPriority p) {
      final clean = badge.trim().toLowerCase();
      if (clean == 'overdue') return -1;
      if (clean.endsWith('h')) {
        return int.tryParse(clean.replaceAll('h', '')) ?? 24;
      }
      if (clean.endsWith('d')) {
        return (int.tryParse(clean.replaceAll('d', '')) ?? 1) * 24;
      }
      switch (p) {
        case TaskPriority.high:
          return 12;
        case TaskPriority.medium:
          return 24;
        case TaskPriority.low:
          return 48;
      }
    }

    final aHours = getHours(a.effectiveDueBadge, a.priority);
    final bHours = getHours(b.effectiveDueBadge, b.priority);

    if (aHours != bHours) {
      return aHours.compareTo(bHours);
    }
    if (a.deadline != null && b.deadline != null) {
      return a.deadline!.compareTo(b.deadline!);
    }
    return a.priority.index.compareTo(b.priority.index);
  }
}

