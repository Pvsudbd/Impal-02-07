import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../../config/db.dart';

/// Thrown when a rubric weight or component validation fails.
class CourseRubricValidationException implements Exception {
  final String message;

  CourseRubricValidationException(this.message);

  @override
  String toString() => message;
}

/// Thrown when a user attempts to exceed the 30 custom courses quota.
class CourseLimitExceededException implements Exception {
  final String message;

  CourseLimitExceededException([
    this.message =
        'Batas maksimal 30 mata kuliah kustom per pengguna telah tercapai.',
  ]);

  @override
  String toString() => message;
}

/// Thrown when a course name conflicts with an existing global or user course.
class DuplicateCourseException implements Exception {
  final String message;

  DuplicateCourseException([
    this.message = 'Mata kuliah dengan nama tersebut sudah ada.',
  ]);

  @override
  String toString() => message;
}

/// Thrown when attempting to delete a custom course still referenced by schedules.
class CourseInUseException implements Exception {
  final String message;

  CourseInUseException([
    this.message =
        'Mata kuliah tidak dapat dihapus karena masih digunakan pada jadwal.',
  ]);

  @override
  String toString() => message;
}

/// Thrown when a course does not exist or is not owned/accessible by the user.
class CourseNotFoundException implements Exception {
  final String message;

  CourseNotFoundException([
    this.message = 'Mata kuliah tidak ditemukan.',
  ]);

  @override
  String toString() => message;
}

class CourseModel {
  static const _uuid = Uuid();
  static const int maxCustomCoursesPerUser = 30;
  static bool _rubricColAvailable = false;

  static Future<bool> supportsRubricComponentsColumn({
    DbTransaction? tx,
  }) async {
    if (_rubricColAvailable) return true;
    const sql = '''
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'course'
        AND column_name = 'rubric_components'
      LIMIT 1
    ''';
    final res =
        tx != null ? await tx.query(sql, {}) : await Database.query(sql, {});
    if (res.rows.isNotEmpty) {
      _rubricColAvailable = true;
    }
    return _rubricColAvailable;
  }

