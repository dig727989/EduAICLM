import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import '../models/apunte.dart';
import '../models/curso.dart';
import '../models/tarea.dart';
import 'database_service.dart';
import 'session_service.dart';

/// Excepción controlada cuando se intenta sincronizar sin haber iniciado sesión.
class MoodleSessionRequiredException implements Exception {
  final String message;
  const MoodleSessionRequiredException(this.message);

  @override
  String toString() => message;
}

/// Resultado consolidado tras una sincronización real con Moodle y guardado en SQLite.
class MoodleSyncResult {
  final List<Curso> cursos;
  final List<Tarea> tareas;
  final List<Apunte> apuntes;

  const MoodleSyncResult({
    required this.cursos,
    required this.tareas,
    required this.apuntes,
  });
}

/// Tareas y apuntes extraídos de una fuente concreta (página, tabla o AJAX).
typedef ExtraccionCurso = ({List<Tarea> tareas, List<Apunte> apuntes});

/// Servicio encargado de extraer asignaturas, tareas y apuntes reales de TODOS
/// los bloques/temas de cada curso en `https://aulasciclos2627.castillalamancha.es`,
/// enviando siempre la cabecera `Cookie: MoodleSession=<valor>`.
///
/// Fuentes combinadas por curso (deduplicadas por URL exacta):
/// 1. `/mod/assign/index.php?id=<courseId>`  → todas las tareas, bloque, fecha y estado.
/// 2. `/course/resources.php?id=<courseId>` → todos los recursos con su bloque.
/// 3. `/course/view.php?id=<courseId>` + páginas de sección (`section=` / `section.php`).
/// 4. AJAX `core_courseformat_get_state`     → cualquier módulo restante (incl. `mod/quiz`).
/// 5. AJAX `core_calendar_get_action_events_by_timesort` → completa fechas que falten.
class MoodleScraperService {
  /// Límite de páginas de sección descargadas por curso (evita bucles en formatos raros).
  static const int maxPaginasSeccionPorCurso = 25;

  static const Set<String> tiposRecurso = {
    'resource',
    'folder',
    'url',
    'page',
    'book',
  };

  static const Set<String> tiposEntregable = {'assign', 'quiz'};

  final SessionService _sessionService;
  final DatabaseService _databaseService;
  final http.Client _httpClient;

  MoodleScraperService({
    SessionService? sessionService,
    DatabaseService? databaseService,
    http.Client? httpClient,
  })  : _sessionService = sessionService ?? SessionService.instance,
        _databaseService = databaseService ?? DatabaseService.instance,
        _httpClient = httpClient ?? http.Client();

  Map<String, String> _buildHeaders({bool isJsonAjax = false}) {
    final moodleSession = _sessionService.moodleSession;
    return {
      'Cookie': 'MoodleSession=$moodleSession',
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Mobile Safari/537.36',
      if (isJsonAjax) ...{
        'Content-Type': 'application/json',
        'Accept': 'application/json, text/javascript, */*; q=0.01',
        'X-Requested-With': 'XMLHttpRequest',
      } else ...{
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      },
    };
  }

  // ---------------------------------------------------------------------------
  // SINCRONIZACIÓN COMPLETA
  // ---------------------------------------------------------------------------

  Future<MoodleSyncResult> sincronizarTodo() async {
    if (!_sessionService.isConnected) {
      throw const MoodleSessionRequiredException(
        'Inicia sesión primero en "Aula Web" para capturar tu sesión de Moodle.',
      );
    }

    final baseUrl = _sessionService.baseUrl;
    final sesskey = _sessionService.sesskey!;

    debugPrint(
      '[EduAICLM][MoodleScraper] Iniciando sincronización real contra $baseUrl...',
    );

    // 1. Cursos matriculados (AJAX Moodle 4.x con respaldo por HTML)
    var cursos = await _obtenerCursosPorAjax(baseUrl: baseUrl, sesskey: sesskey);
    if (cursos.isEmpty) {
      cursos = await _obtenerCursosPorHtml(baseUrl: baseUrl);
    }

    // 2. Fechas límite del calendario (para completar las que falten)
    final fechasPorCmid = await _obtenerFechasCalendarioPorAjax(
      baseUrl: baseUrl,
      sesskey: sesskey,
    );

    // 3. Extracción de TODOS los bloques de cada curso
    final todasLasTareas = <Tarea>[];
    final todosLosApuntes = <Apunte>[];

    for (final curso in cursos) {
      try {
        final extraido = await _extraerCursoCompleto(
          curso: curso,
          baseUrl: baseUrl,
          sesskey: sesskey,
          fechasPorCmid: fechasPorCmid,
        );
        todasLasTareas.addAll(extraido.tareas);
        todosLosApuntes.addAll(extraido.apuntes);

        final pendientes = extraido.tareas.where((t) => !t.entregada).length;
        debugPrint(
          '[Sync] ${curso.nombre}: ${extraido.tareas.length} tareas '
          '($pendientes pendientes), ${extraido.apuntes.length} apuntes',
        );
      } on MoodleSessionRequiredException {
        rethrow;
      } catch (e) {
        debugPrint(
          '[EduAICLM][MoodleScraper] Error procesando curso ${curso.id} (${curso.nombre}): $e',
        );
      }
    }

    // 4. Deduplicación global por URL exacta antes de guardar en SQLite
    final tareasUnicas = deduplicarTareasPorUrl(todasLasTareas);
    final apuntesUnicos = deduplicarApuntesPorUrl(todosLosApuntes);

    await _databaseService.guardarSincronizacionCompleta(
      cursos: cursos,
      tareas: tareasUnicas,
      apuntes: apuntesUnicos,
    );

    debugPrint(
      '[EduAICLM][MoodleScraper] Sincronización finalizada y guardada en SQLite -> '
      'Cursos: ${cursos.length} | '
      'Tareas: ${tareasUnicas.length} | '
      'Apuntes: ${apuntesUnicos.length}',
    );

    return MoodleSyncResult(
      cursos: cursos,
      tareas: tareasUnicas,
      apuntes: apuntesUnicos,
    );
  }

