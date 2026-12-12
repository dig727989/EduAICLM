import 'dart:convert';
import 'package:edu_ai_clm/main.dart';
import 'package:edu_ai_clm/models/apunte.dart';
import 'package:edu_ai_clm/models/curso.dart';
import 'package:edu_ai_clm/models/tarea.dart';
import 'package:edu_ai_clm/services/moodle_scraper_service.dart';
import 'package:edu_ai_clm/services/session_service.dart';
import 'package:edu_ai_clm/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const String _sampleMoodleCourseHtml = '''
<!DOCTYPE html>
<html lang="es">
<body id="page-course-view-topics" class="format-topics loggedin">
  <ul class="topics">
    <li id="section-1" class="section course-section main clearfix" data-for="section">
      <h3 class="sectionname">Unidad 1: Arquitectura Móvil</h3>
      <ul class="section m-0 p-0 img-text">
        <li class="activity activity-wrapper assign modtype_assign" id="module-901" data-for="cmitem" data-id="901">
          <div class="activity-item">
            <div class="activityname">
              <a href="https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=901" class="aalink stretched-link">
                <span class="instancename">Entrega Proyecto Flutter<span class="accesshide "> Tarea</span></span>
              </a>
            </div>
            <div data-region="activity-dates" class="activity-dates">
              <div><strong>Cierre:</strong> martes, 16 de diciembre de 2026, 23:59</div>
            </div>
            <div data-region="completion-info" class="completion-info">
              <button class="btn btn-outline-secondary">Marcar como hecho</button>
            </div>
          </div>
        </li>
        <li class="activity activity-wrapper assign modtype_assign" id="module-902" data-for="cmitem" data-id="902">
          <div class="activity-item">
            <div class="activityname">
              <a href="https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=902" class="aalink stretched-link">
                <span class="instancename">Práctica 1: Dart Básico<span class="accesshide "> Tarea</span></span>
              </a>
            </div>
            <div data-region="completion-info" class="completion-info">
              <span class="badge bg-success">Hecho</span>
            </div>
          </div>
        </li>
        <li class="activity activity-wrapper resource modtype_resource" id="module-903" data-for="cmitem" data-id="903">
          <div class="activity-item">
            <img class="activityicon" src="/theme/image.php/boost/core/1/f/pdf" alt="" />
            <div class="activityname">
              <a href="https://aulasciclos2627.castillalamancha.es/mod/resource/view.php?id=903" class="aalink">
                <span class="instancename">Guía Oficial Flutter 3<span class="accesshide "> Archivo</span></span>
              </a>
            </div>
          </div>
        </li>
        <li class="activity activity-wrapper folder modtype_folder" id="module-904" data-for="cmitem" data-id="904">
          <div class="activity-item">
            <div class="activityname">
              <a href="/mod/folder/view.php?id=904" class="aalink">
                <span class="instancename">Ejemplos de Código<span class="accesshide "> Carpeta</span></span>
              </a>
            </div>
          </div>
        </li>
        <li class="activity activity-wrapper url modtype_url" id="module-905" data-for="cmitem" data-id="905">
          <div class="activity-item">
            <div class="activityname">
              <a href="https://aulasciclos2627.castillalamancha.es/mod/url/view.php?id=905" class="aalink">
                <span class="instancename">Documentación Dart.dev<span class="accesshide "> URL</span></span>
              </a>
            </div>
          </div>
        </li>
      </ul>
    </li>
  </ul>
