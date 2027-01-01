import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/auth_session_cache.dart';
import 'course_rubric_model.dart';

/// Operation status returned by [CourseRubricRepository] mutations.
class RubricMutationResult {
  final bool success;
  final String? errorMessage;

  const RubricMutationResult.ok()
      : success = true,
        errorMessage = null;

  const RubricMutationResult.error(this.errorMessage) : success = false;
}

/// Centralized Single Source of Truth repository managing Course Grading Rubrics
/// and their bidirectional sync to College Tasks and Teams.
///
/// Enforces a strict `<= 100%` cap per Course while allowing `< 100%` drafts.
class CourseRubricRepository extends ChangeNotifier {
  static final CourseRubricRepository _instance =
      CourseRubricRepository._internal();
  factory CourseRubricRepository() => _instance;

  CourseRubricRepository._internal() {
    _courses = List<CourseRubricModel>.from(_defaultCourses);
  }

  static const String _storageKey = 'saved_course_rubrics_v1';

  final Map<String, LinkedTeamRubric> _sharedTeamRubrics = {};
  String? _loadedOwnerKey;

  Future<String> _scopedStorageKey() async {
    try {
      final userId = (await AuthSessionCache.instance.getUserId()).trim();
      if (userId.isNotEmpty) {
        return '${_storageKey}_$userId';
      }
    } catch (_) {}
    return _storageKey;
  }

  static const List<CourseRubricModel> _defaultCourses = [
    CourseRubricModel(
      id: 'course_impal',
      courseCode: 'SSIF-04-REG',
      courseName: 'Software Testing & Implementation',
      credits: 3,
      components: [
        RubricComponentModel(
          id: 'comp_impal_uts',
          name: 'Midterm (UTS)',
          weightPercent: 20,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_impal_uas',
          name: 'Final Exam (UAS)',
          weightPercent: 20,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_impal_quiz',
          name: 'Quiz',
          weightPercent: 15,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_impal_task',
          name: 'Individual Task',
          weightPercent: 15,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_impal_team',
          name: 'Team Project',
          weightPercent: 30,
          assignedTeamId: '1',
          assignedTeamName: 'IMPAL Team',
          isPreset: true,
        ),
      ],
    ),
    CourseRubricModel(
      id: 'course_ai',
      courseCode: 'AI-401',
      courseName: 'Artificial Intelligence',
      credits: 3,
      components: [
        RubricComponentModel(
          id: 'comp_ai_uts',
          name: 'Midterm (UTS)',
          weightPercent: 20,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_ai_uas',
          name: 'Final Exam (UAS)',
          weightPercent: 25,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_ai_quiz',
          name: 'Quiz',
          weightPercent: 10,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_ai_sprint',
          name: 'Major Sprint Project',
          weightPercent: 35,
          assignedTeamId: '4',
          assignedTeamName: 'AI Project Team',
          isPreset: true,
        ),
      ],
    ),
    CourseRubricModel(
      id: 'course_ling',
      courseCode: 'LNG-204',
      courseName: 'Linguistics',
      credits: 2,
      components: [
        RubricComponentModel(
          id: 'comp_ling_uts',
          name: 'Midterm (UTS)',
          weightPercent: 25,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_ling_uas',
          name: 'Final Exam (UAS)',
          weightPercent: 25,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_ling_essay',
          name: 'Essay Assignment',
          weightPercent: 25,
          isPreset: true,
        ),
        RubricComponentModel(
          id: 'comp_ling_quiz',
          name: 'Quiz',
          weightPercent: 15,
          isPreset: true,
        ),
      ],
    ),
  ];

  static const Duration _fetchTtl = Duration(seconds: 45);

  late List<CourseRubricModel> _courses;
  bool _initialized = false;
  Future<void>? _inFlightFetch;
  DateTime? _lastFetchedAt;

  List<CourseRubricModel> get courses => List.unmodifiable(_courses);