  /// Combina todas las fuentes de un curso. El orden define la prioridad:
  /// la tabla de tareas manda en estado/fecha y las demás solo rellenan huecos.
  Future<ExtraccionCurso> _extraerCursoCompleto({
    required Curso curso,
    required String baseUrl,
    required String sesskey,
    required Map<String, String> fechasPorCmid,
  }) async {
    final tareas = <String, Tarea>{};
    final apuntes = <String, Apunte>{};

    void incorporar(ExtraccionCurso ext) {
      for (final t in ext.tareas) {
        _fusionarTarea(tareas, t);
      }
      for (final a in ext.apuntes) {
        _fusionarApunte(apuntes, a);
      }
    }

    // 1. Índice de tareas de todos los bloques
    final urlIndiceTareas = '$baseUrl/mod/assign/index.php?id=${curso.id}';
    final htmlTareas = await _descargarHtml(urlIndiceTareas);
    if (htmlTareas != null) {
      incorporar((
        tareas: parseAssignIndexHtml(
          htmlTareas,
          curso: curso,
          baseUrl: baseUrl,
          paginaUrl: urlIndiceTareas,
        ),
        apuntes: const <Apunte>[],
      ));
    }

    // 2. Índice de recursos de todos los bloques
    final urlIndiceRecursos = '$baseUrl/course/resources.php?id=${curso.id}';
    final htmlRecursos = await _descargarHtml(urlIndiceRecursos);
    if (htmlRecursos != null) {
      incorporar((
        tareas: const <Tarea>[],
        apuntes: parseResourcesIndexHtml(
          htmlRecursos,
          curso: curso,
          baseUrl: baseUrl,
          paginaUrl: urlIndiceRecursos,
        ),
      ));
    }

    // 3. Página del curso y páginas de cada sección
    final urlCurso = curso.urlAulaVirtual.isNotEmpty
        ? curso.urlAulaVirtual
        : '$baseUrl/course/view.php?id=${curso.id}';
    final htmlCurso = await _descargarHtml(urlCurso);
    if (htmlCurso != null) {
      incorporar(parseCourseHtml(
        htmlCurso,
        curso: curso,
        baseUrl: baseUrl,
        fechasCalendarioPorCmid: fechasPorCmid,
      ));

      final enlacesSeccion = extraerEnlacesSecciones(
        htmlCurso,
        baseUrl: baseUrl,
        courseId: curso.id,
      );
      final urlCursoNormalizada = normalizarUrl(urlCurso);
      var descargadas = 0;
      for (final enlace in enlacesSeccion) {
        if (descargadas >= maxPaginasSeccionPorCurso) break;
        if (normalizarUrl(enlace) == urlCursoNormalizada) continue;
        descargadas++;
        final htmlSeccion = await _descargarHtml(enlace);
        if (htmlSeccion != null) {
          incorporar(parseCourseHtml(
            htmlSeccion,
            curso: curso,
            baseUrl: baseUrl,
            fechasCalendarioPorCmid: fechasPorCmid,
          ));
        }
      }
    }

    // 4. Estado completo del curso por AJAX (captura módulos que falten, p. ej. quiz)
    final estadoJson = await _obtenerEstadoCursoPorAjax(
      baseUrl: baseUrl,
      sesskey: sesskey,
      courseId: curso.id,
    );
    if (estadoJson != null) {
      incorporar(parseCourseStateJson(estadoJson, curso: curso, baseUrl: baseUrl));
    }

    // 5. Completar fechas límite ausentes con el calendario
    final tareasFinales = tareas.values.map((t) {
      if (!_esFechaPlaceholder(t.fechaLimiteTexto)) return t;
      final cmid = _extraerQueryId(t.urlEntrega);
      final fechaCalendario = cmid != null ? fechasPorCmid[cmid] : null;
      return fechaCalendario != null
          ? t.copyWith(fechaLimiteTexto: fechaCalendario)
          : t;
    }).toList();

    return (tareas: tareasFinales, apuntes: apuntes.values.toList());
  }

  // ---------------------------------------------------------------------------
  // RED: HTML y AJAX
  // ---------------------------------------------------------------------------

  Future<String?> _descargarHtml(String url) async {
    try {
      final response = await _httpClient.get(
        Uri.parse(url),
        headers: _buildHeaders(),
      );
      _verificarSesionEnRespuestaHttp(response);
      if (response.statusCode != 200) {
        debugPrint(
          '[EduAICLM][MoodleScraper] HTTP ${response.statusCode} al descargar $url',
        );
        return null;
      }
      return utf8.decode(response.bodyBytes, allowMalformed: true);
    } on MoodleSessionRequiredException {
      rethrow;
    } catch (e) {
      debugPrint('[EduAICLM][MoodleScraper] Error descargando $url: $e');
      return null;
    }
  }

  /// Llama a `/lib/ajax/service.php?sesskey=<sesskey>` y devuelve `data` del primer resultado.
  Future<dynamic> _llamarAjax({
    required String baseUrl,
    required String sesskey,
    required String metodo,
    required Map<String, dynamic> args,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/lib/ajax/service.php?sesskey=$sesskey&info=$metodo',
    );
    final payload = jsonEncode([
      {'index': 0, 'methodname': metodo, 'args': args},
    ]);

    final response = await _httpClient.post(
      uri,
      headers: _buildHeaders(isJsonAjax: true),
      body: payload,
    );

    _verificarEstadoAutenticacionBasico(response);

    if (response.statusCode != 200) {
      debugPrint(
        '[EduAICLM][MoodleScraper] HTTP ${response.statusCode} en AJAX $metodo',
      );
      return null;
    }

    final decoded = jsonDecode(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );

    // Moodle devuelve un objeto (no lista) cuando el sesskey/sesión no es válido
    if (decoded is Map && decoded['errorcode'] != null) {
      _lanzarSiSesionCaducada(decoded, metodo);
      debugPrint('[EduAICLM][MoodleScraper] Aviso AJAX $metodo: $decoded');
      return null;
    }

    if (decoded is! List || decoded.isEmpty) return null;
    final first = decoded.first;
    if (first is! Map<String, dynamic>) return null;

    if (first['error'] == true) {
      final exception = first['exception'];
      if (exception is Map) _lanzarSiSesionCaducada(exception, metodo);
      debugPrint('[EduAICLM][MoodleScraper] Aviso AJAX $metodo: $exception');
      return null;
    }

    return first['data'];
  }

  void _lanzarSiSesionCaducada(Map<dynamic, dynamic> error, String metodo) {
    if (_esExcepcionSesionCaducadaAjax(error)) {
      _sessionService.markSessionExpired(
        reason: 'AJAX $metodo: ${error['errorcode'] ?? error['message']}',
      );
      throw const MoodleSessionRequiredException(
        'Tu sesión ha caducado en el Aula Virtual. Pulsa "Reconectar".',
      );
    }
  }

