import 'dart:convert';
import 'package:flutter/foundation.dart';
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

/// Servicio encargado de extraer asignaturas, tareas y apuntes reales desde
/// `https://aulasciclos2627.castillalamancha.es` empleando `MoodleSession` y `sesskey`.
class MoodleScraperService {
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

  /// Ejecuta la extracción completa: cursos (AJAX o HTML), eventos de calendario,
  /// tareas y recursos de cada curso, persistiendo el resultado en SQLite.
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

    // 1. Obtener cursos matriculados (primero vía AJAX de Moodle 4.x, respaldo por HTML)
    List<Curso> cursos = await _obtenerCursosPorAjax(
      baseUrl: baseUrl,
      sesskey: sesskey,
    );

    if (cursos.isEmpty) {
      cursos = await _obtenerCursosPorHtml(baseUrl: baseUrl);
    }

    // 2. Obtener fechas límite próximas desde el calendario AJAX de Moodle
    final fechasPorCmid = await _obtenerFechasCalendarioPorAjax(
      baseUrl: baseUrl,
      sesskey: sesskey,
    );

    // 3. Recorrer cada curso descargando `/course/view.php?id=...`
    final todasLasTareas = <Tarea>[];
    final todosLosApuntes = <Apunte>[];

    for (final curso in cursos) {
      try {
        final urlCurso = curso.urlAulaVirtual.isNotEmpty
            ? curso.urlAulaVirtual
            : '$baseUrl/course/view.php?id=${curso.id}';

        final response = await _httpClient.get(
          Uri.parse(urlCurso),
          headers: _buildHeaders(),
        );

        if (response.statusCode == 200) {
          // Detectar si la cookie expiró y redirigió al formulario de login
          if (_esPaginaLoginNoAutenticada(response.body)) {
            _sessionService.clearSession();
            throw const MoodleSessionRequiredException(
              'La sesión de Moodle ha caducado. Vuelve a entrar en "Aula Web".',
            );
          }

          final extraido = parseCourseHtml(
            response.body,
            curso: curso,
            baseUrl: baseUrl,
            fechasCalendarioPorCmid: fechasPorCmid,
          );

          todasLasTareas.addAll(extraido.tareas);
          todosLosApuntes.addAll(extraido.apuntes);
        } else {
          debugPrint(
            '[EduAICLM][MoodleScraper] HTTP ${response.statusCode} al descargar curso ${curso.id} ($urlCurso)',
          );
        }
      } on MoodleSessionRequiredException {
        rethrow;
      } catch (e) {
        debugPrint(
          '[EduAICLM][MoodleScraper] Error procesando curso ${curso.id} (${curso.nombre}): $e',
        );
      }
    }

    // 4. Persistir todo en SQLite para caché local offline
    await _databaseService.guardarSincronizacionCompleta(
      cursos: cursos,
      tareas: todasLasTareas,
      apuntes: todosLosApuntes,
    );

    debugPrint(
      '[EduAICLM][MoodleScraper] Sincronización finalizada y guardada en SQLite -> '
      'Cursos: ${cursos.length} | '
      'Tareas: ${todasLasTareas.length} | '
      'Apuntes: ${todosLosApuntes.length}',
    );

