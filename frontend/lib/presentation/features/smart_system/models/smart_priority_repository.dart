import 'dart:async';
import 'package:flutter/material.dart';
import '../../profile/models/user_profile_model.dart';
import '../../task/models/task_item_model.dart';
import '../../task/models/task_repository.dart';
import '../../team/models/team_repository.dart';
import '../../team/models/team_task_repository.dart';
import 'course_rubric_model.dart';
import 'course_rubric_repository.dart';
import 'smart_priority_model.dart';

class SmartPriorityRepository extends ChangeNotifier {
  static final SmartPriorityRepository instance =
      SmartPriorityRepository._internal();
  factory SmartPriorityRepository() => instance;

  SmartPriorityRepository._internal() {
    _rebuildItems();
    UserProfileRepository().addListener(notifyListeners);
    CourseRubricRepository().addListener(_onSourceChanged);
    TaskRepository().addListener(_onSourceChanged);
    TeamTaskRepository().addListener(_onSourceChanged);
    TeamRepository().teamsNotifier.addListener(_onSourceChanged);
  }

  late List<SmartPriorityModel> _items;
  String? _currentUserId;
  bool _rebuildScheduled = false;

  List<SmartPriorityModel> get items => List.unmodifiable(_items);

  SmartPriorityModel? get topPriority =>
      _items.isNotEmpty ? _items.first : null;

  bool get isEngineActive =>
      UserProfileRepository().profile.isFuzzyModelActive;

  bool get isScoreExplainabilityActive =>
      UserProfileRepository().profile.scoreExplainabilityEnabled;

  void setCurrentUserId(String? userId) {
    if (_currentUserId == userId) return;
    _currentUserId = userId;
    _rebuildItems();
    notifyListeners();
  }

  void toggleEngineActive([bool? value]) {
    final next = value ?? !isEngineActive;
    UserProfileRepository().toggleFuzzyModel(next);
  }

  void toggleScoreExplainability([bool? value]) {
    final next = value ?? !isScoreExplainabilityActive;
    UserProfileRepository().toggleScoreExplainability(next);
  }

  void _onSourceChanged() {
    if (_rebuildScheduled) return;
    _rebuildScheduled = true;
    scheduleMicrotask(() {
      _rebuildScheduled = false;
      _rebuildItems();
      notifyListeners();
    });
  }

  static bool _isSprintOrMilestone(String title) {
    final lower = title.toLowerCase();
    return lower.contains('sprint') || lower.contains('milestone');
  }

  static SmartPriorityLevel _mapTaskPriority(TaskPriorityLevel level) {
    switch (level) {
      case TaskPriorityLevel.high:
        return SmartPriorityLevel.high;
      case TaskPriorityLevel.medium:
        return SmartPriorityLevel.medium;
      case TaskPriorityLevel.low:
        return SmartPriorityLevel.low;
    }
  }

  static String _formatTimeLeft(DateTime deadline) {
    final diff = deadline.difference(DateTime.now());
    if (diff.isNegative) {
      final hours = diff.inHours.abs();
      return hours >= 24
          ? '${(hours / 24).ceil()}d Overdue (Urgent)'
          : '${hours}h Overdue (Urgent)';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours.clamp(1, 23);
      return '${h}h Left (Urgent)';
    }
    final days = diff.inDays;
    if (days <= 2) return '$days Day${days == 1 ? '' : 's'} (Urgent)';
    if (days <= 7) return '$days Days (Moderate)';
    return '$days Days (Extended)';
  }