  /// `core_course_get_enrolled_courses_by_timeline_classification`.
  Future<List<Curso>> _obtenerCursosPorAjax({
    required String baseUrl,
    required String sesskey,
  }) async {
    final cursosPorId = <String, Curso>{};

    for (final clasificacion in const ['all', 'inprogress']) {
      try {
        final data = await _llamarAjax(
          baseUrl: baseUrl,
          sesskey: sesskey,
          metodo: 'core_course_get_enrolled_courses_by_timeline_classification',
          args: {
            'offset': 0,
            'limit': 0,
            'classification': clasificacion,
            'sort': 'fullname',
            'customfieldname': '',
            'customfieldvalue': '',
          },
        );

        if (data is! Map<String, dynamic>) continue;
        final rawCourses = data['courses'];
        if (rawCourses is! List) continue;

        for (final item in rawCourses) {
          if (item is! Map<String, dynamic>) continue;
          final id = item['id']?.toString();
          if (id == null || id.isEmpty || id == '1') continue;

          final nombre =
              _decodificarEntidadesHtml((item['fullname'] ?? 'Asignatura').toString());
          final shortname =
              _decodificarEntidadesHtml((item['shortname'] ?? '').toString());
          final categoria = _decodificarEntidadesHtml(
            (item['coursecategory'] ?? 'Aula Ciclos CLM').toString(),
          );
          final viewUrl = (item['viewurl'] ?? '').toString().trim();

          double progreso = 0.0;
          if (item['hasprogress'] == true && item['progress'] is num) {
            progreso =
                ((item['progress'] as num).toDouble() / 100.0).clamp(0.0, 1.0);
          }

          final codigo = Curso.generarCodigo(nombre, shortname: shortname);

          cursosPorId[id] = Curso(
            id: id,
            codigo: codigo,
            nombre: nombre,
            profesor: categoria.isNotEmpty ? categoria : 'Aula Ciclos CLM',
            aula: shortname.isNotEmpty ? shortname : 'Moodle CLM',
            icono: Curso.iconoParaNombre('$codigo $nombre'),
            progreso: progreso,
            urlAulaVirtual: viewUrl.isNotEmpty
                ? viewUrl
                : '$baseUrl/course/view.php?id=$id',
          );
        }

        if (cursosPorId.isNotEmpty) break;
      } on MoodleSessionRequiredException {
        rethrow;
      } catch (e) {
        debugPrint(
          '[EduAICLM][MoodleScraper] Error en llamada AJAX de cursos ($clasificacion): $e',
        );
      }
    }

    return cursosPorId.values.toList();
  }

  /// Respaldo: extrae cursos del HTML estático de `/my/courses.php` o `/my/`.
  Future<List<Curso>> _obtenerCursosPorHtml({required String baseUrl}) async {
    for (final ruta in ['$baseUrl/my/courses.php', '$baseUrl/my/']) {
      final html = await _descargarHtml(ruta);
      if (html == null) continue;
      final cursos = parseDashboardHtml(html, baseUrl: baseUrl);
      if (cursos.isNotEmpty) return cursos;
    }
    return const [];
  }

  /// `core_calendar_get_action_events_by_timesort` con `limitnum: 50`.
  /// Se consulta desde el inicio del curso académico (1 de septiembre) para no
  /// recortar entregas cercanas ni recién vencidas.
  Future<Map<String, String>> _obtenerFechasCalendarioPorAjax({
    required String baseUrl,
    required String sesskey,
  }) async {
    final mapaFechas = <String, String>{};
    try {
      final data = await _llamarAjax(
        baseUrl: baseUrl,
        sesskey: sesskey,
        metodo: 'core_calendar_get_action_events_by_timesort',
        args: {
          'limitnum': 50,
          'timesortfrom': _inicioCursoAcademicoUnix(),
          'limittononsuspendedevents': true,
        },
      );

      final events = data is Map<String, dynamic> ? data['events'] : null;
      if (events is List) {
        for (final ev in events) {
          if (ev is! Map<String, dynamic>) continue;
          final ts = ev['timesort'] ?? ev['timestart'];
          if (ts is! int) continue;

          final candidatos = [
            ev['url'],
            (ev['action'] as Map<String, dynamic>?)?['url'],
          ];
          for (final candidato in candidatos) {
            if (candidato == null) continue;
            final cmid = _extraerQueryId(candidato.toString());
            if (cmid != null && cmid.isNotEmpty) {
              mapaFechas.putIfAbsent(cmid, () => _formatearUnixTimestamp(ts));
              break;
            }
          }
        }
      }
    } on MoodleSessionRequiredException {
      rethrow;
    } catch (e) {
      debugPrint(
        '[EduAICLM][MoodleScraper] Aviso obteniendo eventos de calendario: $e',
      );
    }

    debugPrint(
      '[EduAICLM][MoodleScraper] Calendario: ${mapaFechas.length} fechas límite obtenidas.',
    );
    return mapaFechas;
  }

