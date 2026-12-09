import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/auth_session_cache.dart';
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

  static const Duration _fetchTtl = Duration(seconds: 30);

  late List<SmartPriorityModel> _items;
  List<SmartPriorityModel>? _remoteItems;
  bool _hasRemoteSync = false;
  Future<void>? _inFlightFetch;
  DateTime? _lastFetchedAt;
  String? _currentUserId;
  bool _rebuildScheduled = false;

  List<SmartPriorityModel> get items =>
      List.unmodifiable(_hasRemoteSync && _remoteItems != null ? _remoteItems! : _items);

  bool get hasRemoteSync => _hasRemoteSync;

  SmartPriorityModel? get topPriority {
    final current = items;
    return current.isNotEmpty ? current.first : null;
  }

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

  Future<String?> _getToken() async {
    try {
      return await AuthSessionCache.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Synchronizes real Mamdani Fuzzy rankings from backend (`GET /api/smart-priority`).
  Future<void> fetchFromApi({bool force = false}) {
    if (!force &&
        _lastFetchedAt != null &&
        DateTime.now().difference(_lastFetchedAt!) < _fetchTtl) {
      return Future.value();
    }
    if (_inFlightFetch != null) {
      return _inFlightFetch!;
    }
    final future = _performFetchFromApi().whenComplete(() {
      _inFlightFetch = null;
    });
    _inFlightFetch = future;
    return future;
  }

  Future<void> _performFetchFromApi() async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final res = await ApiClient.get('/api/smart-priority', token: token);
      if (res['status'] == 'success' && res['data'] is List) {
        _lastFetchedAt = DateTime.now();
        final rawList = res['data'] as List<dynamic>;
        _remoteItems = rawList
            .whereType<Map>()
            .map((e) => SmartPriorityModel.fromApiJson(Map<String, dynamic>.from(e)))
            .toList();
        _hasRemoteSync = true;
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SMART_PRIORITY_REPO] fetchFromApi error: $e');
      }
    }
  }

  /// Triggers server-side recalculation (`POST /api/smart-priority/recalculate`)
  /// and refreshes the ranked list.
  Future<bool> recalculateFromApi() async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return false;

    try {
      final res = await ApiClient.post(
        '/api/smart-priority/recalculate',
        const {},
        token: token,
      );
      if (res['status'] == 'success' && res['data'] is List) {
        _lastFetchedAt = DateTime.now();
        final rawList = res['data'] as List<dynamic>;
        _remoteItems = rawList
            .whereType<Map>()
            .map((e) => SmartPriorityModel.fromApiJson(Map<String, dynamic>.from(e)))
            .toList();
        _hasRemoteSync = true;
        notifyListeners();
        return true;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SMART_PRIORITY_REPO] recalculateFromApi error: $e');
      }
    }
    return false;
  }

  /// Evaluates a preview Mamdani score on the server (`POST /api/smart-priority/evaluate`),
  /// falling back to the identical local Mamdani formula if offline.
  Future<Map<String, dynamic>> evaluatePreview({
    required DateTime deadline,
    required double gradeWeight,
  }) async {
    final token = await _getToken();
    if (token != null && token.isNotEmpty) {
      try {
        final res = await ApiClient.post(
          '/api/smart-priority/evaluate',
          {
            'deadline': deadline.toIso8601String(),
            'gradeWeight': gradeWeight,
          },
          token: token,
        );
        if (res['status'] == 'success' && res['data'] is Map) {
          return Map<String, dynamic>.from(res['data'] as Map);
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SMART_PRIORITY_REPO] evaluatePreview error: $e');
        }
      }
    }
    final local = _evaluateMamdani(
      deadline: deadline,
      gradeWeight: gradeWeight,
    );
    return {
      'score': local.score,
      'level': local.level == SmartPriorityLevel.high
          ? 'HIGH'
          : (local.level == SmartPriorityLevel.medium ? 'MEDIUM' : 'LOW'),
      'timeLeftText': local.timeLeftText,
      'courseWeightText': local.courseWeightText,
      'aggregationAreaText': local.aggregationAreaText,
      'reasonExplanation': local.reasonExplanation,
    };
  }

  void clearForLogout() {
    _remoteItems = null;
    _hasRemoteSync = false;
    _inFlightFetch = null;
    _lastFetchedAt = null;
    _currentUserId = null;
    _rebuildItems();
    notifyListeners();
  }

  void _onSourceChanged() {
    if (_rebuildScheduled) return;
    _rebuildScheduled = true;
    scheduleMicrotask(() {
      _rebuildScheduled = false;
      _rebuildItems();
      if (_hasRemoteSync) {
        // Refresh server ranking in background when local tasks/teams change
        fetchFromApi(force: true);
      }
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

  // ─── MAMDANI MIN-MAX FUZZY INFERENCE + CENTROID CoG (OFFLINE PARITY) ──────

  static double _round1(double v) => (v * 10).round() / 10.0;
  static double _round2(double v) => (v * 100).round() / 100.0;

  static double _trapezoid(double x, double a, double b, double c, double d) {
    if (x < a || x > d) return 0.0;
    if (x >= b && x <= c) return 1.0;
    if (x < b) {
      if (b == a) return 1.0;
      return ((x - a) / (b - a)).clamp(0.0, 1.0);
    }
    if (d == c) return 1.0;
    return ((d - x) / (d - c)).clamp(0.0, 1.0);
  }

  static double _triangle(double x, double a, double b, double c) {
    return _trapezoid(x, a, b, b, c);
  }

  static String _formatDurationText(int diffMinutes) {
    if (diffMinutes < 0) {
      final absHours = diffMinutes.abs() ~/ 60;
      if (absHours >= 24) {
        final days = (absHours / 24).ceil();
        return 'Overdue by $days ${days == 1 ? 'Day' : 'Days'}';
      }
      final h = math.max(1, absHours);
      return 'Overdue by $h ${h == 1 ? 'Hour' : 'Hours'}';
    }
    if (diffMinutes < 60) {
      return '${math.max(1, diffMinutes)} Minutes';
    }
    final hours = (diffMinutes / 60).round();
    if (hours < 48) {
      final days = (hours / 24).floor();
      if (days >= 1) {
        return '$days ${days == 1 ? 'Day' : 'Days'} ($hours Hours)';
      }
      return '$hours ${hours == 1 ? 'Hour' : 'Hours'}';
    }
    final days = (hours / 24).round();
    return '$days Days ($hours Hours)';
  }

  static ({
    double score,
    SmartPriorityLevel level,
    String timeLeftText,
    String courseWeightText,
    FuzzifiedParameter deadlineParam,
    FuzzifiedParameter courseWeightParam,
    String aggregationAreaText,
    String reasonExplanation,
    List<Map<String, dynamic>> firedRules,
  }) _evaluateMamdani({
    required DateTime deadline,
    required double gradeWeight,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final diffMinutes = deadline.difference(referenceNow).inMinutes;
    final rawHours = diffMinutes / 60.0;
    final hours = rawHours.clamp(0.0, 336.0);
    final weight = gradeWeight.clamp(0.0, 100.0);

    final timeMu = <String, double>{
      'Urgent': _round2(_trapezoid(hours, 0.0, 0.0, 12.0, 92.0)),
      'Moderate': _round2(_triangle(hours, 12.0, 120.0, 240.0)),
      'Relaxed': _round2(_trapezoid(hours, 120.0, 288.0, 336.0, 336.0)),
    };

    final weightMu = <String, double>{
      'Low': _round2(_trapezoid(weight, 0.0, 0.0, 10.0, 25.0)),
      'Medium': _round2(_triangle(weight, 10.0, 25.0, 40.0)),
      'High': _round2(_trapezoid(weight, 25.0, 40.0, 100.0, 100.0)),
    };

    const rules = <({int no, String time, String weight, String out})>[
      (no: 1, time: 'Urgent', weight: 'High', out: 'HIGH'),
      (no: 2, time: 'Urgent', weight: 'Medium', out: 'HIGH'),
      (no: 3, time: 'Urgent', weight: 'Low', out: 'MEDIUM'),
      (no: 4, time: 'Moderate', weight: 'High', out: 'HIGH'),
      (no: 5, time: 'Moderate', weight: 'Medium', out: 'MEDIUM'),
      (no: 6, time: 'Moderate', weight: 'Low', out: 'LOW'),
      (no: 7, time: 'Relaxed', weight: 'High', out: 'MEDIUM'),
      (no: 8, time: 'Relaxed', weight: 'Medium', out: 'LOW'),
      (no: 9, time: 'Relaxed', weight: 'Low', out: 'LOW'),
    ];

    var alphaLow = 0.0;
    var alphaMedium = 0.0;
    var alphaHigh = 0.0;
    final firedRules = <Map<String, dynamic>>[];

    for (final rule in rules) {
      final strength = math.min(
        timeMu[rule.time] ?? 0.0,
        weightMu[rule.weight] ?? 0.0,
      );
      if (strength > 0.0) {
        firedRules.add({
          'ruleNumber': rule.no,
          'timeTerm': rule.time,
          'weightTerm': rule.weight,
          'outputLevel': rule.out,
          'strength': _round2(strength),
        });
        if (rule.out == 'HIGH') {
          alphaHigh = math.max(alphaHigh, strength);
        } else if (rule.out == 'MEDIUM') {
          alphaMedium = math.max(alphaMedium, strength);
        } else {
          alphaLow = math.max(alphaLow, strength);
        }
      }
    }

    firedRules.sort(
      (a, b) => ((b['strength'] as num).compareTo(a['strength'] as num)),
    );

    var numerator = 0.0;
    var denominator = 0.0;
    for (var z = 0; z <= 100; z++) {
      final zd = z.toDouble();
      final muLow = math.min(alphaLow, _trapezoid(zd, 0.0, 0.0, 20.0, 45.0));
      final muMed = math.min(alphaMedium, _triangle(zd, 25.0, 50.0, 75.0));
      final muHigh = math.min(alphaHigh, _trapezoid(zd, 55.0, 80.0, 100.0, 100.0));
      final aggregated = math.max(muLow, math.max(muMed, muHigh));
      numerator += zd * aggregated;
      denominator += aggregated;
    }

    final score = denominator > 0 ? _round1(numerator / denominator) : 50.0;
    final SmartPriorityLevel level;
    if (score >= 65.0) {
      level = SmartPriorityLevel.high;
    } else if (score >= 38.0) {
      level = SmartPriorityLevel.medium;
    } else {
      level = SmartPriorityLevel.low;
    }

    final accent = switch (level) {
      SmartPriorityLevel.high => const Color(0xFFFF5E4D),
      SmartPriorityLevel.medium => const Color(0xFFF5A623),
      SmartPriorityLevel.low => const Color(0xFF10B981),
    };

    final domTimeEntry = timeMu.entries.reduce(
      (a, b) => a.value >= b.value ? a : b,
    );
    final domWeightEntry = weightMu.entries.reduce(
      (a, b) => a.value >= b.value ? a : b,
    );

    final formattedDuration = _formatDurationText(diffMinutes);
    final timeLeftText = rawHours < 0
        ? '$formattedDuration (Overdue)'
        : '$formattedDuration (${domTimeEntry.key})';
    final roundedWeight = weight % 1 == 0
        ? '${weight.toInt()}%'
        : '${_round1(weight)}%';
    final courseWeightText = '$roundedWeight (${domWeightEntry.key})';

    final deadlineParam = FuzzifiedParameter(
      label: 'Time Left (Deadline): $formattedDuration',
      valueText: formattedDuration,
      degree: domTimeEntry.value,
      degreeLabel:
          'μ = ${domTimeEntry.value.toStringAsFixed(2)} (${domTimeEntry.key})',
      accentColor: accent,
      membershipValues: timeMu,
    );

    final courseWeightParam = FuzzifiedParameter(
      label: 'Course Grade Weight: $courseWeightText',
      valueText: courseWeightText,
      degree: domWeightEntry.value,
      degreeLabel:
          'μ = ${domWeightEntry.value.toStringAsFixed(2)} (${domWeightEntry.key})',
      accentColor: accent,
      membershipValues: weightMu,
    );

    final String areaTitle;
    final double areaAlpha;
    if (level == SmartPriorityLevel.high) {
      areaTitle = 'Critical Priority';
      areaAlpha = alphaHigh;
    } else if (level == SmartPriorityLevel.medium) {
      areaTitle = 'Moderate Priority';
      areaAlpha = alphaMedium;
    } else {
      areaTitle = 'Low Priority';
      areaAlpha = alphaLow;
    }
    final aggregationAreaText = '$areaTitle (${areaAlpha.toStringAsFixed(2)})';

    final topRule = firedRules.isNotEmpty ? firedRules.first : null;
    final ruleRef =
        topRule != null ? 'Mamdani Rule #${topRule['ruleNumber']}' : 'Mamdani rules';
    final overdueNote = rawHours < 0
        ? 'The deadline has passed, triggering maximum deadline urgency. '
        : '';
    final levelStr = level.name.toUpperCase();
    final reasonExplanation =
        '${overdueNote}The Mamdani Fuzzy Inference Engine evaluated deadline proximity ($formattedDuration, μ=${domTimeEntry.value.toStringAsFixed(2)} ${domTimeEntry.key}) and grade weight ($roundedWeight, μ=${domWeightEntry.value.toStringAsFixed(2)} ${domWeightEntry.key}). Applying $ruleRef, Centroid (CoG) defuzzification yields a priority score of ${score.toStringAsFixed(1)} ($levelStr).';

    return (
      score: score,
      level: level,
      timeLeftText: timeLeftText,
      courseWeightText: courseWeightText,
      deadlineParam: deadlineParam,
      courseWeightParam: courseWeightParam,
      aggregationAreaText: aggregationAreaText,
      reasonExplanation: reasonExplanation,
      firedRules: firedRules,
    );
  }

  SmartPriorityModel _buildModel({
    required String id,
    required int rank,
    required String title,
    required String categoryTag,
    required DateTime deadline,
    required int weightPercent,
    required String source,
  }) {
    final eval = _evaluateMamdani(
      deadline: deadline,
      gradeWeight: weightPercent.toDouble(),
    );

    return SmartPriorityModel(
      id: id,
      rank: rank,
      rankLabel: '#$rank',
      title: title,
      categoryTag: categoryTag,
      score: eval.score,
      level: eval.level,
      timeLeftText: eval.timeLeftText,
      courseWeightText: eval.courseWeightText,
      deadlineParam: eval.deadlineParam,
      courseWeightParam: eval.courseWeightParam,
      aggregationAreaText: eval.aggregationAreaText,
      reasonExplanation: eval.reasonExplanation,
      source: source,
      firedRules: eval.firedRules,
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

    final evaluated = <({
      String id,
      String title,
      String categoryTag,
      String source,
      DateTime deadline,
      int weightPercent,
      double score,
    })>[];

    for (final t in eligibleTasks) {
      final fallbackLevel = _mapTaskPriority(t.priority);
      final weight = _resolveCourseWeight(
        rubricCourseId: t.rubricCourseId,
        rubricComponentId: t.rubricComponentId,
        courseName: t.course,
        explicitPercent: t.gradeWeightPercent,
        fallbackLevel: fallbackLevel,
      );
      final eval = _evaluateMamdani(
        deadline: t.deadlineDate,
        gradeWeight: weight.toDouble(),
      );
      final isTeam = t.teamName != null && t.teamName!.trim().isNotEmpty;
      final tag = isTeam
          ? '${t.course} • Team'
          : (t.isCollegeTask ? '${t.course} • College' : 'Personal Task');

      evaluated.add((
        id: 'sp_task_${t.id}',
        title: t.title,
        categoryTag: tag,
        source: isTeam ? 'team' : 'personal',
        deadline: t.deadlineDate,
        weightPercent: weight,
        score: eval.score,
      ));
    }

    evaluated.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.deadline.compareTo(b.deadline);
    });

    _items = [
      for (int i = 0; i < evaluated.length; i++)
        _buildModel(
          id: evaluated[i].id,
          rank: i + 1,
          title: evaluated[i].title,
          categoryTag: evaluated[i].categoryTag,
          deadline: evaluated[i].deadline,
          weightPercent: evaluated[i].weightPercent,
          source: evaluated[i].source,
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

    final now = DateTime.now();
    return [
      _buildModel(
        id: 'sp-1',
        rank: 1,
        title: 'IMPAL SRS Document',
        categoryTag: 'Assignment • Team',
        deadline: now.add(const Duration(hours: 24)),
        weightPercent: aiWeight,
        source: 'team',
      ),
      _buildModel(
        id: 'sp-2',
        rank: 2,
        title: 'Linguistics Essay Analysis',
        categoryTag: 'Assignment • Individual',
        deadline: now.add(const Duration(days: 6)),
        weightPercent: lingWeight,
        source: 'personal',
      ),
      _buildModel(
        id: 'sp-3',
        rank: 3,
        title: 'IMPAL LMS Quiz Preparation',
        categoryTag: 'Quiz • Individual',
        deadline: now.add(const Duration(days: 14)),
        weightPercent: impalWeight,
        source: 'personal',
      ),
    ];
  }

  int getCount(SmartPriorityLevel? level) {
    final list = items;
    if (level == null) return list.length;
    return list.where((i) => i.level == level).length;
  }

  List<SmartPriorityModel> getFiltered(SmartPriorityLevel? level) {
    final list = items;
    if (level == null) return list;
    return list.where((i) => i.level == level).toList();
  }
}