    return MoodleSyncResult(
      cursos: cursos,
      tareas: todasLasTareas,
      apuntes: todosLosApuntes,
    );
  }

  /// Consulta `core_course_get_enrolled_courses_by_timeline_classification`
  /// en `/lib/ajax/service.php?sesskey=<sesskey>`.
  Future<List<Curso>> _obtenerCursosPorAjax({
    required String baseUrl,
    required String sesskey,
  }) async {
    final clasificaciones = <String>['all', 'inprogress'];
    final cursosPorId = <String, Curso>{};

    for (final clasificacion in clasificaciones) {
      try {
        final uri = Uri.parse(
          '$baseUrl/lib/ajax/service.php?sesskey=$sesskey'
          '&info=core_course_get_enrolled_courses_by_timeline_classification',
        );

        final payload = jsonEncode([
          {
            'index': 0,
            'methodname':
                'core_course_get_enrolled_courses_by_timeline_classification',
            'args': {
              'offset': 0,
              'limit': 0,
              'classification': clasificacion,
              'sort': 'fullname',
              'customfieldname': '',
              'customfieldvalue': '',
            },
          },
        ]);

        final response = await _httpClient.post(
          uri,
          headers: _buildHeaders(isJsonAjax: true),
          body: payload,
        );

        if (response.statusCode != 200) continue;

        final decoded = jsonDecode(response.body);
        if (decoded is! List || decoded.isEmpty) continue;

        final firstResult = decoded.first;
        if (firstResult is! Map<String, dynamic>) continue;

        if (firstResult['error'] == true) {
          final exception = firstResult['exception'];
          debugPrint(
            '[EduAICLM][MoodleScraper] Aviso AJAX cursos ($clasificacion): $exception',
          );
          continue;
        }

        final data = firstResult['data'];
        if (data is! Map<String, dynamic>) continue;
        final rawCourses = data['courses'];
        if (rawCourses is! List) continue;

        for (final item in rawCourses) {
          if (item is! Map<String, dynamic>) continue;
          final id = item['id']?.toString();
          if (id == null || id.isEmpty || id == '1') continue;

          final fullnameRaw = (item['fullname'] ?? 'Asignatura').toString();
          final nombre = _decodificarEntidadesHtml(fullnameRaw);
          final shortname =
              _decodificarEntidadesHtml((item['shortname'] ?? '').toString());
          final categoria = _decodificarEntidadesHtml(
            (item['coursecategory'] ?? 'Aula Ciclos CLM').toString(),
          );
          final viewUrl = (item['viewurl'] ?? '').toString().trim();
          final urlFinal = viewUrl.isNotEmpty
              ? viewUrl
              : '$baseUrl/course/view.php?id=$id';

          double progreso = 0.0;
          if (item['hasprogress'] == true && item['progress'] is num) {
            progreso = ((item['progress'] as num).toDouble() / 100.0)
                .clamp(0.0, 1.0);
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
            urlAulaVirtual: urlFinal,
          );
        }

        if (cursosPorId.isNotEmpty) {
          break;
        }
      } catch (e) {
        debugPrint(
          '[EduAICLM][MoodleScraper] Error en llamada AJAX de cursos ($clasificacion): $e',
        );
      }
    }

    return cursosPorId.values.toList();
  }

  /// Respaldo: extrae cursos directamente del HTML estático de `/my/courses.php` o `/my/`.
  Future<List<Curso>> _obtenerCursosPorHtml({required String baseUrl}) async {
    final rutas = <String>['$baseUrl/my/courses.php', '$baseUrl/my/'];
    for (final ruta in rutas) {
      try {
        final response = await _httpClient.get(
          Uri.parse(ruta),
          headers: _buildHeaders(),
        );
        if (response.statusCode == 200) {
          final cursos = parseDashboardHtml(response.body, baseUrl: baseUrl);
          if (cursos.isNotEmpty) return cursos;
        }
      } catch (e) {
        debugPrint(
          '[EduAICLM][MoodleScraper] Error descargando dashboard HTML ($ruta): $e',
        );
      }
    }
    return const [];
  }

  /// Consulta `core_calendar_get_action_events_by_timesort` para enriquecer
  /// las fechas límite exactas de las entregas (`mod/assign`).
  Future<Map<String, String>> _obtenerFechasCalendarioPorAjax({
    required String baseUrl,
    required String sesskey,
  }) async {
    final mapaFechas = <String, String>{};
    try {
      final uri = Uri.parse(
        '$baseUrl/lib/ajax/service.php?sesskey=$sesskey'
        '&info=core_calendar_get_action_events_by_timesort',
      );

      final hace30DiasSegundos = DateTime.now()
              .subtract(const Duration(days: 30))
              .millisecondsSinceEpoch ~/
          1000;

      final payload = jsonEncode([
        {
          'index': 0,
          'methodname': 'core_calendar_get_action_events_by_timesort',
          'args': {
            'limitnum': 50,
            'timesortfrom': hace30DiasSegundos,
            'limittononsuspendedevents': true,
          },
        },
      ]);

      final response = await _httpClient.post(
        uri,
        headers: _buildHeaders(isJsonAjax: true),
        body: payload,
      );

      if (response.statusCode != 200) return mapaFechas;

      final decoded = jsonDecode(response.body);
      if (decoded is! List || decoded.isEmpty) return mapaFechas;
      final first = decoded.first;
      if (first is! Map<String, dynamic> || first['error'] == true) {
        return mapaFechas;
      }

      final events = (first['data'] as Map<String, dynamic>?)?['events'];
      if (events is! List) return mapaFechas;

      for (final ev in events) {
        if (ev is! Map<String, dynamic>) continue;
        final timestart = ev['timestart'];
        if (timestart is! int) continue;

        final actionUrl =
            ((ev['action'] as Map<String, dynamic>?)?['url'] ?? ev['url'] ?? '')
                .toString();
        final cmid = _extraerQueryId(actionUrl);
        if (cmid != null && cmid.isNotEmpty) {
          mapaFechas[cmid] = _formatearUnixTimestamp(timestart);
        }
      }
    } catch (e) {
      debugPrint(
        '[EduAICLM][MoodleScraper] Aviso obteniendo eventos de calendario: $e',
      );
    }
    return mapaFechas;
  }

  /// Parsea cursos desde el HTML de `dashboard.html` si existen enlaces estáticos.
  static List<Curso> parseDashboardHtml(
    String htmlContent, {
    required String baseUrl,
  }) {
    final document = html_parser.parse(htmlContent);
    final cursosPorId = <String, Curso>{};

    final anchors = document.querySelectorAll(
      '.coursebox a[href*="/course/view.php?id="], '
      '.coursename a[href*="/course/view.php?id="], '
      '.dashboard-card a[href*="/course/view.php?id="], '
      'a.aalink.coursename[href*="/course/view.php?id="], '
      '[data-region="course-content"] a[href*="/course/view.php?id="], '
      'a[href*="/course/view.php?id="]',
    );

    for (final anchor in anchors) {
      final rawHref = anchor.attributes['href']?.trim() ?? '';
      if (rawHref.isEmpty) continue;

      final url = _resolverUrl(rawHref, baseUrl);
      final id = _extraerQueryId(url);
      if (id == null || id.isEmpty || id == '1') continue;

      final titulo = _extraerTextoVisibleLimpio(anchor);
      if (titulo.isEmpty || titulo.length < 2) continue;

      // Conservar el título más descriptivo si aparece varias veces en la página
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

  /// Extrae todas las tareas (`mod/assign`) y apuntes/recursos
  /// (`mod/resource`, `mod/folder`, `mod/url`, `mod/page`, `mod/book`)
  /// desde el HTML real de un curso (`/course/view.php?id=...`).
  static ({List<Tarea> tareas, List<Apunte> apuntes}) parseCourseHtml(
    String htmlContent, {
    required Curso curso,
    required String baseUrl,
    Map<String, String> fechasCalendarioPorCmid = const {},
  }) {
    final document = html_parser.parse(htmlContent);
    final tareasPorId = <String, Tarea>{};
    final apuntesPorId = <String, Apunte>{};

    // Recorrer por secciones del curso para conservar el nombre de la Unidad/Tema
    final secciones = document.querySelectorAll(
      'li.section.main, li.course-section, [data-for="section"], div.course-section',
    );

    if (secciones.isNotEmpty) {
      for (final seccion in secciones) {
        final nodoTituloSeccion = seccion.querySelector(
          'h3.sectionname, .sectionname, [data-for="section_title"]',
        );
        final nombreUnidad = nodoTituloSeccion != null
            ? _extraerTextoVisibleLimpio(nodoTituloSeccion)
            : 'Contenido general';

        final actividades = seccion.querySelectorAll(
          'li.activity, [data-for="cmitem"], .activity-item',
        );

        for (final actividad in actividades) {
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
    }

    // Si el formato del curso no agrupa en `li.section`, buscar nodos `li.activity` globales
    if (tareasPorId.isEmpty && apuntesPorId.isEmpty) {
      final actividadesGlobales = document.querySelectorAll(
        'li.activity, [data-for="cmitem"], .activity-item',
      );
      for (final actividad in actividadesGlobales) {
        _procesarNodoActividad(
          actividad: actividad,
          unidad: 'Aula Virtual',
          curso: curso,
          baseUrl: baseUrl,
          fechasCalendarioPorCmid: fechasCalendarioPorCmid,
          tareasOut: tareasPorId,
          apuntesOut: apuntesPorId,
        );
      }
    }

    // Respaldo final para temas personalizados (Tiles / Grid): buscar enlaces directos `/mod/...`
    if (tareasPorId.isEmpty && apuntesPorId.isEmpty) {
      final enlacesMod = document.querySelectorAll('a[href*="/mod/"]');
      for (final anchor in enlacesMod) {
        final href = anchor.attributes['href']?.trim() ?? '';
        final modMatch = RegExp(
          r'/mod/(assign|resource|folder|url|page|book)/view\.php\?id=(\d+)',
        ).firstMatch(href);
        if (modMatch == null) continue;

        final modType = modMatch.group(1)!;
        final cmid = modMatch.group(2)!;
        final urlCompleta = _resolverUrl(href, baseUrl);
        final titulo = _extraerTextoVisibleLimpio(anchor);
        if (titulo.isEmpty) continue;

        if (modType == 'assign') {
          tareasPorId['assign_$cmid'] = Tarea(
            id: 'assign_$cmid',
            cursoId: curso.id,
            asignaturaCodigo: curso.codigo,
            asignaturaNombre: curso.nombre,
            titulo: titulo,
            fechaLimiteTexto:
                fechasCalendarioPorCmid[cmid] ?? 'Ver fecha en Moodle',
            entregada: false,
            urlEntrega: urlCompleta,
          );
        } else {
          final tipoRecurso = _etiquetaTipoRecurso(modType, anchor, titulo);
          apuntesPorId['${modType}_$cmid'] = Apunte(
            id: '${modType}_$cmid',
            cursoId: curso.id,
            asignaturaCodigo: curso.codigo,
            asignaturaNombre: curso.nombre,
            titulo: titulo,
            unidad: 'Recursos',
            formato: tipoRecurso,
            url: urlCompleta,
            icono: Apunte.iconoParaTipo(tipoRecurso),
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
      '.activityname a[href], '
      '.activityinstance a[href], '
      'a.aalink[href], '
      'a[href*="/mod/"]',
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

    final nodoNombre =
        anchor.querySelector('.instancename') ??
        actividad.querySelector('.instancename') ??
        anchor;
    final titulo = _extraerTextoVisibleLimpio(nodoNombre);
    if (titulo.isEmpty) return;

    if (modType == 'assign') {
      final fechaHtml = _extraerFechaActividadMoodle(actividad);
      final fechaFinal = fechaHtml ??
          fechasCalendarioPorCmid[cmid] ??
          'Ver entrega en Moodle';
      final entregada = _detectarTareaCompletadaOEntregada(actividad);
      final nodoDescripcion = actividad.querySelector(
        '.contentafterlink, .activity-altcontent, .description .no-overflow',
      );
      final descripcionExtra = nodoDescripcion != null
          ? _extraerTextoVisibleLimpio(nodoDescripcion)
          : '';

      tareasOut['assign_$cmid'] = Tarea(
        id: 'assign_$cmid',
        cursoId: curso.id,
        asignaturaCodigo: curso.codigo,
        asignaturaNombre: curso.nombre,
        titulo: titulo,
        descripcion: descripcionExtra.isNotEmpty
            ? descripcionExtra
            : 'Entrega oficial en "${curso.nombre}" ($unidad). Pulsa "Abrir tarea" para acceder en Aula Web.',
        fechaLimiteTexto: fechaFinal,
        entregada: entregada,
        urlEntrega: url,
      );
    } else if (const {
      'resource',
      'folder',
      'url',
      'page',
      'book',
    }.contains(modType)) {
      final tipoRecurso = _etiquetaTipoRecurso(modType, actividad, titulo);
      apuntesOut['${modType}_$cmid'] = Apunte(
        id: '${modType}_$cmid',
        cursoId: curso.id,
        asignaturaCodigo: curso.codigo,
        asignaturaNombre: curso.nombre,
        titulo: titulo,
        unidad: unidad,
        formato: tipoRecurso,
        tamano: tipoRecurso,
        fechaPublicacion: unidad,
        resumen:
            'Recurso didáctico de ${curso.nombre} ubicado en "$unidad".',
        puntosClave: [
          'Sección del curso: $unidad',
          'Tipo de módulo Moodle: mod/$modType ($tipoRecurso)',
          'Disponible para abrir o descargar desde Aula Web.',
        ],
        url: url,
        icono: Apunte.iconoParaTipo(tipoRecurso),
      );
    }
  }

  static String? _detectarTipoModulo(dom.Element actividad, String url) {
    for (final cls in actividad.classes) {
      if (cls.startsWith('modtype_')) {
        return cls.substring('modtype_'.length).toLowerCase();
      }
    }
    final match = RegExp(r'/mod/([a-z0-9_]+)/').firstMatch(url.toLowerCase());
    return match?.group(1);
  }

  static String _etiquetaTipoRecurso(
    String modType,
    dom.Element contenedor,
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
                .querySelector('img.activityicon, .activityiconcontainer img')
                ?.attributes['src']
                ?.toLowerCase() ??
            '';
        final detalles = contenedor
                .querySelector('.resourcelinkdetails, .activitybadge')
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

  /// Extrae fechas de `[data-region="activity-dates"]` en Moodle 4.x
  /// (por ejemplo: "Cierre: martes, 16 de diciembre de 2026, 23:59").
  static String? _extraerFechaActividadMoodle(dom.Element actividad) {
    final regionFechas = actividad.querySelector(
      '[data-region="activity-dates"], .activity-dates',
    );
    if (regionFechas == null) return null;

    final lineas = regionFechas
        .querySelectorAll('div')
        .map(_extraerTextoVisibleLimpio)
        .where((t) => t.isNotEmpty)
        .toList();

    final textos = lineas.isNotEmpty
        ? lineas
        : [_extraerTextoVisibleLimpio(regionFechas)];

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

    if (textos.isNotEmpty && textos.first.isNotEmpty) {
      return _resumirFechaMoodleTexto(textos.first);
    }
    return null;
  }

  static String _resumirFechaMoodleTexto(String textoCrudo) {
    // Elimina prefijos como "Cierre:" o "Vencimiento:"
    var limpio = textoCrudo.replaceFirst(
      RegExp(
        r'^(cierre|vencimiento|fecha de entrega|closes|due)\s*:\s*',
        caseSensitive: false,
      ),
      '',
    );
    // Elimina el día de la semana inicial si viene en formato largo ("martes, 16 de diciembre de 2026, 23:59")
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
      final mesCompleto = matchEs.group(2)!;
      final mesCorto = mesCompleto.length >= 3
          ? '${mesCompleto[0].toUpperCase()}${mesCompleto.substring(1, 3).toLowerCase()}'
          : mesCompleto;
      final hora = matchEs.group(3);
      return hora != null ? '$dia $mesCorto · $hora' : '$dia $mesCorto';
    }

    return limpio.length > 26 ? '${limpio.substring(0, 26)}…' : limpio;
  }

  /// Detecta si Moodle marca la tarea como completada/entregada en el curso.
  static bool _detectarTareaCompletadaOEntregada(dom.Element actividad) {
    final completionNode = actividad.querySelector(
      '[data-region="completion-info"], .completion-info, .activity-completion',
    );
    if (completionNode == null) return false;

    if (completionNode.querySelector(
          '.btn-success, .badge.bg-success, [data-toggletype="manual:undo"]',
        ) !=
        null) {
      return true;
    }

    final texto = completionNode.text.toLowerCase();
    if ((texto.contains('hecho') ||
            texto.contains('completado') ||
            texto.contains('done')) &&
        !texto.contains('marcar como hecho') &&
        !texto.contains('mark as done') &&
        !texto.contains('por hacer')) {
      return true;
    }
    return false;
  }

  /// Extrae el texto visible eliminando nodos ocultos de accesibilidad de Moodle
  /// (`.accesshide`, `.sr-only`, `.visually-hidden`) como " Tarea" o " Archivo".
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

  static String _resolverUrl(String href, String baseUrl) {
    if (href.startsWith('http://') || href.startsWith('https://')) {
      return href;
    }
    return Uri.parse(baseUrl).resolve(href).toString();
  }

  static String? _extraerQueryId(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.queryParameters.containsKey('id')) {
      return uri.queryParameters['id'];
    }
    final match = RegExp(r'[?&]id=(\d+)').firstMatch(url);
    return match?.group(1);
  }

  static String? _extraerIdDesdeAtributoModule(String elementId) {
    if (elementId.startsWith('module-')) {
      return elementId.substring('module-'.length);
    }
    return null;
  }

  static bool _esPaginaLoginNoAutenticada(String html) {
    return RegExp(
          r'<body[^>]*class="[^"]*\b(notloggedin|guestuser)\b[^"]*"',
          caseSensitive: false,
        ).hasMatch(html) ||
        html.contains('id="page-login-index"');
  }

  static String _formatearUnixTimestamp(int seconds) {
    const meses = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    final dt = DateTime.fromMillisecondsSinceEpoch(seconds * 1000).toLocal();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${meses[dt.month - 1]} · $hh:$mm';
  }
}