  /// `core_courseformat_get_state` (devuelve un JSON serializado como String).
  Future<String?> _obtenerEstadoCursoPorAjax({
    required String baseUrl,
    required String sesskey,
    required String courseId,
  }) async {
    try {
      final data = await _llamarAjax(
        baseUrl: baseUrl,
        sesskey: sesskey,
        metodo: 'core_courseformat_get_state',
        args: {'courseid': int.tryParse(courseId) ?? courseId},
      );
      if (data is String && data.isNotEmpty) return data;
      if (data is Map || data is List) return jsonEncode(data);
    } on MoodleSessionRequiredException {
      rethrow;
    } catch (e) {
      debugPrint(
        '[EduAICLM][MoodleScraper] Aviso core_courseformat_get_state ($courseId): $e',
      );
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // PARSERS (estáticos para poder probarlos sin red)
  // ---------------------------------------------------------------------------

  /// Parsea `/mod/assign/index.php?id=<courseId>` (`table.generaltable tbody tr`).
  /// La celda de sección solo aparece en la primera fila de cada bloque, por lo
  /// que se arrastra el último bloque no vacío.
  static List<Tarea> parseAssignIndexHtml(
    String htmlContent, {
    required Curso curso,
    required String baseUrl,
    String? paginaUrl,
  }) {
    final document = html_parser.parse(htmlContent);
    final base = paginaUrl ?? '$baseUrl/mod/assign/index.php';
    final resultado = <Tarea>[];

    for (final tabla in document.querySelectorAll('table.generaltable')) {
      final cabeceras = _cabecerasTabla(tabla);
      final idxSeccion = _indiceColumna(cabeceras, const [
        'tema', 'sección', 'seccion', 'semana', 'bloque', 'unidad',
        'topic', 'section', 'week',
      ]);
      final idxFecha = _indiceColumna(cabeceras, const [
        'fecha', 'vencimiento', 'cierre', 'due',
      ]);
      final idxEstado = _indiceColumna(
        cabeceras,
        const ['estado', 'envío', 'envio', 'entrega', 'submission'],
        excluir: const ['fecha', 'due'],
      );

      var bloqueActual = 'General';

      for (final fila in tabla.querySelectorAll('tbody tr')) {
        final celdas = fila.querySelectorAll('td, th');
        if (celdas.isEmpty) continue;
        final textos = celdas.map(_extraerTextoVisibleLimpio).toList();

        final textoSeccion = _textoSeccionFila(celdas, textos, idxSeccion);
        if (textoSeccion.isNotEmpty) bloqueActual = textoSeccion;

        final enlace = _primerEnlaceModulo(fila, base, const {'assign'});
        if (enlace == null) continue;

        final fechaCruda = (idxFecha != null && idxFecha < textos.length)
            ? textos[idxFecha]
            : textos.firstWhere(_pareceFecha, orElse: () => '');

        final estadoCrudo = (idxEstado != null && idxEstado < textos.length)
            ? textos[idxEstado]
            : textos.firstWhere(
                (t) => _clasificarEstadoEntrega(t) != null,
                orElse: () => '',
              );

        resultado.add(_crearTarea(
          cmid: enlace.cmid,
          modType: 'assign',
          curso: curso,
          titulo: enlace.titulo,
          bloque: bloqueActual,
          fecha: fechaCruda.isEmpty ? '' : _resumirFechaMoodleTexto(fechaCruda),
          entregada: _clasificarEstadoEntrega(estadoCrudo) ?? false,
          url: enlace.url,
          descripcion:
              'Estado en Moodle: ${estadoCrudo.isNotEmpty ? estadoCrudo : 'Sin entrega'} · '
              'Bloque: $bloqueActual. Pulsa "Abrir tarea" para acceder en Aula Web.',
        ));
      }
    }

    return resultado;
  }

  /// Parsea `/course/resources.php?id=<courseId>` (`table.generaltable tbody tr`).
  static List<Apunte> parseResourcesIndexHtml(
    String htmlContent, {
    required Curso curso,
    required String baseUrl,
    String? paginaUrl,
  }) {
    final document = html_parser.parse(htmlContent);
    final base = paginaUrl ?? '$baseUrl/course/resources.php';
    final resultado = <Apunte>[];

    for (final tabla in document.querySelectorAll('table.generaltable')) {
      final cabeceras = _cabecerasTabla(tabla);
      final idxSeccion = _indiceColumna(cabeceras, const [
        'tema', 'sección', 'seccion', 'semana', 'bloque', 'unidad',
        'topic', 'section', 'week',
      ]);

      var bloqueActual = 'General';

      for (final fila in tabla.querySelectorAll('tbody tr')) {
        final celdas = fila.querySelectorAll('td, th');
        if (celdas.isEmpty) continue;
        final textos = celdas.map(_extraerTextoVisibleLimpio).toList();

        final textoSeccion = _textoSeccionFila(celdas, textos, idxSeccion);
        if (textoSeccion.isNotEmpty) bloqueActual = textoSeccion;

        final enlace = _primerEnlaceModulo(fila, base, tiposRecurso);
        if (enlace == null) continue;

        resultado.add(_crearApunte(
          cmid: enlace.cmid,
          modType: enlace.modType,
          curso: curso,
          titulo: enlace.titulo,
          bloque: bloqueActual,
          tipoRecurso: _etiquetaTipoRecurso(enlace.modType, fila, enlace.titulo),
          url: enlace.url,
        ));
      }
    }

    return resultado;
  }

  /// Parsea el JSON de `core_courseformat_get_state` (`section` + `cm`).
  static ExtraccionCurso parseCourseStateJson(
    String stateJson, {
    required Curso curso,
    required String baseUrl,
  }) {
    final tareas = <Tarea>[];
    final apuntes = <Apunte>[];

    dynamic decoded;
    try {
      decoded = jsonDecode(stateJson);
    } catch (e) {
      debugPrint('[EduAICLM][MoodleScraper] Estado de curso no es JSON válido: $e');
      return (tareas: tareas, apuntes: apuntes);
    }
    if (decoded is! Map<String, dynamic>) return (tareas: tareas, apuntes: apuntes);

    final titulosSeccion = <String, String>{};
    final secciones = decoded['section'];
    if (secciones is List) {
      for (final s in secciones) {
        if (s is! Map) continue;
        final titulo = _decodificarEntidadesHtml(
          (s['title'] ?? s['name'] ?? '').toString(),
        );
        if (titulo.isNotEmpty) titulosSeccion[s['id'].toString()] = titulo;
      }
    }

    final cms = decoded['cm'];
    if (cms is! List) return (tareas: tareas, apuntes: apuntes);

    for (final cm in cms) {
      if (cm is! Map) continue;
      if (cm['uservisible'] == false) continue;

      final cmid = cm['id']?.toString();
      final modType = (cm['module'] ?? cm['modname'] ?? '').toString().toLowerCase();
      if (cmid == null || cmid.isEmpty) continue;
      if (!tiposEntregable.contains(modType) && !tiposRecurso.contains(modType)) {
        continue;
      }

      final titulo = _decodificarEntidadesHtml((cm['name'] ?? '').toString());
      if (titulo.isEmpty) continue;

      final rawUrl = (cm['url'] ?? '').toString().trim();
      final url = rawUrl.isNotEmpty
          ? _resolverUrl(rawUrl, baseUrl)
          : '$baseUrl/mod/$modType/view.php?id=$cmid';

      final bloque = titulosSeccion[cm['sectionid']?.toString()] ??
          (cm['sectionnumber'] != null
              ? 'Sección ${cm['sectionnumber']}'
              : 'General');

      if (tiposEntregable.contains(modType)) {
        // Solo en cuestionarios la finalización equivale a haberlo realizado;
        // en tareas el estado real lo aporta /mod/assign/index.php.
        final completion = cm['completionstate'];
        final hecho = modType == 'quiz' && completion is int && completion >= 1;
        tareas.add(_crearTarea(
          cmid: cmid,
          modType: modType,
          curso: curso,
          titulo: titulo,
          bloque: bloque,
          fecha: '',
          entregada: hecho,
          url: url,
        ));
      } else {
        apuntes.add(_crearApunte(
          cmid: cmid,
          modType: modType,
          curso: curso,
          titulo: titulo,
          bloque: bloque,
          tipoRecurso: _etiquetaTipoRecurso(modType, null, titulo),
          url: url,
        ));
      }
    }

    return (tareas: tareas, apuntes: apuntes);
  }

  /// Enlaces a secciones del curso (`a[href*="section="]`, `a[href*="/course/section.php"]`).
  static List<String> extraerEnlacesSecciones(
    String htmlContent, {
    required String baseUrl,
    required String courseId,
  }) {
    final document = html_parser.parse(htmlContent);
    final host = Uri.parse(baseUrl).host;
    final vistos = <String>{};
    final resultado = <String>[];

    final anchors = document.querySelectorAll(
      'a[href*="section="], a[href*="/course/section.php"]',
    );

    for (final a in anchors) {
      final href = a.attributes['href']?.trim() ?? '';
      if (href.isEmpty || href.startsWith('#')) continue;
      final uri = Uri.tryParse(_resolverUrl(href, baseUrl));
      if (uri == null || uri.host != host) continue;

      final esSectionPhp = uri.path.endsWith('/course/section.php');
      final esViewConSeccion = uri.path.endsWith('/course/view.php') &&
          uri.queryParameters['id'] == courseId &&
          uri.queryParameters.containsKey('section');
      if (!esSectionPhp && !esViewConSeccion) continue;

      final limpia = uri.removeFragment().toString();
      if (vistos.add(limpia)) resultado.add(limpia);
    }

    return resultado;
  }

  /// Parsea cursos desde el HTML del dashboard si existen enlaces estáticos.
  static List<Curso> parseDashboardHtml(
    String htmlContent, {
    required String baseUrl,
  }) {
    final document = html_parser.parse(htmlContent);
    final cursosPorId = <String, Curso>{};

    for (final anchor in document.querySelectorAll('a[href*="/course/view.php?id="]')) {
      final rawHref = anchor.attributes['href']?.trim() ?? '';
      if (rawHref.isEmpty) continue;

      final url = _resolverUrl(rawHref, baseUrl);
      final id = _extraerQueryId(url);
      if (id == null || id.isEmpty || id == '1') continue;
      if (Uri.tryParse(url)?.queryParameters.containsKey('section') ?? false) {
        continue;
      }

      final titulo = _extraerTextoVisibleLimpio(anchor);
      if (titulo.length < 2) continue;

      final existente = cursosPorId[id];
      if (existente != null && existente.nombre.length >= titulo.length) {
        continue;
      }

      final codigo = Curso.generarCodigo(titulo);
      cursosPorId[id] = Curso(
        id: id,
        codigo: codigo,
        nombre: titulo,
        icono: Curso.iconoParaNombre('$codigo $titulo'),
        urlAulaVirtual: url,
      );
    }

    return cursosPorId.values.toList();
  }

  /// Extrae tareas (`mod/assign`, `mod/quiz`) y apuntes (`mod/resource`,
  /// `mod/folder`, `mod/url`, `mod/page`, `mod/book`) de una página de curso o sección.
  static ExtraccionCurso parseCourseHtml(
    String htmlContent, {
    required Curso curso,
    required String baseUrl,
    Map<String, String> fechasCalendarioPorCmid = const {},
  }) {
    final document = html_parser.parse(htmlContent);
    final tareasPorId = <String, Tarea>{};
    final apuntesPorId = <String, Apunte>{};

    final secciones = document.querySelectorAll(
      'li.section.main, li.course-section, [data-for="section"], div.course-section',
    );

    for (final seccion in secciones) {
      final nodoTitulo = seccion.querySelector(
        'h3.sectionname, .sectionname, [data-for="section_title"]',
      );
      final nombreUnidad =
          nodoTitulo != null ? _extraerTextoVisibleLimpio(nodoTitulo) : '';

      for (final actividad in seccion.querySelectorAll(
        'li.activity, [data-for="cmitem"], .activity-item',
      )) {
        _procesarNodoActividad(
          actividad: actividad,
          unidad: nombreUnidad.isNotEmpty ? nombreUnidad : 'General',
          curso: curso,
          baseUrl: baseUrl,
          fechasCalendarioPorCmid: fechasCalendarioPorCmid,
          tareasOut: tareasPorId,
          apuntesOut: apuntesPorId,
        );
      }
    }

    if (tareasPorId.isEmpty && apuntesPorId.isEmpty) {
      for (final actividad in document.querySelectorAll(
        'li.activity, [data-for="cmitem"], .activity-item',
      )) {
        _procesarNodoActividad(
          actividad: actividad,
          unidad: 'General',
          curso: curso,
          baseUrl: baseUrl,
          fechasCalendarioPorCmid: fechasCalendarioPorCmid,
          tareasOut: tareasPorId,
          apuntesOut: apuntesPorId,
        );
      }
    }

    // Respaldo para formatos personalizados (Tiles / Grid): enlaces directos `/mod/...`
    if (tareasPorId.isEmpty && apuntesPorId.isEmpty) {
      for (final anchor in document.querySelectorAll('a[href*="/mod/"]')) {
        final href = anchor.attributes['href']?.trim() ?? '';
        final match = RegExp(
          r'/mod/(assign|quiz|resource|folder|url|page|book)/view\.php\?id=(\d+)',
        ).firstMatch(href);
        if (match == null) continue;

        final modType = match.group(1)!;
        final cmid = match.group(2)!;
        final url = _resolverUrl(href, baseUrl);
        final titulo = _extraerTextoVisibleLimpio(anchor);
        if (titulo.isEmpty) continue;

        if (tiposEntregable.contains(modType)) {
          tareasPorId['${modType}_$cmid'] = _crearTarea(
            cmid: cmid,
            modType: modType,
            curso: curso,
            titulo: titulo,
            bloque: 'General',
            fecha: fechasCalendarioPorCmid[cmid] ?? '',
            entregada: false,
            url: url,
          );
        } else {
          final tipo = _etiquetaTipoRecurso(modType, anchor, titulo);
          apuntesPorId['${modType}_$cmid'] = _crearApunte(
            cmid: cmid,
            modType: modType,
            curso: curso,
            titulo: titulo,
            bloque: 'General',
            tipoRecurso: tipo,
            url: url,
          );
        }
      }
    }

    return (
      tareas: tareasPorId.values.toList(),
      apuntes: apuntesPorId.values.toList(),
    );
  }

  static void _procesarNodoActividad({
    required dom.Element actividad,
    required String unidad,
    required Curso curso,
    required String baseUrl,
    required Map<String, String> fechasCalendarioPorCmid,
    required Map<String, Tarea> tareasOut,
    required Map<String, Apunte> apuntesOut,
  }) {
    final anchor = actividad.querySelector(
      '.activityname a[href], .activityinstance a[href], a.aalink[href], a[href*="/mod/"]',
    );
    if (anchor == null) return;

    final rawHref = anchor.attributes['href']?.trim() ?? '';
    if (rawHref.isEmpty) return;

    final url = _resolverUrl(rawHref, baseUrl);
    final modType = _detectarTipoModulo(actividad, url);
    if (modType == null) return;

    final cmid = actividad.attributes['data-id']?.trim() ??
        _extraerIdDesdeAtributoModule(actividad.id) ??
        _extraerQueryId(url) ??
        url.hashCode.abs().toString();

    final nodoNombre = anchor.querySelector('.instancename') ??
        actividad.querySelector('.instancename') ??
        anchor;
    final titulo = _extraerTextoVisibleLimpio(nodoNombre);
    if (titulo.isEmpty) return;

    if (tiposEntregable.contains(modType)) {
      final fecha = _extraerFechaActividadMoodle(actividad) ??
          fechasCalendarioPorCmid[cmid] ??
          '';
      final nodoDescripcion = actividad.querySelector(
        '.contentafterlink, .activity-altcontent, .description .no-overflow',
      );
      final descripcion = nodoDescripcion != null
          ? _extraerTextoVisibleLimpio(nodoDescripcion)
          : '';

      tareasOut['${modType}_$cmid'] = _crearTarea(
        cmid: cmid,
        modType: modType,
        curso: curso,
        titulo: titulo,
        bloque: unidad,
        fecha: fecha,
        entregada: _detectarTareaCompletadaOEntregada(actividad),
        url: url,
        descripcion: descripcion.isNotEmpty ? descripcion : null,
      );
    } else if (tiposRecurso.contains(modType)) {
      apuntesOut['${modType}_$cmid'] = _crearApunte(
        cmid: cmid,
        modType: modType,
        curso: curso,
        titulo: titulo,
        bloque: unidad,
        tipoRecurso: _etiquetaTipoRecurso(modType, actividad, titulo),
        url: url,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // CONSTRUCCIÓN, FUSIÓN Y DEDUPLICACIÓN
  // ---------------------------------------------------------------------------

  static Tarea _crearTarea({
    required String cmid,
    required String modType,
    required Curso curso,
    required String titulo,
    required String bloque,
    required String fecha,
    required bool entregada,
    required String url,
    String? descripcion,
  }) {
    final esQuiz = modType == 'quiz';
    final bloqueFinal = bloque.trim().isEmpty ? 'General' : bloque.trim();
    return Tarea(
      id: '${modType}_$cmid',
      cursoId: curso.id,
      asignaturaCodigo: curso.codigo,
      asignaturaNombre: curso.nombre,
      titulo: titulo,
      bloque: bloqueFinal,
      descripcion: descripcion ??
          '${esQuiz ? 'Cuestionario' : 'Entrega oficial'} de "${curso.nombre}" '
              '($bloqueFinal). Pulsa "Abrir tarea" para acceder en Aula Web.',
      fechaLimiteTexto: fecha.trim().isEmpty ? 'Sin fecha' : fecha.trim(),
      entregada: entregada,
      formatoEntrega: esQuiz
          ? 'Cuestionario Moodle (mod/quiz)'
          : 'Entrega Moodle (mod/assign)',
      urlEntrega: url,
      icono: esQuiz ? Icons.quiz_outlined : Icons.assignment_outlined,
    );
  }

  static Apunte _crearApunte({
    required String cmid,
    required String modType,
    required Curso curso,
    required String titulo,
    required String bloque,
    required String tipoRecurso,
    required String url,
  }) {
    final bloqueFinal = bloque.trim().isEmpty ? 'General' : bloque.trim();
    return Apunte(
      id: '${modType}_$cmid',
      cursoId: curso.id,
      asignaturaCodigo: curso.codigo,
      asignaturaNombre: curso.nombre,
      titulo: titulo,
      unidad: bloqueFinal,
      formato: tipoRecurso,
      tamano: tipoRecurso,
      fechaPublicacion: bloqueFinal,
      resumen: 'Recurso didáctico de ${curso.nombre} ubicado en "$bloqueFinal".',
      puntosClave: [
        'Bloque / tema: $bloqueFinal',
        'Tipo de módulo Moodle: mod/$modType ($tipoRecurso)',
        'Disponible para abrir o descargar desde Aula Web.',
      ],
      url: url,
      icono: Apunte.iconoParaTipo(tipoRecurso),
    );
  }

  /// Normaliza una URL de Moodle para deduplicar (esquema + host + ruta + `id`).
  static String normalizarUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.host.isEmpty) return url.trim();
    final base = '${uri.scheme.toLowerCase()}://${uri.host.toLowerCase()}${uri.path}';
    final id = uri.queryParameters['id'];
    return id != null ? '$base?id=$id' : uri.removeFragment().toString();
  }

  /// Inserta o completa una tarea. La primera fuente manda en estado; las
  /// siguientes solo rellenan fecha o bloque si faltaban.
  static void _fusionarTarea(Map<String, Tarea> destino, Tarea nueva) {
    final clave = normalizarUrl(nueva.urlEntrega);
    final existente = destino[clave];
    if (existente == null) {
      destino[clave] = nueva;
      return;
    }
    destino[clave] = existente.copyWith(
      fechaLimiteTexto: _esFechaPlaceholder(existente.fechaLimiteTexto) &&
              !_esFechaPlaceholder(nueva.fechaLimiteTexto)
          ? nueva.fechaLimiteTexto
          : null,
      bloque: _esBloqueGenerico(existente.bloque) && !_esBloqueGenerico(nueva.bloque)
          ? nueva.bloque
          : null,
    );
  }

  static void _fusionarApunte(Map<String, Apunte> destino, Apunte nuevo) {
    final clave = normalizarUrl(nuevo.url);
    final existente = destino[clave];
    if (existente == null) {
      destino[clave] = nuevo;
      return;
    }
    if (_esBloqueGenerico(existente.unidad) && !_esBloqueGenerico(nuevo.unidad)) {
      destino[clave] = existente.copyWith(unidad: nuevo.unidad);
    }
  }

  static List<Tarea> deduplicarTareasPorUrl(List<Tarea> tareas) {
    final mapa = <String, Tarea>{};
    for (final t in tareas) {
      _fusionarTarea(mapa, t);
    }
    return mapa.values.toList();
  }

  static List<Apunte> deduplicarApuntesPorUrl(List<Apunte> apuntes) {
    final mapa = <String, Apunte>{};
    for (final a in apuntes) {
      _fusionarApunte(mapa, a);
    }
    return mapa.values.toList();
  }

  static bool _esFechaPlaceholder(String fecha) {
    final f = fecha.trim().toLowerCase();
    return f.isEmpty ||
        f == '-' ||
        f == 'sin fecha' ||
        f.startsWith('ver ');
  }

  static bool _esBloqueGenerico(String bloque) {
    final b = bloque.trim().toLowerCase();
    return b.isEmpty ||
        b == 'general' ||
        b == 'contenido general' ||
        b == 'aula virtual' ||
        b == 'recursos';
  }

  // ---------------------------------------------------------------------------
  // AYUDANTES DE TABLAS
  // ---------------------------------------------------------------------------

  static List<String> _cabecerasTabla(dom.Element tabla) {
    var ths = tabla.querySelectorAll('thead th');
    if (ths.isEmpty) {
      final primeraFila = tabla.querySelector('tr');
      ths = primeraFila?.querySelectorAll('th') ?? const [];
    }
    return ths.map((th) => _extraerTextoVisibleLimpio(th).toLowerCase()).toList();
  }

  static int? _indiceColumna(
    List<String> cabeceras,
    List<String> claves, {
    List<String> excluir = const [],
  }) {
    for (var i = 0; i < cabeceras.length; i++) {
      final h = cabeceras[i];
      if (excluir.any(h.contains)) continue;
      if (claves.any(h.contains)) return i;
    }
    return null;
  }

  static String _textoSeccionFila(
    List<dom.Element> celdas,
    List<String> textos,
    int? idxSeccion,
  ) {
    if (idxSeccion != null) {
      return idxSeccion < textos.length ? textos[idxSeccion] : '';
    }
    // Sin cabecera reconocible: la primera celda es la sección si no contiene el enlace.
    if (celdas.length > 1 && celdas.first.querySelector('a[href]') == null) {
      return _pareceFecha(textos.first) ? '' : textos.first;
    }
    return '';
  }

  static ({String url, String cmid, String modType, String titulo})?
      _primerEnlaceModulo(dom.Element fila, String paginaUrl, Set<String> tipos) {
    for (final a in fila.querySelectorAll('a[href]')) {
      final href = a.attributes['href']!.trim();
      final url = _resolverUrl(href, paginaUrl);
      final match = RegExp(r'/mod/([a-z0-9_]+)/view\.php').firstMatch(url.toLowerCase());
      if (match == null) continue;
      final modType = match.group(1)!;
      if (!tipos.contains(modType)) continue;
      final cmid = _extraerQueryId(url);
      if (cmid == null) continue;
      final titulo = _extraerTextoVisibleLimpio(a);
      if (titulo.isEmpty) continue;
      return (url: url, cmid: cmid, modType: modType, titulo: titulo);
    }
    return null;
  }

  /// `true` = entregada, `false` = pendiente, `null` = texto no reconocido.
  static bool? _clasificarEstadoEntrega(String texto) {
    final t = texto.toLowerCase().trim();
    if (t.isEmpty) return null;
    const pendientes = [
      'sin entrega', 'no entregado', 'no enviado', 'no hay entrega', 'sin enviar',
      'nothing submitted', 'no submission', 'no attempt', 'not submitted',
      'borrador', 'draft', 'pendiente',
    ];
    if (pendientes.any(t.contains)) return false;
    const entregadas = [
      'enviado', 'entregado', 'submitted', 'calificado', 'graded', 'evaluado',
    ];
    if (entregadas.any(t.contains)) return true;
    return null;
  }

  static bool _pareceFecha(String texto) {
    final t = texto.toLowerCase();
    return RegExp(r'\d{1,2}\s+de\s+[a-záéíóú]+').hasMatch(t) ||
        RegExp(r'\d{1,2}/\d{1,2}/\d{2,4}').hasMatch(t) ||
        RegExp(
          r'\d{1,2}\s+(january|february|march|april|may|june|july|august|september|october|november|december)',
        ).hasMatch(t);
  }

  // ---------------------------------------------------------------------------
  // AYUDANTES GENERALES
  // ---------------------------------------------------------------------------

  static String? _detectarTipoModulo(dom.Element actividad, String url) {
    for (final cls in actividad.classes) {
      if (cls.startsWith('modtype_')) {
        return cls.substring('modtype_'.length).toLowerCase();
      }
    }
    return RegExp(r'/mod/([a-z0-9_]+)/').firstMatch(url.toLowerCase())?.group(1);
  }

  static String _etiquetaTipoRecurso(
    String modType,
    dom.Element? contenedor,
    String titulo,
  ) {
    switch (modType) {
      case 'folder':
        return 'Carpeta';
      case 'url':
        return 'Enlace URL';
      case 'page':
        return 'Página';
      case 'book':
        return 'Libro';
      case 'resource':
      default:
        final iconSrc = contenedor
                ?.querySelector(
                  'img.activityicon, .activityiconcontainer img, img.icon, img',
                )
                ?.attributes['src']
                ?.toLowerCase() ??
            '';
        final detalles = contenedor
                ?.querySelector('.resourcelinkdetails, .activitybadge')
                ?.text
                .toLowerCase() ??
            '';
        final combinado = '$iconSrc $detalles ${titulo.toLowerCase()}';
        if (combinado.contains('pdf')) return 'PDF';
        if (combinado.contains('archive') ||
            combinado.contains('zip') ||
            combinado.contains('rar')) {
          return 'Archivo ZIP';
        }
        if (combinado.contains('powerpoint') ||
            combinado.contains('presentation') ||
            combinado.contains('ppt')) {
          return 'Presentación';
        }
        if (combinado.contains('spreadsheet') || combinado.contains('xls')) {
          return 'Hoja de cálculo';
        }
        return 'Archivo';
    }
  }

  /// Fechas de `[data-region="activity-dates"]` (Moodle 4.x).
  static String? _extraerFechaActividadMoodle(dom.Element actividad) {
    final region = actividad.querySelector(
      '[data-region="activity-dates"], .activity-dates',
    );
    if (region == null) return null;

    final lineas = region
        .querySelectorAll('div')
        .map(_extraerTextoVisibleLimpio)
        .where((t) => t.isNotEmpty)
        .toList();
    final textos = lineas.isNotEmpty ? lineas : [_extraerTextoVisibleLimpio(region)];

    for (final linea in textos) {
      final lower = linea.toLowerCase();
      if (lower.contains('cierre') ||
          lower.contains('vencimiento') ||
          lower.contains('entrega') ||
          lower.contains('due') ||
          lower.contains('closes')) {
        return _resumirFechaMoodleTexto(linea);
      }
    }
    return textos.first.isNotEmpty ? _resumirFechaMoodleTexto(textos.first) : null;
  }

  static String _resumirFechaMoodleTexto(String textoCrudo) {
    var limpio = textoCrudo.replaceFirst(
      RegExp(
        r'^(cierre|vencimiento|fecha de entrega|closes|due)\s*:\s*',
        caseSensitive: false,
      ),
      '',
    );
    limpio = limpio.replaceFirst(
      RegExp(
        r'^(lunes|martes|miércoles|miercoles|jueves|viernes|sábado|sabado|domingo)\s*,\s*',
        caseSensitive: false,
      ),
      '',
    );

    final matchEs = RegExp(
      r'(\d{1,2})\s+de\s+([a-záéíóú]+)(?:\s+de\s+\d{4})?(?:[,\s]+(\d{1,2}:\d{2}))?',
      caseSensitive: false,
    ).firstMatch(limpio);

    if (matchEs != null) {
      final dia = matchEs.group(1)!;
      final mes = matchEs.group(2)!;
      final mesCorto = mes.length >= 3
          ? '${mes[0].toUpperCase()}${mes.substring(1, 3).toLowerCase()}'
          : mes;
      final hora = matchEs.group(3);
      return hora != null ? '$dia $mesCorto · $hora' : '$dia $mesCorto';
    }

    return limpio.length > 26 ? '${limpio.substring(0, 26)}…' : limpio;
  }

  static bool _detectarTareaCompletadaOEntregada(dom.Element actividad) {
    final nodo = actividad.querySelector(
      '[data-region="completion-info"], .completion-info, .activity-completion',
    );
    if (nodo == null) return false;

    if (nodo.querySelector(
          '.btn-success, .badge.bg-success, [data-toggletype="manual:undo"]',
        ) !=
        null) {
      return true;
    }

    final texto = nodo.text.toLowerCase();
    return (texto.contains('hecho') ||
            texto.contains('completado') ||
            texto.contains('done')) &&
        !texto.contains('marcar como hecho') &&
        !texto.contains('mark as done') &&
        !texto.contains('por hacer');
  }

  /// Texto visible sin nodos de accesibilidad (`.accesshide`, `.sr-only`, `.visually-hidden`).
  static String _extraerTextoVisibleLimpio(dom.Node nodo) {
    final buffer = StringBuffer();

    void recorrer(dom.Node actual) {
      if (actual.nodeType == dom.Node.TEXT_NODE) {
        buffer.write(actual.text ?? '');
        return;
      }
      if (actual is dom.Element) {
        final clases = actual.classes;
        if (clases.contains('accesshide') ||
            clases.contains('sr-only') ||
            clases.contains('visually-hidden')) {
          return;
        }
        for (final hijo in actual.nodes) {
          recorrer(hijo);
        }
      }
    }

    recorrer(nodo);
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _decodificarEntidadesHtml(String raw) {
    if (!raw.contains('&') && !raw.contains('<')) return raw.trim();
    return html_parser
            .parseFragment(raw)
            .text
            ?.replaceAll(RegExp(r'\s+'), ' ')
            .trim() ??
        raw.trim();
  }

  static String _resolverUrl(String href, String base) {
    if (href.startsWith('http://') || href.startsWith('https://')) return href;
    return Uri.parse(base).resolve(href).toString();
  }

  static String? _extraerQueryId(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.queryParameters.containsKey('id')) {
      return uri.queryParameters['id'];
    }
    return RegExp(r'[?&]id=(\d+)').firstMatch(url)?.group(1);
  }

  static String? _extraerIdDesdeAtributoModule(String elementId) {
    return elementId.startsWith('module-')
        ? elementId.substring('module-'.length)
        : null;
  }

  static int _inicioCursoAcademicoUnix() {
    final ahora = DateTime.now();
    final anio = ahora.month >= 9 ? ahora.year : ahora.year - 1;
    return DateTime(anio, 9, 1).millisecondsSinceEpoch ~/ 1000;
  }

  static String _formatearUnixTimestamp(int seconds) {
    const meses = [
      'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
      'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
    ];
    final dt = DateTime.fromMillisecondsSinceEpoch(seconds * 1000).toLocal();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${meses[dt.month - 1]} · $hh:$mm';
  }

  // ---------------------------------------------------------------------------
  // DETECCIÓN DE SESIÓN CADUCADA
  // ---------------------------------------------------------------------------

  void _verificarEstadoAutenticacionBasico(http.Response response) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      _sessionService.markSessionExpired(reason: 'HTTP ${response.statusCode}');
      throw const MoodleSessionRequiredException(
        'Sesión caducada o no autorizada. Pulsa "Reconectar" para iniciar sesión.',
      );
    }

    final location = (response.headers['location'] ?? '').toLowerCase();
    final finalUri = response.request?.url;
    if (location.contains('cerbero.jccm.es') ||
        location.contains('/login/') ||
        SessionService.isCerberoSsoUrl(finalUri) ||
        (finalUri != null && finalUri.path.toLowerCase().contains('/login/'))) {
      _sessionService.markSessionExpired(
        reason: 'Redirección SSO detectada (${finalUri ?? location})',
      );
      throw const MoodleSessionRequiredException(
        'Tu sesión ha caducado y redirigió a Cerbero JCCM.',
      );
    }
  }

  void _verificarSesionEnRespuestaHttp(http.Response response) {
    _verificarEstadoAutenticacionBasico(response);
    if (response.statusCode == 200 && _esPaginaLoginNoAutenticada(response.body)) {
      _sessionService.markSessionExpired(
        reason: 'Página de autenticación / Cerbero detectada',
      );
      throw const MoodleSessionRequiredException(
        'La sesión de Moodle ha caducado. Pulsa "Reconectar" para volver a entrar.',
      );
    }
  }

  static bool _esExcepcionSesionCaducadaAjax(Map<dynamic, dynamic> exception) {
    final code = (exception['errorcode'] ?? '').toString().toLowerCase();
    final msg = (exception['message'] ?? '').toString().toLowerCase();
    return code.contains('login') ||
        code.contains('sesskey') ||
        code.contains('notloggedin') ||
        msg.contains('sesskey') ||
        msg.contains('iniciar sesión') ||
        msg.contains('log in');
  }

  /// Una página autenticada de Moodle siempre incluye `"sesskey"` en `M.cfg`;
  /// así un simple enlace de salida hacia Cerbero no se confunde con un login.
  static bool _esPaginaLoginNoAutenticada(String html) {
    final lower = html.toLowerCase();
    return RegExp(
          r'<body[^>]*class="[^"]*\b(notloggedin|guestuser)\b[^"]*"',
          caseSensitive: false,
        ).hasMatch(html) ||
        lower.contains('id="page-login-index"') ||
        (lower.contains('cerbero.jccm.es') && !lower.contains('"sesskey"'));
  }
}
