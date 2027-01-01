import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../../controllers/course/course_controller.dart';
import '../../middleware/auth/auth_middleware.dart';

class CourseRoutes {
  Handler get router {
    final router = Router();
    final authPipeline = const Pipeline().addMiddleware(checkAuthMiddleware());

    router.get(
      '/',
      authPipeline.addHandler(CourseController.listCourses),
    );

    router.post(
      '/',
      authPipeline.addHandler(CourseController.createCourse),
    );

    router.put(
      '/<idCourse>',
      (Request req, String idCourse) => authPipeline.addHandler(
        (Request r) => CourseController.updateCourse(r, idCourse),
      )(req),
    );

    router.delete(
      '/<idCourse>',
      (Request req, String idCourse) => authPipeline.addHandler(
        (Request r) => CourseController.deleteCourse(r, idCourse),
      )(req),
    );

    // ─── COURSE GRADING RUBRIC COMPONENTS ─────────────────────────────────────
    router.get(
      '/<idCourse>/rubrics',
      (Request req, String idCourse) => authPipeline.addHandler(
        (Request r) => CourseController.getRubrics(r, idCourse),
      )(req),
    );

    router.put(
      '/<idCourse>/rubrics',
      (Request req, String idCourse) => authPipeline.addHandler(
        (Request r) => CourseController.replaceRubrics(r, idCourse),
      )(req),
    );

    router.post(
      '/<idCourse>/rubrics',
      (Request req, String idCourse) => authPipeline.addHandler(
        (Request r) => CourseController.addRubricComponent(r, idCourse),
      )(req),
    );

    router.put(
      '/<idCourse>/rubrics/<componentId>',
      (Request req, String idCourse, String componentId) =>
          authPipeline.addHandler(
        (Request r) => CourseController.updateRubricComponent(
          r,
          idCourse,
          componentId,
        ),
      )(req),
    );

    router.delete(
      '/<idCourse>/rubrics/<componentId>',
      (Request req, String idCourse, String componentId) =>
          authPipeline.addHandler(
        (Request r) => CourseController.deleteRubricComponent(
          r,
          idCourse,
          componentId,
        ),
      )(req),
    );

    return router;
  }
}