</body>
</html>
''';

void main() {
  testWidgets(
    'Navegación por las 4 secciones, acceso a Aula Ciclos 26/27 y estado Conectado',
    (WidgetTester tester) async {
      final sessionService = SessionService.forTesting();

      await tester.pumpWidget(EduAiClmApp(sessionService: sessionService));

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.scaffoldBackground);
      expect(find.text('Sin sesión'), findsOneWidget);

      // Simular captura nativa en aulasciclos2627.castillalamancha.es
      sessionService.updateSession(
        moodleSession: 'moodle_sess_9876543210abcdef',
        sesskey: 'S3ssK3yClm2026',
        baseUrl: 'https://aulasciclos2627.castillalamancha.es',
        sourceUrl:
            'https://aulasciclos2627.castillalamancha.es/my/courses.php',
      );
      await tester.pumpAndSettle();

      expect(find.text('Conectado'), findsOneWidget);
      expect(
        sessionService.baseUrl,
        equals('https://aulasciclos2627.castillalamancha.es'),
      );

      // Cambiar a "Aula Web" y comprobar URL inicial y acceso rápido a EducamosCLM
      await tester.tap(find.text('Aula Web'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'https://aulasciclos2627.castillalamancha.es/my/courses.php',
        ),
        findsWidgets,
      );
      expect(find.text('Portal EducamosCLM'), findsOneWidget);
    },
  );

  test('MoodleScraperService extrae tareas y apuntes desde HTML Moodle 4.x', () {
    const curso = Curso(
      id: '305',
      codigo: 'PMDM',
      nombre: 'Programación Multimedia y Dispositivos Móviles',
      urlAulaVirtual:
          'https://aulasciclos2627.castillalamancha.es/course/view.php?id=305',
    );

    final resultado = MoodleScraperService.parseCourseHtml(
      _sampleMoodleCourseHtml,
      curso: curso,
      baseUrl: 'https://aulasciclos2627.castillalamancha.es',
    );

    // 2 tareas (mod/assign): una pendiente con fecha y otra entregada ("Hecho")
    expect(resultado.tareas.length, 2);
    expect(resultado.tareas[0].titulo, 'Entrega Proyecto Flutter');
    expect(resultado.tareas[0].fechaLimiteTexto, '16 Dic · 23:59');
    expect(resultado.tareas[0].entregada, isFalse);
    expect(
      resultado.tareas[0].urlEntrega,
      'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=901',
    );

    expect(resultado.tareas[1].titulo, 'Práctica 1: Dart Básico');
    expect(resultado.tareas[1].entregada, isTrue);

    // 3 apuntes: PDF (mod/resource), Carpeta (mod/folder) y Enlace URL (mod/url)
    expect(resultado.apuntes.length, 3);
    expect(resultado.apuntes[0].titulo, 'Guía Oficial Flutter 3');
    expect(resultado.apuntes[0].formato, 'PDF');
    expect(resultado.apuntes[0].unidad, 'Unidad 1: Arquitectura Móvil');

    expect(resultado.apuntes[1].titulo, 'Ejemplos de Código');
    expect(resultado.apuntes[1].formato, 'Carpeta');
    expect(
      resultado.apuntes[1].url,
      'https://aulasciclos2627.castillalamancha.es/mod/folder/view.php?id=904',
    );

    expect(resultado.apuntes[2].titulo, 'Documentación Dart.dev');
    expect(resultado.apuntes[2].formato, 'Enlace URL');
  });

  test('MoodleScraperService sincroniza vía AJAX con cabecera Cookie MoodleSession', () async {
    final session = SessionService.forTesting();
    session.updateSession(
      moodleSession: 'cookie_secreta_12345',
      sesskey: 'sess_abc99',
      baseUrl: 'https://aulasciclos2627.castillalamancha.es',
    );

    final mockClient = MockClient((http.Request req) async {
      expect(req.headers['Cookie'], 'MoodleSession=cookie_secreta_12345');

      if (req.url.path == '/lib/ajax/service.php' &&
          req.url.query.contains(
            'core_course_get_enrolled_courses_by_timeline_classification',
          )) {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode([
              {
                'error': false,
                'data': {
                  'courses': [
                    {
                      'id': 305,
                      'fullname': 'Programación Multimedia',
                      'shortname': 'PMDM',
                      'coursecategory': '2º DAM',
                      'hasprogress': true,
                      'progress': 80,
                      'viewurl':
                          'https://aulasciclos2627.castillalamancha.es/course/view.php?id=305',
                    },
                  ],
                },
              },
            ]),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      if (req.url.path == '/lib/ajax/service.php' &&
          req.url.query.contains('core_calendar_get_action_events_by_timesort')) {
        return http.Response('[{"error":false,"data":{"events":[]}}]', 200);
      }

      if (req.url.path == '/course/view.php') {
        return http.Response.bytes(
          utf8.encode(_sampleMoodleCourseHtml),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }

      return http.Response('Not Found', 404);
    });

    final scraper = MoodleScraperService(
      sessionService: session,
      httpClient: mockClient,
    );

    final syncResult = await scraper.sincronizarTodo();
    expect(syncResult.cursos.length, 1);
    expect(syncResult.cursos.first.codigo, 'PMDM');
    expect(syncResult.tareas.length, 2);
    expect(syncResult.apuntes.length, 3);

    // Verificar mapeo SQLite ida y vuelta
    final cursoReconstruido =
        Curso.fromSqlMap(syncResult.cursos.first.toSqlMap());
    final tareaReconstruida =
        Tarea.fromSqlMap(syncResult.tareas.first.toSqlMap());
    final apunteReconstruido =
        Apunte.fromSqlMap(syncResult.apuntes.first.toSqlMap());

    expect(cursoReconstruido.nombre, 'Programación Multimedia');
    expect(tareaReconstruida.titulo, 'Entrega Proyecto Flutter');
    expect(apunteReconstruido.tipoRecurso, 'PDF');
  });
}
