import 'dart:convert';
import 'package:edu_ai_clm/main.dart';
import 'package:edu_ai_clm/models/apunte.dart';
import 'package:edu_ai_clm/models/curso.dart';
import 'package:edu_ai_clm/models/tarea.dart';
import 'package:edu_ai_clm/services/ai_assistant_service.dart';
import 'package:edu_ai_clm/services/aula_virtual_service.dart';
import 'package:edu_ai_clm/services/database_service.dart';
import 'package:edu_ai_clm/services/moodle_scraper_service.dart';
import 'package:edu_ai_clm/services/session_service.dart';
import 'package:edu_ai_clm/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      </ul>
    </li>
  </ul>
</body>
</html>
''';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DatabaseService.instance.modoPresentacionActivo = false;
    dotenv.testLoad(fileInput: '');
  });

  testWidgets(
    'Sesión caducada en ámbar, banner Reconectar y Modo Presentación en BottomSheet',
    (WidgetTester tester) async {
      final sessionService = SessionService.forTesting();

      await tester.pumpWidget(EduAiClmApp(sessionService: sessionService));
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.scaffoldBackground);
      expect(scaffold.resizeToAvoidBottomInset, isTrue);
      expect(find.text('Sin sesión'), findsOneWidget);

      // 1. Conectar sesión -> cabecera muestra "Conectado"
      sessionService.updateSession(
        moodleSession: 'moodle_sess_9876543210abcdef',
        sesskey: 'S3ssK3yClm2026',
        baseUrl: 'https://aulasciclos2627.castillalamancha.es',
      );
      await tester.pumpAndSettle();
      expect(find.text('Conectado'), findsOneWidget);

      // 2. Simular caducidad de sesión (redirección a cerbero.jccm.es)
      sessionService.markSessionExpired(reason: 'Redirección a cerbero.jccm.es');
      await tester.pumpAndSettle();

      expect(find.text('Sesión caducada'), findsOneWidget);
      expect(find.text('Reconectar'), findsOneWidget);

      // 3. Pulsar "Reconectar" lleva directo a la pestaña "Aula Web"
      await tester.tap(find.text('Reconectar'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'https://aulasciclos2627.castillalamancha.es/my/courses.php',
        ),
        findsWidgets,
      );

      // 4. Pulsar el avatar abre el BottomSheet con el interruptor de Modo Presentación
      await tester.tap(find.byIcon(Icons.person_rounded).first);
      await tester.pumpAndSettle();
      expect(
        find.text('Modo Presentación (mantener caché local)'),
        findsOneWidget,
      );

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool(AulaVirtualService.prefKeyModoPresentacion),
        isTrue,
      );
      expect(DatabaseService.instance.modoPresentacionActivo, isTrue);
      expect(await DatabaseService.instance.limpiarCache(), isFalse);
    },
  );

  testWidgets(
    'Navegación directa a Aula Web al pulsar tarjetas del chat y filas de listas',
    (WidgetTester tester) async {
      final sessionService = SessionService.forTesting();
      await tester.pumpWidget(EduAiClmApp(sessionService: sessionService));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ir a entrega').first);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=88101',
        ),
        findsWidgets,
      );

      await tester.tap(find.text('Tareas y Apuntes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('API REST con Spring Boot, JPA y PostgreSQL'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=88102',
        ),
        findsWidgets,
      );
    },
  );

  test(
    'MoodleScraperService marca sesión caducada si el servidor redirige a cerbero.jccm.es',
    () async {
      final session = SessionService.forTesting();
      session.updateSession(
        moodleSession: 'expired_cookie',
        sesskey: 'expired_sesskey',
        baseUrl: 'https://aulasciclos2627.castillalamancha.es',
      );

      final mockClient = MockClient((http.Request req) async {
        return http.Response(
          'Redirecting to Cerbero',
          302,
          headers: {'location': 'https://cerbero.jccm.es/sso/login'},
        );
      });

      final scraper = MoodleScraperService(
        sessionService: session,
        httpClient: mockClient,
      );

      await expectLater(
        scraper.sincronizarTodo(),
        throwsA(isA<MoodleSessionRequiredException>()),
      );
      expect(session.isExpired, isTrue);
    },
  );

  test(
    'AiAssistantService llama a gemini-3.5-flash-lite y soporta respaldo en Modo Presentación',
    () async {
      final aiSinKey = AiAssistantService(apiKeyOverride: '');
      final aviso = await aiSinKey.consultar('¿Qué entregas tengo?');
      expect(aviso.esError, isTrue);

      // Con Modo Presentación activo responde al instante sobre los datos locales
      final respaldoDemo = await aiSinKey.consultar(
        '¿Qué entregas tengo?',
        modoPresentacion: true,
        fallbackCursos: const [
          Curso(
            id: '1',
            codigo: 'PMDM',
            nombre: 'Prog. Multimedia',
            urlAulaVirtual:
                'https://aulasciclos2627.castillalamancha.es/course/view.php?id=1',
          ),
        ],
        fallbackTareas: const [
          Tarea(
            id: 't1',
            cursoId: '1',
            asignaturaCodigo: 'PMDM',
            asignaturaNombre: 'Prog. Multimedia',
            titulo: 'Práctica Final Flutter',
            fechaLimiteTexto: '18 Dic · 23:59',
            entregada: false,
            urlEntrega:
                'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=901',
          ),
        ],
      );
      expect(respaldoDemo.esError, isFalse);
      expect(respaldoDemo.tareasRelacionadas.length, 1);

      // Llamada REST simulada a Gemini con JSON válido
      final mockClient = MockClient((http.Request req) async {
        expect(req.headers['x-goog-api-key'], 'demo_key');
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'mensaje': 'Todo al día en PMDM.',
                          'tareas_relacionadas': [],
                        }),
                      },
                    ],
                  },
                },
              ],
            }),
          ),
          200,
        );
      });

      final aiOnline = AiAssistantService(httpClient: mockClient);
      dotenv.testLoad(fileInput: 'GEMINI_API_KEY=demo_key');
      expect(aiOnline.tieneApiKey, isTrue);
      final ok = await aiOnline.consultar('Hola');
      expect(ok.esError, isFalse);
      expect(ok.mensaje, 'Todo al día en PMDM.');
    },
  );

  test('MoodleScraperService extrae tareas y apuntes y serializa a SQLite', () {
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

    expect(resultado.tareas.length, 1);
    expect(resultado.apuntes.length, 1);
    expect(
      Tarea.fromSqlMap(resultado.tareas.first.toSqlMap()).titulo,
      'Entrega Proyecto Flutter',
    );
    expect(
      Tarea.fromSqlMap(resultado.tareas.first.toSqlMap()).bloque,
      'Unidad 1: Arquitectura Móvil',
    );
    expect(
      Apunte.fromSqlMap(resultado.apuntes.first.toSqlMap()).titulo,
      'Guía Oficial Flutter 3',
    );
  });

  test(
    'MoodleScraperService extrae TODOS los bloques (assign/index, resources.php, secciones y AJAX state) deduplicando por URL',
    () async {
      const assignIndexHtml = '''
      <html><body class="loggedin"><script>var M = {"cfg":{"sesskey":"abc"}};</script>
      <table class="generaltable">
        <thead>
          <tr><th>Tema</th><th>Tareas</th><th>Fecha de entrega</th><th>Entrega</th><th>Calificación</th></tr>
        </thead>
        <tbody>
          <tr>
            <td>Tema 1</td>
            <td><a href="https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=1001">Práctica 1.1: Setup SDK</a></td>
            <td>lunes, 2 de noviembre de 2026, 23:59</td>
            <td>Enviado para calificar</td>
            <td>9,50</td>
          </tr>
          <tr>
            <td></td>
            <td><a href="view.php?id=1002">Práctica 1.2: Layouts</a></td>
            <td>viernes, 20 de diciembre de 2026, 23:59</td>
            <td>Sin entrega</td>
            <td>-</td>
          </tr>
          <tr class="tabledivider"><td colspan="5"></td></tr>
          <tr>
            <td>UT2: Persistencia</td>
            <td><a href="/mod/assign/view.php?id=1003">Práctica 2.1: SQLite</a></td>
            <td>-</td>
            <td>No entregado</td>
            <td>-</td>
          </tr>
        </tbody>
      </table>
      </body></html>
      ''';

      const resourcesIndexHtml = '''
      <html><body class="loggedin"><script>var M = {"cfg":{"sesskey":"abc"}};</script>
      <table class="generaltable mod_index">
        <thead>
          <tr><th>Tema</th><th>Nombre</th><th>Descripción</th></tr>
        </thead>
        <tbody>
          <tr>
            <td>Tema 1</td>
            <td><img src="/f/pdf.png" /><a href="/mod/resource/view.php?id=2001">Tema 1 - Teoría PDF</a></td>
            <td>Introducción</td>
          </tr>
          <tr>
            <td></td>
            <td><a href="/mod/folder/view.php?id=2002">Ejercicios Resueltos T1</a></td>
            <td>Carpeta</td>
          </tr>
          <tr>
            <td>UT2: Persistencia</td>
            <td><a href="/mod/url/view.php?id=2003">Docs Oficiales SQLite</a></td>
            <td>Enlace</td>
          </tr>
          <tr>
            <td>UT3: Red y APIs</td>
            <td><a href="/mod/page/view.php?id=2004">Apuntes HTTP &amp; REST</a></td>
            <td>Página</td>
          </tr>
          <tr>
            <td></td>
            <td><a href="/mod/book/view.php?id=2005">Manual Completo API</a></td>
            <td>Libro</td>
          </tr>
        </tbody>
      </table>
      </body></html>
      ''';

      const mainCourseOneSectionPerPageHtml = '''
      <html><body class="loggedin"><script>var M = {"cfg":{"sesskey":"abc"}};</script>
      <ul class="topics">
        <li id="section-0" class="section main" data-for="section">
          <h3 class="sectionname">General</h3>
          <ul>
            <li class="activity resource modtype_resource" id="module-2000" data-id="2000">
              <div class="activityname">
                <a href="https://aulasciclos2627.castillalamancha.es/mod/resource/view.php?id=2000">
                  <span class="instancename">Guía Docente<span class="accesshide"> Archivo</span></span>
                </a>
              </div>
            </li>
          </ul>
        </li>
      </ul>
      <div class="section-navigation">
        <a href="https://aulasciclos2627.castillalamancha.es/course/section.php?id=504">Ir a UT4</a>
      </div>
      </body></html>
      ''';

      const sectionUt4Html = '''
      <html><body class="loggedin"><script>var M = {"cfg":{"sesskey":"abc"}};</script>
      <div class="course-section" data-for="section">
        <h3 class="sectionname">UT4: IA Generativa</h3>
        <ul>
          <li class="activity resource modtype_resource" id="module-2006" data-id="2006">
            <div class="activityname">
              <a href="/mod/resource/view.php?id=2006">
                <span class="instancename">Integración Gemini REST.pdf<span class="accesshide"> Archivo</span></span>
              </a>
            </div>
          </li>
        </ul>
      </div>
      </body></html>
      ''';

      final stateJson = jsonEncode({
        'section': [
          {'id': '501', 'number': 1, 'title': 'Tema 1'},
          {'id': '504', 'number': 4, 'title': 'UT4: IA Generativa'},
        ],
        'cm': [
          // Duplicada con assign/index.php -> NO debe duplicarse ni pisar su estado
          {
            'id': '1001',
            'sectionid': '501',
            'name': 'Práctica 1.1: Setup SDK',
            'module': 'assign',
            'url':
                'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=1001',
          },
          // Cuestionario en UT4 que no sale en assign/index.php ni resources.php
          {
            'id': '3001',
            'sectionid': '504',
            'name': 'Test Evaluable UT4',
            'module': 'quiz',
            'completionstate': 0,
            'url':
                'https://aulasciclos2627.castillalamancha.es/mod/quiz/view.php?id=3001',
          },
        ],
      });

      final session = SessionService.forTesting();
      session.updateSession(
        moodleSession: 'valid_moodle_cookie',
        sesskey: 'valid_sesskey',
        baseUrl: 'https://aulasciclos2627.castillalamancha.es',
      );

      var llamadasSectionCurso305 = 0;
      var llamadasSectionCurso306 = 0;

      final mockClient = MockClient((http.Request req) async {
        expect(req.headers['Cookie'], 'MoodleSession=valid_moodle_cookie');
        final courseId = req.url.queryParameters['id'] ?? '';

        if (req.url.path == '/lib/ajax/service.php') {
          final info = req.url.queryParameters['info'] ?? '';
          if (info ==
              'core_course_get_enrolled_courses_by_timeline_classification') {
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
                          'viewurl':
                              'https://aulasciclos2627.castillalamancha.es/course/view.php?id=305',
                        },
                        {
                          'id': 306,
                          'fullname': 'Acceso a Datos',
                          'shortname': 'AD',
                          'viewurl':
                              'https://aulasciclos2627.castillalamancha.es/course/view.php?id=306',
                        },
                      ],
                    },
                  },
                ]),
              ),
              200,
            );
          }
          if (info == 'core_calendar_get_action_events_by_timesort') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode([
                  {
                    'error': false,
                    'data': {
                      'events': [
                        {
                          'timesort': 1797977940,
                          'url':
                              'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=1003',
                        },
                      ],
                    },
                  },
                ]),
              ),
              200,
            );
          }
          if (info == 'core_courseformat_get_state') {
            final bodyList = jsonDecode(req.body) as List;
            final cid =
                ((bodyList.first as Map)['args'] as Map)['courseid'].toString();
            // Curso 305 devuelve estado AJAX; curso 306 devuelve vacío para probar respaldo section.php
            final dataStr = cid == '305' ? stateJson : '{"section":[],"cm":[]}';
            return http.Response.bytes(
              utf8.encode(
                jsonEncode([
                  {'error': false, 'data': dataStr},
                ]),
              ),
              200,
            );
          }
        }

        if (req.url.path == '/mod/assign/index.php') {
          return http.Response.bytes(
            utf8.encode(
              courseId == '305'
                  ? assignIndexHtml
                  : '<html><body class="loggedin"><script>var M={"cfg":{"sesskey":"abc"}};</script></body></html>',
            ),
            200,
          );
        }
        if (req.url.path == '/course/resources.php') {
          return http.Response.bytes(
            utf8.encode(
              courseId == '305'
                  ? resourcesIndexHtml
                  : '<html><body class="loggedin"><script>var M={"cfg":{"sesskey":"abc"}};</script></body></html>',
            ),
            200,
          );
        }
        if (req.url.path == '/course/view.php') {
          if (courseId == '305') llamadasSectionCurso305++;
          if (courseId == '306') llamadasSectionCurso306++;
          return http.Response.bytes(
            utf8.encode(mainCourseOneSectionPerPageHtml),
            200,
          );
        }
        if (req.url.path == '/course/section.php') {
          llamadasSectionCurso306++;
          return http.Response.bytes(utf8.encode(sectionUt4Html), 200);
        }

        return http.Response('Not Found', 404);
      });

      final scraper = MoodleScraperService(
        sessionService: session,
        httpClient: mockClient,
      );

      final eventosProgreso = <MoodleSyncProgress>[];
      final res = await scraper.sincronizarTodo(
        onProgress: eventosProgreso.add,
      );

      expect(res.cursos.length, 2);
      expect(eventosProgreso.any((p) => p.finDeLote), isTrue);

      // Curso 305 ya obtuvo recursos por endpoints rápidos -> NO recorre view.php/section.php
      expect(llamadasSectionCurso305, 0);
      // Curso 306 devolvió 0 en endpoints rápidos -> SÍ usa respaldo view.php + section.php
      expect(llamadasSectionCurso306, greaterThan(0));

      // Tareas: 3 de assign/index.php + 1 quiz de core_courseformat_get_state = 4 únicas
      expect(res.tareas.length, 4);
      final t1 = res.tareas.firstWhere((t) => t.id == 'assign_1001');
      final t2 = res.tareas.firstWhere((t) => t.id == 'assign_1002');
      final t3 = res.tareas.firstWhere((t) => t.id == 'assign_1003');
      final tQuiz = res.tareas.firstWhere((t) => t.id == 'quiz_3001');

      expect(t1.entregada, isTrue);
      expect(t1.bloque, 'Tema 1');
      expect(t2.entregada, isFalse);
      expect(t2.bloque, 'Tema 1');
      expect(t3.entregada, isFalse);
      expect(t3.bloque, 'UT2: Persistencia');
      expect(t3.fechaLimiteTexto, isNot('Sin fecha'));
      expect(tQuiz.bloque, 'UT4: IA Generativa');
      expect(tQuiz.entregada, isFalse);

      // Apuntes: 5 de resources.php (curso 305) + 2 de respaldo section.php (curso 306) = 7 únicos
      expect(res.apuntes.length, 7);
      expect(
        res.apuntes.any(
          (a) =>
              a.titulo == 'Ejercicios Resueltos T1' &&
              a.unidad == 'Tema 1' &&
              a.formato == 'Carpeta',
        ),
        isTrue,
      );
      expect(
        res.apuntes.any(
          (a) =>
              a.titulo == 'Integración Gemini REST.pdf' &&
              a.unidad == 'UT4: IA Generativa' &&
              a.formato == 'PDF',
        ),
        isTrue,
      );
    },
  );

  test('AiAssistantService genera JSON compacto sin saltos de línea ni vacíos', () {
    final jsonCompacto = AiAssistantService.buildCompactContextJson(
      ahora: DateTime.utc(2026, 12, 13, 11, 15),
      cursos: const [
        Curso(
          id: '305',
          codigo: 'PMDM',
          nombre: 'Prog. Multimedia',
          urlAulaVirtual: '',
        ),
      ],
      tareas: const [
        Tarea(
          id: 't1',
          cursoId: '305',
          asignaturaCodigo: 'PMDM',
          asignaturaNombre: 'Prog. Multimedia',
          titulo: 'Práctica\nFlutter',
          fechaLimiteTexto: 'Sin fecha',
          entregada: false,
          urlEntrega:
              'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=1',
        ),
      ],
      apuntes: const [],
    );

    expect(jsonCompacto.contains('\n'), isFalse);
    expect(jsonCompacto.contains('"apuntes"'), isFalse);
    expect(jsonCompacto.contains('"fecha_limite"'), isFalse);
    expect(jsonCompacto.contains('"url":""'), isFalse);
  });
}