  int _resolveCourseWeight({
    String? rubricCourseId,
    String? rubricComponentId,
    String? courseName,
    int? explicitPercent,
    required SmartPriorityLevel fallbackLevel,
  }) {
    if (explicitPercent != null && explicitPercent > 0) return explicitPercent;
    final rubricRepo = CourseRubricRepository();
    if (rubricCourseId != null && rubricComponentId != null) {
      final comp = rubricRepo.findComponent(rubricCourseId, rubricComponentId);
      if (comp != null) return comp.weightPercent;
    }
    if (courseName != null && courseName.trim().isNotEmpty) {
      final lower = courseName.trim().toLowerCase();
      for (final CourseRubricModel c in rubricRepo.courses) {
        if (lower.contains(c.courseName.toLowerCase()) ||
            c.courseName.toLowerCase().contains(lower)) {
          if (c.components.isNotEmpty) {
            return c.components.first.weightPercent;
          }
        }
      }
    }
    switch (fallbackLevel) {
      case SmartPriorityLevel.high:
        return 35;
      case SmartPriorityLevel.medium:
        return 25;
      case SmartPriorityLevel.low:
        return 15;
    }
  }

  SmartPriorityModel _buildModel({
    required String id,
    required int rank,
    required String title,
    required String categoryTag,
    required SmartPriorityLevel level,
    required String timeLeftText,
    required int weightPercent,
    required double score,
  }) {
    final weightTier =
        weightPercent >= 30 ? 'High' : (weightPercent >= 20 ? 'Medium' : 'Low');
    final weightText = '$weightPercent% ($weightTier)';

    final String levelDesc;
    final double deadlineMu;
    final double weightMu;
    final Color accent;
    switch (level) {
      case SmartPriorityLevel.high:
        levelDesc = 'Critical Priority';
        deadlineMu = 0.85;
        weightMu = 0.70;
        accent = const Color(0xFFFF5E4D);
        break;
      case SmartPriorityLevel.medium:
        levelDesc = 'Moderate Priority';
        deadlineMu = 0.50;
        weightMu = 0.55;
        accent = const Color(0xFFF5A623);
        break;
      case SmartPriorityLevel.low:
        levelDesc = 'Low Priority';
        deadlineMu = 0.20;
        weightMu = 0.25;
        accent = const Color(0xFF10B981);
        break;
    }

    return SmartPriorityModel(
      id: id,
      rank: rank,
      rankLabel: '#$rank',
      title: title,
      categoryTag: categoryTag,
      score: score,
      level: level,
      timeLeftText: timeLeftText,
      courseWeightText: weightText,
      deadlineParam: FuzzifiedParameter(
        label: 'Time Left (Deadline): $timeLeftText',
        valueText: timeLeftText,
        degree: deadlineMu,
        degreeLabel: 'μ = ${deadlineMu.toStringAsFixed(2)}',
        accentColor: accent,
        membershipValues: level == SmartPriorityLevel.high
            ? const {'Urgent': 0.85, 'Moderate': 0.15, 'Relaxed': 0.00}
            : (level == SmartPriorityLevel.medium
                ? const {'Urgent': 0.15, 'Moderate': 0.65, 'Relaxed': 0.20}
                : const {'Urgent': 0.00, 'Moderate': 0.20, 'Relaxed': 0.80}),
      ),
      courseWeightParam: FuzzifiedParameter(
        label: 'Course Grade Weight: $weightText',
        valueText: weightText,
        degree: weightMu,
        degreeLabel: 'μ = ${weightMu.toStringAsFixed(2)} ($weightTier)',
        accentColor: accent,
        membershipValues: weightPercent >= 30
            ? const {'High': 0.70, 'Medium': 0.30, 'Low': 0.00}
            : (weightPercent >= 20
                ? const {'High': 0.20, 'Medium': 0.60, 'Low': 0.20}
                : const {'High': 0.05, 'Medium': 0.20, 'Low': 0.75}),
      ),
      aggregationAreaText: '$levelDesc (${weightMu.toStringAsFixed(2)})',
      reasonExplanation:
          'Task "$title" ($categoryTag) has $timeLeftText remaining and $weightText course weight. Placeholder ranking score: ${score.toStringAsFixed(1)}%.',
    );
  }