  static List<Map<String, dynamic>> parseRubricComponents(dynamic raw) {
    if (raw == null) return const [];
    dynamic decoded = raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        return const [];
      }
    }
    if (decoded is! List) return const [];
    final result = <Map<String, dynamic>>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final m = Map<String, dynamic>.from(item);
      final id = (m['id'] ?? '').toString().trim();
      final name = (m['name'] ?? '').toString().trim();
      final rawWeight = m['weight_percent'] ?? m['weightPercent'] ?? 0;
      final weight = rawWeight is num
          ? rawWeight.toInt()
          : (int.tryParse(rawWeight.toString()) ?? 0);
      if (name.isEmpty || weight < 1 || weight > 100) continue;
      result.add({
        'id': id.isNotEmpty ? id : 'comp_${_uuid.v4()}',
        'name': name.length > 80 ? name.substring(0, 80) : name,
        'weight_percent': weight,
        'assigned_team_id':
            (m['assigned_team_id'] ?? m['assignedTeamId'])?.toString(),
        'assigned_team_name':
            (m['assigned_team_name'] ?? m['assignedTeamName'])?.toString(),
        'is_preset': m['is_preset'] == true || m['isPreset'] == true,
      });
    }
    return result;
  }

  static List<Map<String, dynamic>> validateAndNormalizeComponents(
    List<dynamic> rawList,
  ) {
    final normalized = <Map<String, dynamic>>[];
    final seenNames = <String>{};
    var totalWeight = 0;

    for (final item in rawList) {
      if (item is! Map) {
        throw CourseRubricValidationException(
          'Setiap komponen rubrik harus berupa objek JSON.',
        );
      }
      final m = Map<String, dynamic>.from(item);
      final name = (m['name'] ?? '').toString().trim();
      if (name.isEmpty) {
        throw CourseRubricValidationException(
          'Nama komponen rubrik wajib diisi.',
        );
      }
      if (name.length > 80) {
        throw CourseRubricValidationException(
          'Nama komponen rubrik maksimal 80 karakter.',
        );
      }
      if (!seenNames.add(name.toLowerCase())) {
        throw CourseRubricValidationException(
          'Komponen "$name" sudah ada pada mata kuliah ini.',
        );
      }
      final rawWeight = m['weight_percent'] ?? m['weightPercent'];
      final weight = rawWeight is num
          ? rawWeight.toInt()
          : int.tryParse(rawWeight?.toString() ?? '');
      if (weight == null || weight < 1 || weight > 100) {
        throw CourseRubricValidationException(
          'Bobot komponen harus antara 1% sampai 100%.',
        );
      }
      totalWeight += weight;
      if (totalWeight > 100) {
        throw CourseRubricValidationException(
          'Total bobot rubrik tidak boleh melebihi 100%.',
        );
      }
      final rawId = (m['id'] ?? '').toString().trim();
      normalized.add({
        'id': rawId.isNotEmpty ? rawId : 'comp_${_uuid.v4()}',
        'name': name,
        'weight_percent': weight,
        'assigned_team_id':
            (m['assigned_team_id'] ?? m['assignedTeamId'])?.toString(),
        'assigned_team_name':
            (m['assigned_team_name'] ?? m['assignedTeamName'])?.toString(),
        'is_preset': m['is_preset'] == true || m['isPreset'] == true,
      });
    }
    return normalized;
  }

  final String idCourse;
  final String? idUser;
  final String courseName;
  final int credits;
  final List<Map<String, dynamic>> rubricComponents;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  CourseModel({
    required this.idCourse,
    this.idUser,
    required this.courseName,
    required this.credits,
    this.rubricComponents = const [],
    this.createdAt,
    this.updatedAt,
  });

  bool get isCustom => idUser != null;

  factory CourseModel.fromRow(Map<String, dynamic> row) {
    DateTime? parseTs(dynamic raw) {
      if (raw == null) return null;
      if (raw is DateTime) return raw;
      return DateTime.tryParse(raw.toString());
    }

    return CourseModel(
      idCourse: row['id_course']?.toString() ?? '',
      idUser: row['id_user']?.toString(),
      courseName: row['course_name']?.toString() ?? '',
      credits: int.tryParse(row['credits']?.toString() ?? '3') ?? 3,
      rubricComponents: parseRubricComponents(row['rubric_components']),
      createdAt: parseTs(row['created_at']),
      updatedAt: parseTs(row['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'idCourse': idCourse,
      'idUser': idUser,
      'courseName': courseName,
      'credits': credits,
      'isCustom': isCustom,
      'components': rubricComponents,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  static Future<List<CourseModel>> findAllForUser(
    String idUser, {
    String? query,
    String? scope,
  }) async {
    final normalizedScope = scope?.trim().toLowerCase();
    final conditions = <String>[];
    final params = <String, dynamic>{};

    if (normalizedScope == 'mine') {
      conditions.add('id_user = :idUser');
      params['idUser'] = idUser;
    } else if (normalizedScope == 'global') {
      conditions.add('id_user IS NULL');
    } else {
      conditions.add('(id_user IS NULL OR id_user = :idUser)');
      params['idUser'] = idUser;
    }

    final trimmedQuery = query?.trim();
    if (trimmedQuery != null && trimmedQuery.isNotEmpty) {
      conditions.add('LOWER(course_name) LIKE LOWER(:q)');
      params['q'] = '%$trimmedQuery%';
    }

    final hasRubricCol = await supportsRubricComponentsColumn();
    final rubricCol = hasRubricCol ? ', rubric_components' : '';
    final sql = '''
      SELECT id_course, id_user, course_name, credits$rubricCol, created_at, updated_at
      FROM course
      WHERE ${conditions.join(' AND ')}
      ORDER BY (id_user IS NULL) ASC, LOWER(course_name) ASC
    ''';

    final results = await Database.query(sql, params);
    return results.rows.map((r) => CourseModel.fromRow(r.assoc())).toList();
  }

  static Future<int> countCustomByUser(
    String idUser, {
    DbTransaction? tx,
  }) async {
    const sql = 'SELECT COUNT(*) FROM course WHERE id_user = :idUser';
    final params = {'idUser': idUser};
    final result =
        tx != null ? await tx.query(sql, params) : await Database.query(sql, params);
    if (result.rows.isEmpty) return 0;
    return int.tryParse(result.rows.first.colAt(0)?.toString() ?? '0') ?? 0;
  }

  static Future<String> resolveOrCreateForSchedule(
    DbTransaction tx, {
    required String idUser,
    String? idCourse,
    String? courseName,
    int credits = 3,
  }) async {
    final cleanIdCourse = idCourse?.trim();
    if (cleanIdCourse != null && cleanIdCourse.isNotEmpty) {
      final found = await tx.query(
        '''
        SELECT id_course
        FROM course
        WHERE id_course = :idCourse AND (id_user IS NULL OR id_user = :idUser)
        LIMIT 1
        ''',
        {'idCourse': cleanIdCourse, 'idUser': idUser},
      );
      if (found.rows.isEmpty) {
        throw CourseNotFoundException();
      }
      return cleanIdCourse;
    }

    final rawName = courseName?.trim() ?? '';
    if (rawName.isEmpty) {
      throw ArgumentError('Nama mata kuliah wajib diisi.');
    }
    final safeName = rawName.length > 100 ? rawName.substring(0, 100) : rawName;

    final existing = await tx.query(
      '''
      SELECT id_course
      FROM course
      WHERE LOWER(TRIM(course_name)) = LOWER(:name)
        AND (id_user = :idUser OR id_user IS NULL)
      ORDER BY (id_user IS NULL) ASC
      LIMIT 1
      ''',
      {'name': safeName, 'idUser': idUser},
    );
    if (existing.rows.isNotEmpty) {
      return existing.rows.first.assoc()['id_course'].toString();
    }

    final customCount = await countCustomByUser(idUser, tx: tx);
    if (customCount >= maxCustomCoursesPerUser) {
      throw CourseLimitExceededException();
    }

    final newId = _uuid.v4();
    await tx.query(
      '''
      INSERT INTO course (id_course, id_user, course_name, credits, created_at, updated_at)
      VALUES (:idCourse, :idUser, :courseName, :credits, NOW(), NOW())
      ''',
      {
        'idCourse': newId,
        'idUser': idUser,
        'courseName': safeName,
        'credits': credits,
      },
    );
    return newId;
  }

  static Future<CourseModel> createCustom({
    required String idUser,
    required String courseName,
    int credits = 3,
    List<dynamic>? components,
  }) async {
    final trimmedName = courseName.trim();
    final safeName =
        trimmedName.length > 100 ? trimmedName.substring(0, 100) : trimmedName;
    final normalizedComponents = components != null
        ? validateAndNormalizeComponents(components)
        : const <Map<String, dynamic>>[];

    return await Database.transaction((tx) async {
      final duplicate = await tx.query(
        '''
        SELECT id_course
        FROM course
        WHERE LOWER(TRIM(course_name)) = LOWER(:name)
          AND (id_user = :idUser OR id_user IS NULL)
        LIMIT 1
        ''',
        {'name': safeName, 'idUser': idUser},
      );
      if (duplicate.rows.isNotEmpty) {
        throw DuplicateCourseException();
      }

      final customCount = await countCustomByUser(idUser, tx: tx);
      if (customCount >= maxCustomCoursesPerUser) {
        throw CourseLimitExceededException();
      }

      final newId = _uuid.v4();
      final hasRubricCol = await supportsRubricComponentsColumn(tx: tx);
      final inserted = hasRubricCol
          ? await tx.query(
              '''
              INSERT INTO course (id_course, id_user, course_name, credits, rubric_components, created_at, updated_at)
              VALUES (:idCourse, :idUser, :courseName, :credits, :rubricComponents::jsonb, NOW(), NOW())
              RETURNING id_course, id_user, course_name, credits, rubric_components, created_at, updated_at
              ''',
              {
                'idCourse': newId,
                'idUser': idUser,
                'courseName': safeName,
                'credits': credits,
                'rubricComponents': jsonEncode(normalizedComponents),
              },
            )
          : await tx.query(
              '''
              INSERT INTO course (id_course, id_user, course_name, credits, created_at, updated_at)
              VALUES (:idCourse, :idUser, :courseName, :credits, NOW(), NOW())
              RETURNING id_course, id_user, course_name, credits, created_at, updated_at
              ''',
              {
                'idCourse': newId,
                'idUser': idUser,
                'courseName': safeName,
                'credits': credits,
              },
            );

      return CourseModel.fromRow(inserted.rows.first.assoc());
    });
  }

  static Future<CourseModel> updateCustom({
    required String idCourse,
    required String idUser,
    String? courseName,
    int? credits,
  }) async {
    return await Database.transaction((tx) async {
      final hasRubricCol = await supportsRubricComponentsColumn(tx: tx);
      final rubricCol = hasRubricCol ? ', rubric_components' : '';
      final owned = await tx.query(
        '''
        SELECT id_course, id_user, course_name, credits$rubricCol, created_at, updated_at
        FROM course
        WHERE id_course = :idCourse AND id_user = :idUser
        LIMIT 1
        ''',
        {'idCourse': idCourse, 'idUser': idUser},
      );
      if (owned.rows.isEmpty) {
        throw CourseNotFoundException(
          'Mata kuliah kustom tidak ditemukan atau bukan milik Anda.',
        );
      }

      final updates = <String>[];
      final params = <String, dynamic>{
        'idCourse': idCourse,
        'idUser': idUser,
      };

      if (courseName != null) {
        final trimmedName = courseName.trim();
        final safeName =
            trimmedName.length > 100 ? trimmedName.substring(0, 100) : trimmedName;

        final duplicate = await tx.query(
          '''
          SELECT id_course
          FROM course
          WHERE LOWER(TRIM(course_name)) = LOWER(:name)
            AND (id_user = :idUser OR id_user IS NULL)
            AND id_course != :idCourse
          LIMIT 1
          ''',
          {'name': safeName, 'idUser': idUser, 'idCourse': idCourse},
        );
        if (duplicate.rows.isNotEmpty) {
          throw DuplicateCourseException();
        }

        updates.add('course_name = :courseName');
        params['courseName'] = safeName;
      }

      if (credits != null) {
        updates.add('credits = :credits');
        params['credits'] = credits;
      }

      if (updates.isEmpty) {
        return CourseModel.fromRow(owned.rows.first.assoc());
      }

      updates.add('updated_at = NOW()');
      final updated = await tx.query(
        '''
        UPDATE course
        SET ${updates.join(', ')}
        WHERE id_course = :idCourse AND id_user = :idUser
        RETURNING id_course, id_user, course_name, credits$rubricCol, created_at, updated_at
        ''',
        params,
      );

      return CourseModel.fromRow(updated.rows.first.assoc());
    });
  }

  static Future<void> deleteCustom({
    required String idCourse,
    required String idUser,
  }) async {
    await Database.transaction((tx) async {
      final owned = await tx.query(
        '''
        SELECT id_course
        FROM course
        WHERE id_course = :idCourse AND id_user = :idUser
        LIMIT 1
        ''',
        {'idCourse': idCourse, 'idUser': idUser},
      );
      if (owned.rows.isEmpty) {
        throw CourseNotFoundException(
          'Mata kuliah kustom tidak ditemukan atau bukan milik Anda.',
        );
      }

      final inUseRes = await tx.query(
        'SELECT COUNT(*) FROM course_schedule WHERE id_course = :idCourse',
        {'idCourse': idCourse},
      );
      final inUseCount = int.tryParse(
            inUseRes.rows.isNotEmpty
                ? inUseRes.rows.first.colAt(0)?.toString() ?? '0'
                : '0',
          ) ??
          0;
      if (inUseCount > 0) {
        throw CourseInUseException();
      }

      await tx.query(
        'DELETE FROM course WHERE id_course = :idCourse AND id_user = :idUser',
        {'idCourse': idCourse, 'idUser': idUser},
      );
    });
  }

  /// Removes a user-owned custom course when it is no longer referenced by any
  /// `course_schedule` or `task`. Never touches global courses (`id_user IS NULL`).
  static Future<bool> cleanupUnusedCustomCourse(
    DbTransaction tx, {
    required String idCourse,
    required String idUser,
  }) async {
    final result = await tx.query(
      '''
      DELETE FROM course
      WHERE id_course = :idCourse
        AND id_user = :idUser
        AND NOT EXISTS (
          SELECT 1 FROM course_schedule cs WHERE cs.id_course = course.id_course
        )
        AND NOT EXISTS (
          SELECT 1 FROM task t WHERE t.id_course = course.id_course
        )
      ''',
      {'idCourse': idCourse, 'idUser': idUser},
    );
    return result.affectedRows > 0;
  }

  static Future<CourseModel> _requireOwnedCourseForRubric(
    DbTransaction tx, {
    required String idCourse,
    required String idUser,
  }) async {
    final hasRubricCol = await supportsRubricComponentsColumn(tx: tx);
    if (!hasRubricCol) {
      throw CourseRubricValidationException(
        'Kolom rubric_components belum tersedia pada database.',
      );
    }
    final res = await tx.query(
      '''
      SELECT id_course, id_user, course_name, credits, rubric_components, created_at, updated_at
      FROM course
      WHERE id_course = :idCourse AND id_user = :idUser
      LIMIT 1
      ''',
      {'idCourse': idCourse, 'idUser': idUser},
    );
    if (res.rows.isEmpty) {
      throw CourseNotFoundException(
        'Mata kuliah tidak ditemukan atau bukan milik Anda.',
      );
    }
    return CourseModel.fromRow(res.rows.first.assoc());
  }

  static Future<List<Map<String, dynamic>>> getRubricComponents({
    required String idCourse,
    required String idUser,
  }) async {
    final hasRubricCol = await supportsRubricComponentsColumn();
    final rubricCol = hasRubricCol ? ', rubric_components' : '';
    final res = await Database.query(
      '''
      SELECT id_course, id_user, course_name, credits$rubricCol
      FROM course
      WHERE id_course = :idCourse AND (id_user = :idUser OR id_user IS NULL)
      LIMIT 1
      ''',
      {'idCourse': idCourse, 'idUser': idUser},
    );
    if (res.rows.isEmpty) {
      throw CourseNotFoundException('Mata kuliah tidak ditemukan.');
    }
    if (!hasRubricCol) return const [];
    return parseRubricComponents(res.rows.first.assoc()['rubric_components']);
  }

  static Future<CourseModel> replaceRubricComponents({
    required String idCourse,
    required String idUser,
    required List<dynamic> components,
  }) async {
    final normalized = validateAndNormalizeComponents(components);
    return Database.transaction((tx) async {
      await _requireOwnedCourseForRubric(
        tx,
        idCourse: idCourse,
        idUser: idUser,
      );
      final updated = await tx.query(
        '''
        UPDATE course
        SET rubric_components = :rubricComponents::jsonb, updated_at = NOW()
        WHERE id_course = :idCourse AND id_user = :idUser
        RETURNING id_course, id_user, course_name, credits, rubric_components, created_at, updated_at
        ''',
        {
          'idCourse': idCourse,
          'idUser': idUser,
          'rubricComponents': jsonEncode(normalized),
        },
      );
      return CourseModel.fromRow(updated.rows.first.assoc());
    });
  }

  static Future<Map<String, dynamic>> addRubricComponent({
    required String idCourse,
    required String idUser,
    required String name,
    required int weightPercent,
    String? assignedTeamId,
    String? assignedTeamName,
    bool isPreset = false,
    String? componentId,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw CourseRubricValidationException('Nama komponen rubrik wajib diisi.');
    }
    if (trimmedName.length > 80) {
      throw CourseRubricValidationException(
        'Nama komponen rubrik maksimal 80 karakter.',
      );
    }
    if (weightPercent < 1 || weightPercent > 100) {
      throw CourseRubricValidationException(
        'Bobot komponen harus antara 1% sampai 100%.',
      );
    }

    return Database.transaction((tx) async {
      final course = await _requireOwnedCourseForRubric(
        tx,
        idCourse: idCourse,
        idUser: idUser,
      );
      final list = List<Map<String, dynamic>>.from(course.rubricComponents);
      final duplicate = list.any(
        (c) =>
            (c['name'] ?? '').toString().trim().toLowerCase() ==
            trimmedName.toLowerCase(),
      );
      if (duplicate) {
        throw DuplicateCourseException(
          'Komponen "$trimmedName" sudah ada pada mata kuliah ini.',
        );
      }

      final currentTotal = list.fold<int>(
        0,
        (sum, c) => sum + ((c['weight_percent'] as num?)?.toInt() ?? 0),
      );
      if (currentTotal + weightPercent > 100) {
        throw CourseRubricValidationException(
          'Total bobot rubrik tidak boleh melebihi 100% (sisa: ${100 - currentTotal}%).',
        );
      }

      final created = <String, dynamic>{
        'id': (componentId != null && componentId.trim().isNotEmpty)
            ? componentId.trim()
            : 'comp_${_uuid.v4()}',
        'name': trimmedName,
        'weight_percent': weightPercent,
        'assigned_team_id': assignedTeamId?.trim().isNotEmpty == true
            ? assignedTeamId!.trim()
            : null,
        'assigned_team_name': assignedTeamName?.trim().isNotEmpty == true
            ? assignedTeamName!.trim()
            : null,
        'is_preset': isPreset,
      };
      list.add(created);

      await tx.query(
        '''
        UPDATE course
        SET rubric_components = :rubricComponents::jsonb, updated_at = NOW()
        WHERE id_course = :idCourse AND id_user = :idUser
        ''',
        {
          'idCourse': idCourse,
          'idUser': idUser,
          'rubricComponents': jsonEncode(list),
        },
      );
      return created;
    });
  }

  static Future<Map<String, dynamic>> updateRubricComponent({
    required String idCourse,
    required String idUser,
    required String componentId,
    required String name,
    required int weightPercent,
    String? assignedTeamId,
    String? assignedTeamName,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw CourseRubricValidationException('Nama komponen rubrik wajib diisi.');
    }
    if (trimmedName.length > 80) {
      throw CourseRubricValidationException(
        'Nama komponen rubrik maksimal 80 karakter.',
      );
    }
    if (weightPercent < 1 || weightPercent > 100) {
      throw CourseRubricValidationException(
        'Bobot komponen harus antara 1% sampai 100%.',
      );
    }

    return Database.transaction((tx) async {
      final course = await _requireOwnedCourseForRubric(
        tx,
        idCourse: idCourse,
        idUser: idUser,
      );
      final list = List<Map<String, dynamic>>.from(course.rubricComponents);
      final idx = list.indexWhere((c) => c['id']?.toString() == componentId);
      if (idx == -1) {
        throw CourseNotFoundException('Komponen rubrik tidak ditemukan.');
      }

      final duplicate = list.any(
        (c) =>
            c['id']?.toString() != componentId &&
            (c['name'] ?? '').toString().trim().toLowerCase() ==
                trimmedName.toLowerCase(),
      );
      if (duplicate) {
        throw DuplicateCourseException(
          'Komponen "$trimmedName" sudah ada pada mata kuliah ini.',
        );
      }

      final otherTotal = list
          .where((c) => c['id']?.toString() != componentId)
          .fold<int>(
            0,
            (sum, c) => sum + ((c['weight_percent'] as num?)?.toInt() ?? 0),
          );
      if (otherTotal + weightPercent > 100) {
        throw CourseRubricValidationException(
          'Total bobot rubrik tidak boleh melebihi 100% (maks: ${100 - otherTotal}%).',
        );
      }

      final prev = list[idx];
      final updatedComp = <String, dynamic>{
        'id': componentId,
        'name': trimmedName,
        'weight_percent': weightPercent,
        'assigned_team_id': assignedTeamId ?? prev['assigned_team_id'],
        'assigned_team_name': assignedTeamName ?? prev['assigned_team_name'],
        'is_preset': prev['is_preset'] == true,
      };
      list[idx] = updatedComp;

      await tx.query(
        '''
        UPDATE course
        SET rubric_components = :rubricComponents::jsonb, updated_at = NOW()
        WHERE id_course = :idCourse AND id_user = :idUser
        ''',
        {
          'idCourse': idCourse,
          'idUser': idUser,
          'rubricComponents': jsonEncode(list),
        },
      );
      return updatedComp;
    });
  }

  static Future<void> deleteRubricComponent({
    required String idCourse,
    required String idUser,
    required String componentId,
  }) async {
    await Database.transaction((tx) async {
      final course = await _requireOwnedCourseForRubric(
        tx,
        idCourse: idCourse,
        idUser: idUser,
      );
      final list = List<Map<String, dynamic>>.from(course.rubricComponents);
      final before = list.length;
      list.removeWhere((c) => c['id']?.toString() == componentId);
      if (list.length == before) {
        throw CourseNotFoundException('Komponen rubrik tidak ditemukan.');
      }
      await tx.query(
        '''
        UPDATE course
        SET rubric_components = :rubricComponents::jsonb, updated_at = NOW()
        WHERE id_course = :idCourse AND id_user = :idUser
        ''',
        {
          'idCourse': idCourse,
          'idUser': idUser,
          'rubricComponents': jsonEncode(list),
        },
      );
    });
  }
}
