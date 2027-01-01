import 'dart:convert';
import 'package:shelf/shelf.dart';
import '../../models/course/course_model.dart';

class CourseController {
  static const _jsonHeaders = {'Content-Type': 'application/json'};

  static String? _getUserId(Request req) {
    final user =
        (req.context['user'] ?? req.context['student']) as Map<String, dynamic>?;
    return (user?['idUser'] ?? user?['idStudent']) as String?;
  }

  static Response _unauthorized() {
    return Response(
      401,
      body: jsonEncode({'status': 'error', 'message': 'Unauthorized'}),
      headers: _jsonHeaders,
    );
  }

  // GET /api/courses?q=&scope=mine|global|all
  static Future<Response> listCourses(Request req) async {
    try {
      final idUser = _getUserId(req);
      if (idUser == null) return _unauthorized();

      final query = req.url.queryParameters['q'];
      final scope = req.url.queryParameters['scope'];

      final courses = await CourseModel.findAllForUser(
        idUser,
        query: query,
        scope: scope,
      );
      final customCount = await CourseModel.countCustomByUser(idUser);

      return Response.ok(
        jsonEncode({
          'status': 'success',
          'count': courses.length,
          'customCount': customCount,
          'maxCustomCourses': CourseModel.maxCustomCoursesPerUser,
          'data': courses.map((c) => c.toJson()).toList(),
        }),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[COURSE] listCourses error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal mengambil daftar mata kuliah.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // POST /api/courses
  static Future<Response> createCourse(Request req) async {
    try {
      final idUser = _getUserId(req);
      if (idUser == null) return _unauthorized();

      final bodyText = await req.readAsString();
      if (bodyText.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong.',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Format JSON tidak valid.',
          }),
          headers: _jsonHeaders,
        );
      }

      final rawName = decoded['courseName'] ?? decoded['course'];
      final courseName = rawName?.toString().trim() ?? '';
      if (courseName.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Field courseName wajib diisi.',
          }),
          headers: _jsonHeaders,
        );
      }
      if (courseName.length > 100) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Panjang courseName maksimal 100 karakter.',
          }),
          headers: _jsonHeaders,
        );
      }

      var credits = 3;
      if (decoded.containsKey('credits') && decoded['credits'] != null) {
        final rawCredits = decoded['credits'];
        final parsed = rawCredits is num
            ? rawCredits.toInt()
            : int.tryParse(rawCredits.toString());
        if (parsed == null || parsed < 1 || parsed > 12) {
          return Response.badRequest(
            body: jsonEncode({
              'status': 'error',
              'message': 'Field credits harus berupa angka antara 1 sampai 12.',
            }),
            headers: _jsonHeaders,
          );
        }
        credits = parsed;
      }

      final rawComponents = decoded['components'];
      List<dynamic>? components;
      if (rawComponents != null) {
        if (rawComponents is! List) {
          return Response.badRequest(
            body: jsonEncode({
              'status': 'error',
              'message': 'Field components harus berupa array.',
            }),
            headers: _jsonHeaders,
          );
        }
        components = rawComponents;
      }

      final created = await CourseModel.createCustom(
        idUser: idUser,
        courseName: courseName,
        credits: credits,
        components: components,
      );

      return Response(
        201,
        body: jsonEncode({
          'status': 'success',
          'message': 'Mata kuliah kustom berhasil ditambahkan.',
          'data': created.toJson(),
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({
          'status': 'error',
          'message': 'Format JSON tidak valid.',
        }),
        headers: _jsonHeaders,
      );
    } on CourseLimitExceededException catch (e) {
      return Response.badRequest(
        body: jsonEncode({
          'status': 'error',
          'message': e.message,
        }),
        headers: _jsonHeaders,
      );
    } on CourseRubricValidationException catch (e) {
      return Response.badRequest(
        body: jsonEncode({
          'status': 'error',
          'message': e.message,
        }),
        headers: _jsonHeaders,
      );
    } on DuplicateCourseException catch (e) {
      return Response(
        409,
        body: jsonEncode({
          'status': 'error',
          'message': e.message,
        }),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[COURSE] createCourse error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal menambahkan mata kuliah.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // PUT /api/courses/<idCourse>
  static Future<Response> updateCourse(Request req, String idCourse) async {
    try {
      final idUser = _getUserId(req);
      if (idUser == null) return _unauthorized();

      final bodyText = await req.readAsString();
      if (bodyText.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong.',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Format JSON tidak valid.',
          }),
          headers: _jsonHeaders,
        );
      }

      String? courseName;
      if (decoded.containsKey('courseName') || decoded.containsKey('course')) {
        final rawName = decoded['courseName'] ?? decoded['course'];
        courseName = rawName?.toString().trim() ?? '';
        if (courseName.isEmpty) {
          return Response.badRequest(
            body: jsonEncode({
              'status': 'error',
              'message': 'Field courseName tidak boleh kosong.',
            }),
            headers: _jsonHeaders,
          );
        }
        if (courseName.length > 100) {
          return Response.badRequest(
            body: jsonEncode({
              'status': 'error',
              'message': 'Panjang courseName maksimal 100 karakter.',
            }),
            headers: _jsonHeaders,
          );
        }
      }

      int? credits;
      if (decoded.containsKey('credits') && decoded['credits'] != null) {
        final rawCredits = decoded['credits'];
        final parsed = rawCredits is num
            ? rawCredits.toInt()
            : int.tryParse(rawCredits.toString());
        if (parsed == null || parsed < 1 || parsed > 12) {
          return Response.badRequest(
            body: jsonEncode({
              'status': 'error',
              'message': 'Field credits harus berupa angka antara 1 sampai 12.',
            }),
            headers: _jsonHeaders,
          );
        }
        credits = parsed;
      }

      final updated = await CourseModel.updateCustom(
        idCourse: idCourse,
        idUser: idUser,
        courseName: courseName,
        credits: credits,
      );

      return Response.ok(
        jsonEncode({
          'status': 'success',
          'message': 'Mata kuliah kustom berhasil diperbarui.',
          'data': updated.toJson(),
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({
          'status': 'error',
          'message': 'Format JSON tidak valid.',
        }),
        headers: _jsonHeaders,
      );
    } on CourseNotFoundException catch (e) {
      return Response(
        404,
        body: jsonEncode({
          'status': 'error',
          'message': e.message,
        }),
        headers: _jsonHeaders,
      );
    } on DuplicateCourseException catch (e) {
      return Response(
        409,
        body: jsonEncode({
          'status': 'error',
          'message': e.message,
        }),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[COURSE] updateCourse error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal memperbarui mata kuliah.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // DELETE /api/courses/<idCourse>
  static Future<Response> deleteCourse(Request req, String idCourse) async {
    try {
      final idUser = _getUserId(req);
      if (idUser == null) return _unauthorized();

      await CourseModel.deleteCustom(
        idCourse: idCourse,
        idUser: idUser,
      );

      return Response.ok(
        jsonEncode({
          'status': 'success',
          'message': 'Mata kuliah kustom berhasil dihapus.',
        }),
        headers: _jsonHeaders,
      );
    } on CourseNotFoundException catch (e) {
      return Response(
        404,
        body: jsonEncode({
          'status': 'error',
          'message': e.message,
        }),
        headers: _jsonHeaders,
      );
    } on CourseInUseException catch (e) {
      return Response(
        409,
        body: jsonEncode({
          'status': 'error',
          'message': e.message,
        }),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[COURSE] deleteCourse error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal menghapus mata kuliah.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // GET /api/courses/<idCourse>/rubrics
  static Future<Response> getRubrics(Request req, String idCourse) async {
    try {
      final idUser = _getUserId(req);
      if (idUser == null) return _unauthorized();

      final components = await CourseModel.getRubricComponents(
        idCourse: idCourse,
        idUser: idUser,
      );
      return Response.ok(
        jsonEncode({
          'status': 'success',
          'count': components.length,
          'data': components,
        }),
        headers: _jsonHeaders,
      );
    } on CourseNotFoundException catch (e) {
      return Response(
        404,
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[COURSE] getRubrics error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal mengambil komponen rubrik.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // PUT /api/courses/<idCourse>/rubrics
  static Future<Response> replaceRubrics(Request req, String idCourse) async {
    try {
      final idUser = _getUserId(req);
      if (idUser == null) return _unauthorized();

      final bodyText = await req.readAsString();
      if (bodyText.trim().isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong.',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic> || decoded['components'] is! List) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Field components wajib berupa list komponen.',
          }),
          headers: _jsonHeaders,
        );
      }

      final updated = await CourseModel.replaceRubricComponents(
        idCourse: idCourse,
        idUser: idUser,
        components: decoded['components'] as List<dynamic>,
      );
      return Response.ok(
        jsonEncode({
          'status': 'success',
          'message': 'Rubrik mata kuliah berhasil disimpan.',
          'data': updated.toJson(),
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({'status': 'error', 'message': 'Format JSON tidak valid.'}),
        headers: _jsonHeaders,
      );
    } on CourseRubricValidationException catch (e) {
      return Response.badRequest(
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } on CourseNotFoundException catch (e) {
      return Response(
        404,
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[COURSE] replaceRubrics error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal menyimpan rubrik mata kuliah.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // POST /api/courses/<idCourse>/rubrics
  static Future<Response> addRubricComponent(Request req, String idCourse) async {
    try {
      final idUser = _getUserId(req);
      if (idUser == null) return _unauthorized();

      final bodyText = await req.readAsString();
      if (bodyText.trim().isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong.',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return Response.badRequest(
          body: jsonEncode({'status': 'error', 'message': 'Format JSON tidak valid.'}),
          headers: _jsonHeaders,
        );
      }

      final name = (decoded['name'] ?? '').toString();
      final rawWeight = decoded['weightPercent'] ?? decoded['weight_percent'];
      final weightPercent = rawWeight is num
          ? rawWeight.toInt()
          : int.tryParse(rawWeight?.toString() ?? '');
      if (weightPercent == null) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Field weightPercent wajib berupa angka.',
          }),
          headers: _jsonHeaders,
        );
      }

      final created = await CourseModel.addRubricComponent(
        idCourse: idCourse,
        idUser: idUser,
        name: name,
        weightPercent: weightPercent,
        assignedTeamId:
            (decoded['assignedTeamId'] ?? decoded['assigned_team_id'])?.toString(),
        assignedTeamName:
            (decoded['assignedTeamName'] ?? decoded['assigned_team_name'])?.toString(),
        isPreset: decoded['isPreset'] == true || decoded['is_preset'] == true,
        componentId: decoded['id']?.toString(),
      );

      return Response(
        201,
        body: jsonEncode({
          'status': 'success',
          'message': 'Komponen rubrik berhasil ditambahkan.',
          'data': created,
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({'status': 'error', 'message': 'Format JSON tidak valid.'}),
        headers: _jsonHeaders,
      );
    } on CourseRubricValidationException catch (e) {
      return Response.badRequest(
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } on DuplicateCourseException catch (e) {
      return Response(
        409,
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } on CourseNotFoundException catch (e) {
      return Response(
        404,
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[COURSE] addRubricComponent error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal menambahkan komponen rubrik.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // PUT /api/courses/<idCourse>/rubrics/<componentId>
  static Future<Response> updateRubricComponent(
    Request req,
    String idCourse,
    String componentId,
  ) async {
    try {
      final idUser = _getUserId(req);
      if (idUser == null) return _unauthorized();

      final bodyText = await req.readAsString();
      if (bodyText.trim().isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong.',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return Response.badRequest(
          body: jsonEncode({'status': 'error', 'message': 'Format JSON tidak valid.'}),
          headers: _jsonHeaders,
        );
      }

      final name = (decoded['name'] ?? '').toString();
      final rawWeight = decoded['weightPercent'] ?? decoded['weight_percent'];
      final weightPercent = rawWeight is num
          ? rawWeight.toInt()
          : int.tryParse(rawWeight?.toString() ?? '');
      if (weightPercent == null) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Field weightPercent wajib berupa angka.',
          }),
          headers: _jsonHeaders,
        );
      }

      final updated = await CourseModel.updateRubricComponent(
        idCourse: idCourse,
        idUser: idUser,
        componentId: componentId,
        name: name,
        weightPercent: weightPercent,
        assignedTeamId:
            (decoded['assignedTeamId'] ?? decoded['assigned_team_id'])?.toString(),
        assignedTeamName:
            (decoded['assignedTeamName'] ?? decoded['assigned_team_name'])?.toString(),
      );

      return Response.ok(
        jsonEncode({
          'status': 'success',
          'message': 'Komponen rubrik berhasil diperbarui.',
          'data': updated,
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({'status': 'error', 'message': 'Format JSON tidak valid.'}),
        headers: _jsonHeaders,
      );
    } on CourseRubricValidationException catch (e) {
      return Response.badRequest(
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } on DuplicateCourseException catch (e) {
      return Response(
        409,
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } on CourseNotFoundException catch (e) {
      return Response(
        404,
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[COURSE] updateRubricComponent error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal memperbarui komponen rubrik.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // DELETE /api/courses/<idCourse>/rubrics/<componentId>
  static Future<Response> deleteRubricComponent(
    Request req,
    String idCourse,
    String componentId,
  ) async {
    try {
      final idUser = _getUserId(req);
      if (idUser == null) return _unauthorized();

      await CourseModel.deleteRubricComponent(
        idCourse: idCourse,
        idUser: idUser,
        componentId: componentId,
      );

      return Response.ok(
        jsonEncode({
          'status': 'success',
          'message': 'Komponen rubrik berhasil dihapus.',
        }),
        headers: _jsonHeaders,
      );
    } on CourseNotFoundException catch (e) {
      return Response(
        404,
        body: jsonEncode({'status': 'error', 'message': e.message}),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[COURSE] deleteRubricComponent error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal menghapus komponen rubrik.',
        }),
        headers: _jsonHeaders,
      );
    }
  }
}