  void _rebuildItems() {
    final userName = UserProfileRepository().profile.fullName;
    final mergedVisible = TeamTaskRepository().mergeVisibleTasksForUser(
      userName: userName,
      userId: _currentUserId,
      baseTasks: TaskRepository().tasks,
      teams: TeamRepository().teams,
    );

    if (mergedVisible.isEmpty) {
      _items = _buildFallbackItems();
      return;
    }

    // Only active, automatic-weight tasks (no manual-weight tasks, no sprints/milestones).
    final eligibleTasks = mergedVisible
        .where(
          (t) =>
              !t.isCompleted &&
              t.isAutomaticWeight &&
              !_isSprintOrMilestone(t.title),
        )
        .toList();

    final drafts = <({
      String id,
      String title,
      String categoryTag,
      SmartPriorityLevel level,
      String timeLeftText,
      int weightPercent,
      double score,
      DateTime sortDeadline,
    })>[];

    for (final t in eligibleTasks) {
      final level = _mapTaskPriority(t.priority);
      final weight = _resolveCourseWeight(
        rubricCourseId: t.rubricCourseId,
        rubricComponentId: t.rubricComponentId,
        courseName: t.course,
        explicitPercent: t.gradeWeightPercent,
        fallbackLevel: level,
      );
      final baseScore = level == SmartPriorityLevel.high
          ? 85.0
          : (level == SmartPriorityLevel.medium ? 58.0 : 32.0);
      final score = (baseScore + (weight * 0.12)).clamp(10.0, 99.0);
      final tag = t.teamName != null && t.teamName!.trim().isNotEmpty
          ? '${t.course} • Team'
          : (t.isCollegeTask ? '${t.course} • College' : 'Personal Task');

      drafts.add((
        id: 'sp_task_${t.id}',
        title: t.title,
        categoryTag: tag,
        level: level,
        timeLeftText: _formatTimeLeft(t.deadlineDate),
        weightPercent: weight,
        score: score,
        sortDeadline: t.deadlineDate,
      ));
    }

    drafts.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.sortDeadline.compareTo(b.sortDeadline);
    });

    _items = [
      for (int i = 0; i < drafts.length; i++)
        _buildModel(
          id: drafts[i].id,
          rank: i + 1,
          title: drafts[i].title,
          categoryTag: drafts[i].categoryTag,
          level: drafts[i].level,
          timeLeftText: drafts[i].timeLeftText,
          weightPercent: drafts[i].weightPercent,
          score: drafts[i].score,
        ),
    ];
  }

  List<SmartPriorityModel> _buildFallbackItems() {
    final rubricRepo = CourseRubricRepository();
    final aiWeight =
        rubricRepo.findComponent('course_ai', 'comp_ai_sprint')?.weightPercent ??
            35;
    final lingWeight = rubricRepo
            .findComponent('course_ling', 'comp_ling_essay')
            ?.weightPercent ??
        25;
    final impalWeight = rubricRepo
            .findComponent('course_impal', 'comp_impal_quiz')
            ?.weightPercent ??
        10;

    return [
      _buildModel(
        id: 'sp-1',
        rank: 1,
        title: 'IMPAL SRS Document',
        categoryTag: 'Assignment • Team',
        level: SmartPriorityLevel.high,
        timeLeftText: '1 Day (Urgent)',
        weightPercent: aiWeight,
        score: 87.5,
      ),
      _buildModel(
        id: 'sp-2',
        rank: 2,
        title: 'Linguistics Essay Analysis',
        categoryTag: 'Assignment • Individual',
        level: SmartPriorityLevel.medium,
        timeLeftText: '6 Days (Moderate)',
        weightPercent: lingWeight,
        score: 51.4,
      ),
      _buildModel(
        id: 'sp-3',
        rank: 3,
        title: 'IMPAL LMS Quiz Preparation',
        categoryTag: 'Quiz • Individual',
        level: SmartPriorityLevel.low,
        timeLeftText: '14 Days (Extended)',
        weightPercent: impalWeight,
        score: 28.6,
      ),
    ];
  }

  int getCount(SmartPriorityLevel? level) {
    if (level == null) return _items.length;
    return _items.where((i) => i.level == level).length;
  }

  List<SmartPriorityModel> getFiltered(SmartPriorityLevel? level) {
    if (level == null) return items;
    return _items.where((i) => i.level == level).toList();
  }
}