  Future<String?> _getToken() async {
    try {
      return await AuthSessionCache.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  static ({String code, String name}) _splitCourseLabel(String raw) {
    final trimmed = raw.trim();
    final idx = trimmed.indexOf(' - ');
    if (idx > 0 && idx + 3 < trimmed.length) {
      final maybeCode = trimmed.substring(0, idx).trim();
      final maybeName = trimmed.substring(idx + 3).trim();
      if (maybeCode.length <= 20 && maybeName.isNotEmpty) {
        return (code: maybeCode.toUpperCase(), name: maybeName);
      }
    }
    return (code: '', name: trimmed);
  }

  /// Syncs custom/catalog courses from backend (`GET /api/courses`) while
  /// preserving locally configured grading rubric components.
  Future<void> fetchCoursesFromApi({bool force = false}) {
    if (!force &&
        _lastFetchedAt != null &&
        DateTime.now().difference(_lastFetchedAt!) < _fetchTtl) {
      return Future.value();
    }
    if (_inFlightFetch != null) {
      return _inFlightFetch!;
    }
    final future = _performFetchCoursesFromApi().whenComplete(() {
      _inFlightFetch = null;
    });
    _inFlightFetch = future;
    return future;
  }

  Future<void> _performFetchCoursesFromApi() async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final res = await ApiClient.get('/api/courses?scope=mine', token: token);
      if (res['status'] == 'success' && res['data'] is List) {
        _lastFetchedAt = DateTime.now();
        final rawList = res['data'] as List<dynamic>;
        var changed = false;
        final updated = List<CourseRubricModel>.from(_courses);

        for (final item in rawList) {
          if (item is! Map<String, dynamic>) continue;
          final id = item['idCourse']?.toString() ?? '';
          final rawName = item['courseName']?.toString() ?? '';
          final credits = (item['credits'] as num?)?.toInt() ?? 3;
          if (id.isEmpty || rawName.trim().isEmpty) continue;

          final split = _splitCourseLabel(rawName);
          final rawComponents = item['components'];
          final parsedServerComponents = rawComponents is List
              ? rawComponents
                  .whereType<Map>()
                  .map(
                    (c) => RubricComponentModel.fromMap(
                      Map<String, dynamic>.from(c),
                    ),
                  )
                  .where((c) => c.name.trim().isNotEmpty)
                  .toList()
              : <RubricComponentModel>[];
          final alreadyIndex = updated.indexWhere(
            (c) =>
                c.id == id ||
                c.displayLabel.toLowerCase() == rawName.trim().toLowerCase() ||
                c.courseName.toLowerCase() == split.name.toLowerCase(),
          );
          if (alreadyIndex == -1) {
            updated.insert(
              0,
              CourseRubricModel(
                id: id,
                courseCode: split.code,
                courseName: split.name,
                credits: credits.clamp(1, 8),
                components: parsedServerComponents.isNotEmpty
                    ? parsedServerComponents
                    : CourseRubricModel.defaultPresetComponents(id),
              ),
            );
            changed = true;
          } else if (parsedServerComponents.isNotEmpty) {
            final existingCourse = updated[alreadyIndex];
            if (existingCourse.id != id ||
                existingCourse.components.length != parsedServerComponents.length) {
              updated[alreadyIndex] = existingCourse.copyWith(
                id: id,
                credits: credits.clamp(1, 8),
                components: parsedServerComponents,
              );
              changed = true;
            }
          }
        }

        if (changed) {
          _courses = updated;
          notifyListeners();
          await _persist();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[COURSE_REPO] fetchCoursesFromApi error: $e');
      }
    }
  }

  /// Loads courses from local storage once without triggering a network fetch.
  Future<void> ensureLocalLoaded() async {
    final key = await _scopedStorageKey();
    if (_initialized && _loadedOwnerKey == key) return;
    _initialized = true;
    _loadedOwnerKey = key;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = json.decode(raw) as List<dynamic>;
        _courses = decoded
            .map((item) =>
                CourseRubricModel.fromMap(item as Map<String, dynamic>))
            .toList();
        notifyListeners();
        return;
      }
    } catch (_) {
      // Fallback safely to built-in fixtures when preferences are unavailable.
    }
    _courses = List<CourseRubricModel>.from(_defaultCourses);
    await _persist();
    notifyListeners();
  }

  Future<void> init({bool force = false}) async {
    await ensureLocalLoaded();
    await fetchCoursesFromApi(force: force);
  }

  /// Resets in-memory state when signing out so another account never inherits
  /// the previous user's course rubrics or team links.
  Future<void> clearForLogout() async {
    _initialized = false;
    _loadedOwnerKey = null;
    _inFlightFetch = null;
    _lastFetchedAt = null;
    _sharedTeamRubrics.clear();
    _courses = List<CourseRubricModel>.from(_defaultCourses);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }

  /// Resets courses to defaults (handy for deterministic unit/widget tests).
  void resetToDefaults() {
    _initialized = false;
    _loadedOwnerKey = null;
    _inFlightFetch = null;
    _lastFetchedAt = null;
    _sharedTeamRubrics.clear();
    _courses = List<CourseRubricModel>.from(_defaultCourses);
    notifyListeners();
  }

  CourseRubricModel? getCourseById(String? id) {
    if (id == null || id.trim().isEmpty) return null;
    for (final c in _courses) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Matches a Course from either its exact ID, `displayLabel`, `courseName`,
  /// or `courseCode` (for seamless integration with existing `TaskItemModel.course` strings).
  CourseRubricModel? findCourseByTextOrId(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final query = value.trim().toLowerCase();
    for (final c in _courses) {
      if (c.id.toLowerCase() == query ||
          c.displayLabel.toLowerCase() == query ||
          c.courseName.toLowerCase() == query ||
          c.courseCode.toLowerCase() == query) {
        return c;
      }
    }
    for (final c in _courses) {
      if (query.contains(c.courseName.toLowerCase()) ||
          (c.courseCode.isNotEmpty &&
              query.contains(c.courseCode.toLowerCase()))) {
        return c;
      }
    }
    return null;
  }

  RubricComponentModel? findComponent(String? courseId, String? componentId) {
    final course = getCourseById(courseId);
    if (course == null || componentId == null) return null;
    for (final comp in course.components) {
      if (comp.id == componentId) return comp;
    }
    return null;
  }

  /// Resolves a course rubric component from explicit ID/name, tag labels
  /// (e.g. `Quiz (15%)`), or persisted `gradeWeightPercent`. Returns `null`
  /// when no match is found so forms show their placeholder instead of UTS.
  RubricComponentModel? resolveComponentForTask(
    CourseRubricModel? course, {
    String? componentId,
    String? componentName,
    int? gradeWeightPercent,
    Iterable<String> tagLabels = const [],
  }) {
    if (course == null || course.components.isEmpty) return null;
    if (componentId != null && componentId.isNotEmpty) {
      for (final comp in course.components) {
        if (comp.id == componentId) return comp;
      }
    }
    if (componentName != null && componentName.trim().isNotEmpty) {
      final cleanName = componentName.trim().toLowerCase();
      for (final comp in course.components) {
        if (comp.name.trim().toLowerCase() == cleanName) return comp;
      }
    }
    for (final rawTag in tagLabels) {
      final tag = rawTag.trim().toLowerCase();
      if (tag.isEmpty) continue;
      for (final comp in course.components) {
        final compName = comp.name.trim().toLowerCase();
        if (tag == compName || tag.startsWith('$compName (')) {
          return comp;
        }
      }
    }
    if (gradeWeightPercent != null && gradeWeightPercent > 0) {
      for (final comp in course.components) {
        if (comp.weightPercent == gradeWeightPercent) return comp;
      }
    }
    return null;
  }

  void clearSharedTeamRubrics() {
    if (_sharedTeamRubrics.isNotEmpty) {
      _sharedTeamRubrics.clear();
      notifyListeners();
    }
  }

  void setSharedTeamRubric({
    required String teamId,
    String? inviteCode,
    required String teamName,
    dynamic rubricLink,
  }) {
    final normId = teamId.trim().toLowerCase();
    final normCode = (inviteCode ?? '').trim().toLowerCase();
    final normName = _normalizeTeamName(teamName);

    _sharedTeamRubrics.remove(normId);
    if (normCode.isNotEmpty) _sharedTeamRubrics.remove(normCode);
    if (normName.isNotEmpty) _sharedTeamRubrics.remove(normName);

    if (rubricLink is Map) {
      final map = rubricLink.map((k, v) => MapEntry(k.toString(), v));
      final courseId = (map['courseId'] ?? map['course_id'] ?? '').toString();
      final courseCode =
          (map['courseCode'] ?? map['course_code'] ?? '').toString();
      final courseName =
          (map['courseName'] ?? map['course_name'] ?? '').toString();
      final componentId =
          (map['componentId'] ?? map['component_id'] ?? '').toString();
      final componentName =
          (map['componentName'] ?? map['component_name'] ?? '').toString();
      final weightPercent =
          int.tryParse((map['weightPercent'] ?? map['weight_percent'] ?? '0').toString()) ??
              0;
      final credits =
          int.tryParse((map['credits'] ?? '3').toString()) ?? 3;

      if (courseName.isNotEmpty && componentName.isNotEmpty) {
        final comp = RubricComponentModel(
          id: componentId.isNotEmpty ? componentId : 'comp_shared_$normId',
          name: componentName,
          weightPercent: weightPercent,
          assignedTeamId: teamId,
          assignedTeamName: teamName,
        );

        final parsedComponents = <RubricComponentModel>[];
        final rawComponents = map['components'];
        if (rawComponents is List) {
          for (final item in rawComponents) {
            if (item is Map) {
              final cMap = item.map((k, v) => MapEntry(k.toString(), v));
              final cId = (cMap['id'] ?? '').toString();
              final cName = (cMap['name'] ?? '').toString();
              final cWeight =
                  int.tryParse((cMap['weightPercent'] ?? cMap['weight_percent'] ?? '0').toString()) ?? 0;
              if (cName.isNotEmpty) {
                final isPrimary = cId == comp.id ||
                    (cName == comp.name && cWeight == comp.weightPercent);
                parsedComponents.add(
                  RubricComponentModel(
                    id: cId.isNotEmpty ? cId : 'comp_shared_${parsedComponents.length}_$normId',
                    name: cName,
                    weightPercent: cWeight,
                    assignedTeamId: isPrimary ? teamId : null,
                    assignedTeamName: isPrimary ? teamName : null,
                  ),
                );
              }
            }
          }
        }
        final finalComponents =
            parsedComponents.isNotEmpty ? parsedComponents : [comp];
        final primaryComp = finalComponents
                .where((c) => c.id == comp.id)
                .firstOrNull ??
            comp;

        final course = CourseRubricModel(
          id: courseId.isNotEmpty ? courseId : 'course_shared_$normId',
          courseCode: courseCode,
          courseName: courseName,
          credits: credits,
          components: finalComponents,
        );
        final linked = LinkedTeamRubric(course: course, component: primaryComp);
        if (normId.isNotEmpty) _sharedTeamRubrics[normId] = linked;
        if (normCode.isNotEmpty) _sharedTeamRubrics[normCode] = linked;
        if (normName.isNotEmpty) _sharedTeamRubrics[normName] = linked;
      }
    }
    notifyListeners();
  }

  static Map<String, dynamic> buildRubricLinkPayload(
    CourseRubricModel course,
    RubricComponentModel component,
  ) {
    return {
      'courseId': course.id,
      'courseCode': course.courseCode,
      'courseName': course.courseName,
      'credits': course.credits,
      'componentId': component.id,
      'componentName': component.name,
      'weightPercent': component.weightPercent,
      'components': course.components
          .map(
            (c) => {
              'id': c.id,
              'name': c.name,
              'weightPercent': c.weightPercent,
            },
          )
          .toList(),
    };
  }

  /// Finds the linked `(course, component)` pair for a given Team by `teamId`,
  /// `teamCode`, or `teamName` (normalized against `Kelompok - ` / `Team` prefixes).
  LinkedTeamRubric? getLinkedRubricForTeam({
    String? teamId,
    String? teamName,
  }) {
    final normId = teamId?.trim().toLowerCase() ?? '';
    final normName = _normalizeTeamName(teamName);

    if (normId.isNotEmpty && _sharedTeamRubrics.containsKey(normId)) {
      return _sharedTeamRubrics[normId];
    }
    if (normName.isNotEmpty && _sharedTeamRubrics.containsKey(normName)) {
      return _sharedTeamRubrics[normName];
    }

    for (final course in _courses) {
      for (final comp in course.components) {
        final compId = comp.assignedTeamId?.trim().toLowerCase() ?? '';
        final compName = _normalizeTeamName(comp.assignedTeamName);

        if (normId.isNotEmpty && compId.isNotEmpty && normId == compId) {
          return LinkedTeamRubric(course: course, component: comp);
        }
        if (normName.isNotEmpty &&
            compName.isNotEmpty &&
            (normName == compName ||
                compName.contains(normName) ||
                normName.contains(compName))) {
          return LinkedTeamRubric(course: course, component: comp);
        }
      }
    }
    return null;
  }

  static String _normalizeTeamName(String? raw) {
    if (raw == null) return '';
    return raw
        .trim()
        .toLowerCase()
        .replaceAll('kelompok - ', '')
        .replaceAll('kelompok ', '')
        .replaceAll(' team', '')
        .trim();
  }

  Future<RubricMutationResult> addCourse({
    required String courseCode,
    required String courseName,
    int credits = 3,
    bool applyStandardPreset = false,
  }) async {
    final trimmedName = courseName.trim();
    if (trimmedName.isEmpty) {
      return const RubricMutationResult.error('Course name is required.');
    }
    final normalizedCode = courseCode.trim().toUpperCase();
    final safeCredits = credits.clamp(1, 8);
    var id = 'course_${DateTime.now().microsecondsSinceEpoch}';

    final token = await _getToken();
    final presetDraft = applyStandardPreset
        ? CourseRubricModel.defaultPresetComponents(id)
        : const <RubricComponentModel>[];
    if (token != null && token.isNotEmpty) {
      final apiCourseName = normalizedCode.isNotEmpty
          ? '$normalizedCode - $trimmedName'
          : trimmedName;
      try {
        final res = await ApiClient.post(
          '/api/courses',
          {
            'courseName': apiCourseName,
            'credits': safeCredits,
            if (applyStandardPreset)
              'components': presetDraft.map((c) => c.toMap()).toList(),
          },
          token: token,
        );
        if (res['status'] != 'success' || res['data'] is! Map) {
          return RubricMutationResult.error(
            res['message']?.toString() ?? 'Failed to save course to server.',
          );
        }
        final serverId = res['data']['idCourse']?.toString() ?? '';
        if (serverId.isNotEmpty) {
          id = serverId;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[COURSE_REPO] addCourse error: $e');
        }
        return const RubricMutationResult.error(
          'Could not connect to server to save course.',
        );
      }
    }

    final components = applyStandardPreset
        ? CourseRubricModel.defaultPresetComponents(id)
        : const <RubricComponentModel>[];

    _courses = [
      CourseRubricModel(
        id: id,
        courseCode: normalizedCode,
        courseName: trimmedName,
        credits: safeCredits,
        components: components,
      ),
      ..._courses,
    ];
    notifyListeners();
    await _persist();
    return const RubricMutationResult.ok();
  }

  Future<RubricMutationResult> updateCourse({
    required String courseId,
    required String courseCode,
    required String courseName,
    required int credits,
  }) async {
    final trimmedName = courseName.trim();
    if (trimmedName.isEmpty) {
      return const RubricMutationResult.error('Course name is required.');
    }
    final index = _courses.indexWhere((c) => c.id == courseId);
    if (index == -1) {
      return const RubricMutationResult.error('Course not found.');
    }
    final normalizedCode = courseCode.trim().toUpperCase();
    final safeCredits = credits.clamp(1, 8);

    final token = await _getToken();
    if (token != null &&
        token.isNotEmpty &&
        !courseId.startsWith('course_')) {
      final apiCourseName = normalizedCode.isNotEmpty
          ? '$normalizedCode - $trimmedName'
          : trimmedName;
      try {
        final res = await ApiClient.put(
          '/api/courses/$courseId',
          {
            'courseName': apiCourseName,
            'credits': safeCredits,
          },
          token: token,
        );
        if (res['status'] != 'success') {
          return RubricMutationResult.error(
            res['message']?.toString() ?? 'Failed to update course on server.',
          );
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[COURSE_REPO] updateCourse error: $e');
        }
        return const RubricMutationResult.error(
          'Could not connect to server to update course.',
        );
      }
    }

    final updated = List<CourseRubricModel>.from(_courses);
    updated[index] = updated[index].copyWith(
      courseCode: normalizedCode,
      courseName: trimmedName,
      credits: safeCredits,
    );
    _courses = updated;
    notifyListeners();
    await _persist();
    return const RubricMutationResult.ok();
  }

  Future<void> deleteCourse(String courseId) async {
    final token = await _getToken();
    if (token != null &&
        token.isNotEmpty &&
        !courseId.startsWith('course_')) {
      try {
        final res = await ApiClient.delete('/api/courses/$courseId', token: token);
        if (res['status'] != 'success') {
          if (kDebugMode) {
            debugPrint('[COURSE_REPO] deleteCourse rejected: ${res['message']}');
          }
          return;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[COURSE_REPO] deleteCourse error: $e');
        }
        return;
      }
    }
    _courses = _courses.where((c) => c.id != courseId).toList();
    notifyListeners();
    await _persist();
  }

  Future<RubricMutationResult> applyPresetToCourse(String courseId) async {
    final index = _courses.indexWhere((c) => c.id == courseId);
    if (index == -1) {
      return const RubricMutationResult.error('Course not found.');
    }
    final preset = CourseRubricModel.defaultPresetComponents(courseId);
    final token = await _getToken();
    if (token != null && token.isNotEmpty && !courseId.startsWith('course_')) {
      try {
        final res = await ApiClient.put(
          '/api/courses/${Uri.encodeComponent(courseId)}/rubrics',
          {'components': preset.map((c) => c.toMap()).toList()},
          token: token,
        );
        if (res['status'] != 'success') {
          return RubricMutationResult.error(
            res['message']?.toString() ?? 'Failed to save rubric preset.',
          );
        }
      } catch (_) {}
    }

    final updated = List<CourseRubricModel>.from(_courses);
    updated[index] = updated[index].copyWith(components: preset);
    _courses = updated;
    notifyListeners();
    await _persist();
    return const RubricMutationResult.ok();
  }

  Future<RubricMutationResult> addComponent({
    required String courseId,
    required String name,
    required int weightPercent,
    String? assignedTeamId,
    String? assignedTeamName,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const RubricMutationResult.error('Component name is required.');
    }
    if (weightPercent < 1 || weightPercent > 100) {
      return const RubricMutationResult.error(
        'Weight must be between 1% and 100%.',
      );
    }

    final index = _courses.indexWhere((c) => c.id == courseId);
    if (index == -1) {
      return const RubricMutationResult.error('Course not found.');
    }

    final course = _courses[index];
    final nextTotal = course.totalAssignedPercent + weightPercent;
    if (nextTotal > 100) {
      return RubricMutationResult.error(
        'Total rubric weight cannot exceed 100% (remaining: ${course.remainingPercent}%).',
      );
    }

    final duplicateName = course.components.any(
      (c) => c.name.trim().toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicateName) {
      return RubricMutationResult.error(
        'Component "$trimmed" already exists in ${course.courseName}.',
      );
    }

    var compId = 'comp_${DateTime.now().microsecondsSinceEpoch}';
    final token = await _getToken();
    if (token != null && token.isNotEmpty && !courseId.startsWith('course_')) {
      try {
        final res = await ApiClient.post(
          '/api/courses/${Uri.encodeComponent(courseId)}/rubrics',
          {
            'id': compId,
            'name': trimmed,
            'weightPercent': weightPercent,
            if (assignedTeamId != null) 'assignedTeamId': assignedTeamId,
            if (assignedTeamName != null) 'assignedTeamName': assignedTeamName,
          },
          token: token,
        );
        if (res['status'] != 'success') {
          return RubricMutationResult.error(
            res['message']?.toString() ?? 'Failed to add rubric component.',
          );
        }
        if (res['data'] is Map && res['data']['id'] != null) {
          compId = res['data']['id'].toString();
        }
      } catch (_) {}
    }

    final updatedCourses = _clearTeamMatches(
      _courses,
      teamId: assignedTeamId,
      teamName: assignedTeamName,
    );

    final target = updatedCourses[index];
    updatedCourses[index] = target.copyWith(
      components: [
        ...target.components,
        RubricComponentModel(
          id: compId,
          name: trimmed,
          weightPercent: weightPercent,
          assignedTeamId: assignedTeamId,
          assignedTeamName: assignedTeamName,
        ),
      ],
    );
    _courses = updatedCourses;
    notifyListeners();
    await _persist();
    return const RubricMutationResult.ok();
  }

  Future<RubricMutationResult> updateComponent({
    required String courseId,
    required String componentId,
    required String name,
    required int weightPercent,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const RubricMutationResult.error('Component name is required.');
    }
    if (weightPercent < 1 || weightPercent > 100) {
      return const RubricMutationResult.error(
        'Weight must be between 1% and 100%.',
      );
    }

    final courseIndex = _courses.indexWhere((c) => c.id == courseId);
    if (courseIndex == -1) {
      return const RubricMutationResult.error('Course not found.');
    }
    final course = _courses[courseIndex];
    final compIndex =
        course.components.indexWhere((c) => c.id == componentId);
    if (compIndex == -1) {
      return const RubricMutationResult.error('Rubric component not found.');
    }

    final otherTotal = course.components
        .where((c) => c.id != componentId)
        .fold<int>(0, (sum, c) => sum + c.weightPercent);
    if (otherTotal + weightPercent > 100) {
      return RubricMutationResult.error(
        'Total rubric weight cannot exceed 100% (max allowed: ${100 - otherTotal}%).',
      );
    }

    final duplicateName = course.components.any(
      (c) =>
          c.id != componentId &&
          c.name.trim().toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicateName) {
      return RubricMutationResult.error(
        'Component "$trimmed" already exists in ${course.courseName}.',
      );
    }

    final updatedComps = List<RubricComponentModel>.from(course.components);
    updatedComps[compIndex] = updatedComps[compIndex].copyWith(
      name: trimmed,
      weightPercent: weightPercent,
    );

    final token = await _getToken();
    if (token != null && token.isNotEmpty && !courseId.startsWith('course_')) {
      try {
        final res = await ApiClient.put(
          '/api/courses/${Uri.encodeComponent(courseId)}/rubrics/${Uri.encodeComponent(componentId)}',
          {
            'name': trimmed,
            'weightPercent': weightPercent,
          },
          token: token,
        );
        if (res['status'] != 'success') {
          return RubricMutationResult.error(
            res['message']?.toString() ?? 'Failed to update rubric component.',
          );
        }
      } catch (_) {}
    }

    final updatedCourses = List<CourseRubricModel>.from(_courses);
    updatedCourses[courseIndex] = course.copyWith(components: updatedComps);
    _courses = updatedCourses;
    notifyListeners();
    await _persist();
    return const RubricMutationResult.ok();
  }

  Future<void> deleteComponent({
    required String courseId,
    required String componentId,
  }) async {
    final courseIndex = _courses.indexWhere((c) => c.id == courseId);
    if (courseIndex == -1) return;

    final token = await _getToken();
    if (token != null && token.isNotEmpty && !courseId.startsWith('course_')) {
      try {
        await ApiClient.delete(
          '/api/courses/${Uri.encodeComponent(courseId)}/rubrics/${Uri.encodeComponent(componentId)}',
          token: token,
        );
      } catch (_) {}
    }

    final updatedCourses = List<CourseRubricModel>.from(_courses);
    final target = updatedCourses[courseIndex];
    updatedCourses[courseIndex] = target.copyWith(
      components:
          target.components.where((c) => c.id != componentId).toList(),
    );
    _courses = updatedCourses;
    notifyListeners();
    await _persist();
  }

  /// Bidirectionally links [componentId] inside [courseId] to a Team.
  /// Automatically clears any previous link owned by the same team so a team
  /// always maps cleanly to a single rubric source without collisions.
  Future<RubricMutationResult> assignComponentToTeam({
    required String courseId,
    required String componentId,
    required String teamId,
    required String teamName,
  }) async {
    var updatedCourses = _clearTeamMatches(
      _courses,
      teamId: teamId,
      teamName: teamName,
    );

    final courseIndex = updatedCourses.indexWhere((c) => c.id == courseId);
    if (courseIndex == -1) {
      return const RubricMutationResult.error('Course not found.');
    }

    final targetCourse = updatedCourses[courseIndex];
    final compIndex =
        targetCourse.components.indexWhere((c) => c.id == componentId);
    if (compIndex == -1) {
      return const RubricMutationResult.error('Rubric component not found.');
    }

    final updatedComps =
        List<RubricComponentModel>.from(targetCourse.components);
    updatedComps[compIndex] = updatedComps[compIndex].copyWith(
      assignedTeamId: teamId,
      assignedTeamName: teamName,
    );
    updatedCourses[courseIndex] =
        targetCourse.copyWith(components: updatedComps);

    _courses = updatedCourses;
    final linkedMap = buildRubricLinkPayload(
      targetCourse,
      updatedComps[compIndex],
    );
    setSharedTeamRubric(
      teamId: teamId,
      teamName: teamName,
      rubricLink: linkedMap,
    );
    await _persist();
    try {
      final token = await _getToken();
      if (token != null && token.isNotEmpty && teamId.trim().isNotEmpty) {
        await ApiClient.put(
          '/api/groups/${Uri.encodeComponent(teamId.trim())}',
          {'rubricLink': linkedMap},
          token: token,
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[RUBRIC_REPO] assignComponentToTeam remote sync error: $e');
      }
    }
    return const RubricMutationResult.ok();
  }

  Future<void> clearTeamAssignment({
    String? teamId,
    String? teamName,
  }) async {
    _courses = _clearTeamMatches(
      _courses,
      teamId: teamId,
      teamName: teamName,
    );
    if (teamId != null || teamName != null) {
      setSharedTeamRubric(
        teamId: teamId ?? '',
        teamName: teamName ?? '',
        rubricLink: null,
      );
    }
    notifyListeners();
    await _persist();
    try {
      final token = await _getToken();
      if (token != null &&
          token.isNotEmpty &&
          teamId != null &&
          teamId.trim().isNotEmpty) {
        await ApiClient.put(
          '/api/groups/${Uri.encodeComponent(teamId.trim())}',
          {'clearRubricLink': true},
          token: token,
        );
      }
    } catch (_) {}
  }

  List<CourseRubricModel> _clearTeamMatches(
    List<CourseRubricModel> source, {
    String? teamId,
    String? teamName,
  }) {
    final normId = teamId?.trim().toLowerCase() ?? '';
    final normName = _normalizeTeamName(teamName);
    if (normId.isEmpty && normName.isEmpty) {
      return List<CourseRubricModel>.from(source);
    }

    return source.map((course) {
      final updatedComps = course.components.map((comp) {
        final compId = comp.assignedTeamId?.trim().toLowerCase() ?? '';
        final compName = _normalizeTeamName(comp.assignedTeamName);
        final matchesId = normId.isNotEmpty && compId == normId;
        final matchesName = normName.isNotEmpty &&
            compName.isNotEmpty &&
            (compName == normName ||
                compName.contains(normName) ||
                normName.contains(compName));
        if (matchesId || matchesName) {
          return comp.copyWith(clearTeamAssignment: true);
        }
        return comp;
      }).toList();
      return course.copyWith(components: updatedComps);
    }).toList();
  }

  Future<void> _persist() async {
    try {
      final key = await _scopedStorageKey();
      final prefs = await SharedPreferences.getInstance();
      final encoded = json.encode(_courses.map((c) => c.toMap()).toList());
      await prefs.setString(key, encoded);
    } catch (_) {
      // Ignore persistence errors in headless widget test environments.
    }
  }
}
