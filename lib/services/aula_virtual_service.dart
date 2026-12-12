import 'package:flutter/material.dart';
import '../models/apunte.dart';
import '../models/curso.dart';
import '../models/mensaje_chat.dart';
import '../models/tarea.dart';
import 'database_service.dart';
import 'moodle_scraper_service.dart';
import 'session_service.dart';

/// Resultado devuelto a la interfaz tras pulsar el botón "Sincronizar".
class ResultadoSincronizacionUI {
  final bool exito;
  final bool requiereLogin;
  final String mensaje;

  const ResultadoSincronizacionUI({
    required this.exito,
    this.requiereLogin = false,
    required this.mensaje,
  });
}

/// Servicio central de datos y estado reactivo del Aula Virtual.
/// Gestiona la carga desde caché SQLite, la extracción real mediante
/// `MoodleScraperService` y el motor contextual del Asistente IA.
class AulaVirtualService extends ChangeNotifier {
  final SessionService _sessionService;
  final DatabaseService _databaseService;
  late final MoodleScraperService _scraperService;

  int _seccionActiva = 0; // 0: IA, 1: Asignaturas, 2: Tareas y Apuntes, 3: Aula Web
  String _busqueda = '';
  String? _cursoSeleccionadoId;
  bool _sincronizando = false;
  bool _usandoDatosReales = false;
  String _ultimaSincronizacion = 'Datos de muestra';
  String _urlAulaWebActiva =
      'https://aulasciclos2627.castillalamancha.es/my/courses.php';
  String _tituloAulaWebActivo = 'Mis Cursos · Aula Ciclos CLM';

  late List<Curso> _cursos;
  late List<Tarea> _tareas;
  late List<Apunte> _apuntes;
  late List<MensajeChat> _mensajes;

  static const List<String> sugerenciasRapidasIA = [
    '¿Qué entregas tengo pendientes?',
    'Resumen de mis asignaturas',
    'Planificar estudio de hoy',
    '¿Qué apuntes tengo disponibles?',
    '¿Qué tareas ya he entregado?',
  ];

  AulaVirtualService({
    SessionService? sessionService,
    DatabaseService? databaseService,
    MoodleScraperService? scraperService,
  })  : _sessionService = sessionService ?? SessionService.instance,
        _databaseService = databaseService ?? DatabaseService.instance {
    _scraperService = scraperService ??
        MoodleScraperService(
          sessionService: _sessionService,
          databaseService: _databaseService,
        );
    _inicializarDatosMock();
  }

  // Getters de estado general
  int get seccionActiva => _seccionActiva;
  String get busqueda => _busqueda;
  String? get cursoSeleccionadoId => _cursoSeleccionadoId;
  bool get sincronizando => _sincronizando;
  bool get usandoDatosReales => _usandoDatosReales;
  String get ultimaSincronizacion => _ultimaSincronizacion;
  String get urlAulaWebActiva => _urlAulaWebActiva;
  String get tituloAulaWebActivo => _tituloAulaWebActivo;

  List<Curso> get cursos => List.unmodifiable(_cursos);
  List<MensajeChat> get mensajes => List.unmodifiable(_mensajes);

  int get totalTareasPendientes =>
      _tareas.where((t) => !t.entregada).length;

  int tareasPendientesPorCurso(String cursoId) =>
      _tareas.where((t) => t.cursoId == cursoId && !t.entregada).length;

  Curso? obtenerCursoPorId(String? id) {
    if (id == null) return null;
    for (final c in _cursos) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Carga al arranque los cursos, tareas y apuntes persistidos en SQLite si existen.
  Future<void> cargarCacheLocal() async {
    try {
      final hayCache = await _databaseService.tieneDatosCacheados();
      if (!hayCache) return;

      final cursosDb = await _databaseService.obtenerCursos();
      final tareasDb = await _databaseService.obtenerTareas();
      final apuntesDb = await _databaseService.obtenerApuntes();

      if (cursosDb.isNotEmpty) {
        _aplicarDatosSincronizados(
          cursos: cursosDb,
          tareas: tareasDb,
          apuntes: apuntesDb,
          etiquetaEstado: 'Caché SQLite',
        );
        debugPrint(
          '[EduAICLM][Cache SQLite] Cargados desde almacenamiento local -> '
          'Cursos: ${cursosDb.length} | '
          'Tareas: ${tareasDb.length} | '
          'Apuntes: ${apuntesDb.length}',
        );
      }
    } catch (e) {
      debugPrint('[EduAICLM][AulaVirtualService] Error leyendo caché SQLite: $e');
    }
  }

  /// Lista de tareas filtradas por curso opcional y por el buscador superior.
  List<Tarea> obtenerTareas({String? cursoId}) {
    final q = _busqueda.trim().toLowerCase();
    return _tareas.where((t) {
      final coincideCurso = cursoId == null || t.cursoId == cursoId;
      final coincideBusqueda = q.isEmpty ||
          t.titulo.toLowerCase().contains(q) ||
          t.asignaturaNombre.toLowerCase().contains(q) ||
          t.asignaturaCodigo.toLowerCase().contains(q) ||
          t.descripcion.toLowerCase().contains(q);
      return coincideCurso && coincideBusqueda;
    }).toList();
  }

  /// Lista de apuntes filtrados por curso opcional y por el buscador superior.
  List<Apunte> obtenerApuntes({String? cursoId}) {
    final q = _busqueda.trim().toLowerCase();
    return _apuntes.where((a) {
      final coincideCurso = cursoId == null || a.cursoId == cursoId;
      final coincideBusqueda = q.isEmpty ||
          a.titulo.toLowerCase().contains(q) ||
          a.asignaturaNombre.toLowerCase().contains(q) ||
          a.asignaturaCodigo.toLowerCase().contains(q) ||
          a.unidad.toLowerCase().contains(q) ||
          a.formato.toLowerCase().contains(q);
      return coincideCurso && coincideBusqueda;
    }).toList();
  }

  void cambiarSeccion(int index) {
    if (_seccionActiva == index) return;
    _seccionActiva = index;
    notifyListeners();
  }

  void actualizarBusqueda(String valor) {
    if (_busqueda == valor) return;
    _busqueda = valor;
    notifyListeners();
  }

  void seleccionarCurso(String? cursoId) {
    _cursoSeleccionadoId = cursoId;
    notifyListeners();
  }

  /// Navega a la pestaña de Aula Web precargando el recurso seleccionado.
  void abrirEnAulaWeb({required String url, required String titulo}) {
    _urlAulaWebActiva = url;
    _tituloAulaWebActivo = titulo;
    _seccionActiva = 3;
    notifyListeners();
  }

  /// Extrae en tiempo real los cursos, tareas y apuntes desde Moodle usando
  /// `MoodleScraperService`, los guarda en SQLite y recarga las listas de la UI.
  Future<ResultadoSincronizacionUI> sincronizarConEducamos() async {
    if (_sincronizando) {
      return const ResultadoSincronizacionUI(
        exito: false,
        mensaje: 'Ya hay una sincronización en curso...',
      );
    }

    if (!_sessionService.isConnected) {
      return const ResultadoSincronizacionUI(
        exito: false,
        requiereLogin: true,
        mensaje:
            'Inicia sesión primero en "Aula Web" para sincronizar tus cursos reales.',
      );
    }

    _sincronizando = true;
    notifyListeners();

    try {
      final resultado = await _scraperService.sincronizarTodo();

      // Recargar desde SQLite para verificar persistencia (con respaldo en memoria)
      var cursosFinales = await _databaseService.obtenerCursos();
      var tareasFinales = await _databaseService.obtenerTareas();
      var apuntesFinales = await _databaseService.obtenerApuntes();

      if (cursosFinales.isEmpty && resultado.cursos.isNotEmpty) {
        cursosFinales = resultado.cursos;
        tareasFinales = resultado.tareas;
        apuntesFinales = resultado.apuntes;
      }

      _aplicarDatosSincronizados(
        cursos: cursosFinales,
        tareas: tareasFinales,
        apuntes: apuntesFinales,
        etiquetaEstado: 'Sincronizado ahora',
      );

      debugPrint(
        '[EduAICLM][Sincronizar] Guardados en SQLite -> '
        'Cursos: ${cursosFinales.length}, '
        'Tareas: ${tareasFinales.length}, '
        'Apuntes: ${apuntesFinales.length}',
      );

      _sincronizando = false;
      notifyListeners();

      return ResultadoSincronizacionUI(
        exito: true,
        mensaje:
            'Sincronizados ${cursosFinales.length} cursos, '
            '${tareasFinales.length} tareas y ${apuntesFinales.length} apuntes.',
      );
    } on MoodleSessionRequiredException catch (e) {
      _sincronizando = false;
      notifyListeners();
      return ResultadoSincronizacionUI(
        exito: false,
        requiereLogin: true,
        mensaje: e.message,
      );
    } catch (e) {
      debugPrint('[EduAICLM][Sincronizar] Error durante la sincronización: $e');
      _sincronizando = false;
      notifyListeners();
      return ResultadoSincronizacionUI(
        exito: false,
        mensaje: 'Error al sincronizar con el Aula Virtual: $e',
      );
    }
  }

  void _aplicarDatosSincronizados({
    required List<Curso> cursos,
    required List<Tarea> tareas,
    required List<Apunte> apuntes,
    required String etiquetaEstado,
  }) {
    _cursos = cursos;
    _tareas = tareas;
    _apuntes = apuntes;
    _usandoDatosReales = true;
    _ultimaSincronizacion = etiquetaEstado;

    if (_cursoSeleccionadoId != null &&
        !_cursos.any((c) => c.id == _cursoSeleccionadoId)) {
      _cursoSeleccionadoId = null;
    }

    final pendientes = _tareas.where((t) => !t.entregada).toList();
    final ahora = TimeOfDay.now();
    final horaActual =
        '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';

    _mensajes = [
      MensajeChat(
        id: 'ai_real_sync',
        esUsuario: false,
        hora: horaActual,
        texto:
            '¡Datos reales cargados desde tu Aula Virtual (${_cursos.length} asignaturas, ${_tareas.length} tareas y ${_apuntes.length} recursos)! '
            'Actualmente tienes ${pendientes.length} entregas pendientes:',
        tareasSugeridas: pendientes.take(4).toList(),
      ),
    ];

    notifyListeners();
  }

  /// Alterna el estado de entrega de una tarea, actualizando memoria y SQLite.
  Future<void> alternarEstadoEntrega(String tareaId) async {
    bool? nuevoEstadoGlobal;

    _tareas = _tareas.map((tarea) {
      if (tarea.id == tareaId) {
        final nuevoEstado = !tarea.entregada;
        nuevoEstadoGlobal = nuevoEstado;
        return tarea.copyWith(entregada: nuevoEstado);
      }
      return tarea;
    }).toList();

    if (nuevoEstadoGlobal != null) {
      await _databaseService.actualizarEstadoTarea(tareaId, nuevoEstadoGlobal!);
    }

    for (int i = 0; i < _mensajes.length; i++) {
      final msg = _mensajes[i];
      if (msg.tareasSugeridas.isNotEmpty) {
        final actualizadas = msg.tareasSugeridas.map((t) {
          return _tareas.firstWhere(
            (actual) => actual.id == t.id,
            orElse: () => t,
          );
        }).toList();
        _mensajes[i] = MensajeChat(
          id: msg.id,
          texto: msg.texto,
          esUsuario: msg.esUsuario,
          hora: msg.hora,
          tareasSugeridas: actualizadas,
        );
      }
    }
    notifyListeners();
  }

  /// Envía una consulta al Asistente IA y genera una respuesta contextual.
  Future<void> enviarMensajeIA(
    String textoUsuario, {
    bool cambiarAVistaIA = false,
  }) async {
    final limpio = textoUsuario.trim();
    if (limpio.isEmpty) return;

    if (cambiarAVistaIA) {
      _seccionActiva = 0;
    }

    final ahora = TimeOfDay.now();
    final horaActual =
        '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';

    _mensajes.add(
      MensajeChat(
        id: 'usr_${DateTime.now().microsecondsSinceEpoch}',
        texto: limpio,
        esUsuario: true,
        hora: horaActual,
      ),
    );
    notifyListeners();

    await Future<void>.delayed(const Duration(milliseconds: 350));

    final respuesta = _generarRespuestaContextual(limpio, horaActual);
    _mensajes.add(respuesta);
    notifyListeners();
  }

  MensajeChat _generarRespuestaContextual(String consulta, String hora) {
    final q = consulta.toLowerCase();
    final pendientes = _tareas.where((t) => !t.entregada).toList();
    final entregadas = _tareas.where((t) => t.entregada).toList();

    // Buscar si menciona alguna asignatura concreta por nombre o código
    for (final curso in _cursos) {
      if (q.contains(curso.codigo.toLowerCase()) ||
          q.contains(curso.nombre.toLowerCase())) {
        final tareasCurso =
            _tareas.where((t) => t.cursoId == curso.id).toList();
        final apuntesCurso =
            _apuntes.where((a) => a.cursoId == curso.id).toList();
        return MensajeChat(
          id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
          esUsuario: false,
          hora: hora,
          texto:
              'En "${curso.nombre}" (${curso.codigo}) tienes ${tareasCurso.where((t) => !t.entregada).length} tareas pendientes y ${apuntesCurso.length} apuntes/recursos disponibles:',
          tareasSugeridas: tareasCurso.take(4).toList(),
        );
      }
    }

    if (q.contains('asignatura') || q.contains('curso') || q.contains('módulo')) {
      final resumenCursos =
          _cursos.map((c) => '• ${c.codigo}: ${c.nombre}').join('\n');
      return MensajeChat(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        esUsuario: false,
        hora: hora,
        texto:
            'Tienes ${_cursos.length} asignaturas cargadas en la aplicación:\n$resumenCursos',
        tareasSugeridas: pendientes.take(3).toList(),
      );
    }

    if (q.contains('entregad') || q.contains('completad')) {
      return MensajeChat(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        esUsuario: false,
        hora: hora,
        texto:
            'Tienes ${entregadas.length} tareas marcadas como entregadas/completadas en tu Aula Virtual:',
        tareasSugeridas: entregadas.take(4).toList(),
      );
    }

    if (q.contains('apunte') || q.contains('recurso') || q.contains('resumen')) {
      if (_apuntes.isEmpty) {
        return MensajeChat(
          id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
          esUsuario: false,
          hora: hora,
          texto: 'Todavía no hay apuntes cargados. Pulsa "Sincronizar" tras iniciar sesión.',
        );
      }
      final muestra = _apuntes
          .take(5)
          .map((a) => '• [${a.asignaturaCodigo}] ${a.titulo} (${a.formato})')
          .join('\n');
      return MensajeChat(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        esUsuario: false,
        hora: hora,
        texto:
            'Dispone de ${_apuntes.length} apuntes y recursos sincronizados. Algunos destacados:\n$muestra',
        tareasSugeridas: pendientes.take(2).toList(),
      );
    }

    if (q.contains('planifica') || q.contains('estudio') || q.contains('hoy')) {
      return MensajeChat(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        esUsuario: false,
        hora: hora,
        texto:
            'Plan recomendado sobre tus ${_cursos.length} asignaturas:\n'
            '1. Revisa y prioriza las ${pendientes.length} tareas pendientes de entrega.\n'
            '2. Consulta los últimos recursos subidos (${_apuntes.length} disponibles en total).\n'
            'Aquí tienes tus próximas entregas:',
        tareasSugeridas: pendientes.take(3).toList(),
      );
    }

    return MensajeChat(
      id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
      esUsuario: false,
      hora: hora,
      texto:
          'Tienes ${pendientes.length} entregas pendientes de un total de ${_tareas.length} tareas sincronizadas. Puedes abrir cualquiera directamente:',
      tareasSugeridas: pendientes.take(4).toList(),
    );
  }

  void _inicializarDatosMock() {
    _cursos = const [
      Curso(
        id: 'c_pmdm',
        codigo: 'PMDM',
        nombre: 'Prog. Multimedia y Dispositivos Móviles',
        profesor: 'Elena Martínez',
        aula: 'Aula B-204 · 2º DAM',
        icono: Icons.phone_iphone_rounded,
        progreso: 0.78,
        urlAulaVirtual:
            'https://aulasciclos2627.castillalamancha.es/course/view.php?id=2041',
      ),
      Curso(
        id: 'c_ad',
        codigo: 'AD',
        nombre: 'Acceso a Datos',
        profesor: 'Javier Morales',
        aula: 'Lab Datos · 2º DAM',
        icono: Icons.storage_rounded,
        progreso: 0.65,
        urlAulaVirtual:
            'https://aulasciclos2627.castillalamancha.es/course/view.php?id=2042',
      ),
      Curso(
        id: 'c_psp',
        codigo: 'PSP',
        nombre: 'Prog. de Servicios y Procesos',
        profesor: 'Carlos Ortega',
        aula: 'Lab Redes · 2º DAM',
        icono: Icons.hub_outlined,
        progreso: 0.72,
        urlAulaVirtual:
            'https://aulasciclos2627.castillalamancha.es/course/view.php?id=2043',
      ),
      Curso(
        id: 'c_di',
        codigo: 'DI',
        nombre: 'Desarrollo de Interfaces',
        profesor: 'Lucía Navarro',
        aula: 'Aula UX-102 · 2º DAM',
        icono: Icons.layers_outlined,
        progreso: 0.84,
        urlAulaVirtual:
            'https://aulasciclos2627.castillalamancha.es/course/view.php?id=2044',
      ),
      Curso(
        id: 'c_sge',
        codigo: 'SGE',
        nombre: 'Sistemas de Gestión Empresarial',
        profesor: 'Miguel Ángel Ruiz',
        aula: 'Aula ERP-105 · 2º DAM',
        icono: Icons.account_tree_outlined,
        progreso: 0.90,
        urlAulaVirtual:
            'https://aulasciclos2627.castillalamancha.es/course/view.php?id=2045',
      ),
    ];

    _tareas = const [
      Tarea(
        id: 't_01',
        cursoId: 'c_pmdm',
        asignaturaCodigo: 'PMDM',
        asignaturaNombre: 'Prog. Multimedia y Dispositivos Móviles',
        titulo: 'Práctica 4: App Aula Virtual en Flutter (Clean UI)',
        descripcion:
            'Desarrollar una aplicación móvil en Flutter con arquitectura limpia (theme, models, services, screens, widgets), sistema Dark UI con degradado azul-cian y asistente IA integrado.',
        fechaLimiteTexto: '14 Dic · 23:59',
        entregada: false,
        formatoEntrega: 'Enlace GitHub + APK / ZIP',
        urlEntrega:
            'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=88101',
        icono: Icons.flutter_dash_outlined,
      ),
      Tarea(
        id: 't_02',
        cursoId: 'c_ad',
        asignaturaCodigo: 'AD',
        asignaturaNombre: 'Acceso a Datos',
        titulo: 'API REST con Spring Boot, JPA y PostgreSQL',
        descripcion:
            'Implementar controladores RESTful con paginación, DTOs inmutables, validación Bean Validation y manejo global de excepciones para el microservicio académico.',
        fechaLimiteTexto: '16 Dic · 23:59',
        entregada: false,
        formatoEntrega: 'Repositorio Git + Colección Postman',
        urlEntrega:
            'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=88102',
        icono: Icons.api_rounded,
      ),
      Tarea(
        id: 't_03',
        cursoId: 'c_psp',
        asignaturaCodigo: 'PSP',
        asignaturaNombre: 'Prog. de Servicios y Procesos',
        titulo: 'Servidor Multihilo con Sockets TLS y Pool',
        descripcion:
            'Construir un servidor concurrente en Java utilizando ExecutorService, canales cifrados TLS 1.3 y sincronización sin bloqueos activos para mensajería en tiempo real.',
        fechaLimiteTexto: '18 Dic · 22:00',
        entregada: false,
        formatoEntrega: 'Proyecto Maven (.zip) + Memoria PDF',
        urlEntrega:
            'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=88103',
        icono: Icons.security_rounded,
      ),
      Tarea(
        id: 't_04',
        cursoId: 'c_di',
        asignaturaCodigo: 'DI',
        asignaturaNombre: 'Desarrollo de Interfaces',
        titulo: 'Sistema de Diseño Dark UI & Auditoría WCAG AA',
        descripcion:
            'Documentar tokens de color, radios geométricos, contraste tipográfico AA/AAA y pruebas automatizadas de widgets sobre componentes reutilizables.',
        fechaLimiteTexto: '20 Dic · 23:59',
        entregada: false,
        formatoEntrega: 'Figma Link + Suite Widget Tests',
        urlEntrega:
            'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=88104',
        icono: Icons.palette_outlined,
      ),
      Tarea(
        id: 't_05',
        cursoId: 'c_sge',
        asignaturaCodigo: 'SGE',
        asignaturaNombre: 'Sistemas de Gestión Empresarial',
        titulo: 'Módulo Personalizado Odoo 17 en Python ORM',
        descripcion:
            'Creación de modelos heredados, vistas XML Kanban/Tree y reglas de seguridad ir.model.access para gestión de matrículas de FP.',
        fechaLimiteTexto: 'Entregada · 9.5',
        entregada: true,
        calificacion: 9.5,
        formatoEntrega: 'Addon Odoo (.zip)',
        urlEntrega:
            'https://aulasciclos2627.castillalamancha.es/mod/assign/view.php?id=88089',
        icono: Icons.extension_outlined,
      ),
    ];

    _apuntes = const [
      Apunte(
        id: 'a_01',
        cursoId: 'c_pmdm',
        asignaturaCodigo: 'PMDM',
        asignaturaNombre: 'Prog. Multimedia y Dispositivos Móviles',
        titulo: 'UT4 · Arquitectura Limpia y Gestión de Estado en Flutter',
        unidad: 'Unidad 4',
        formato: 'PDF',
        tamano: '4.2 MB',
        fechaPublicacion: '11 Dic',
        resumen:
            'Guía práctica para estructurar proyectos Flutter desacoplando tema visual, modelos inmutables, capa de servicios reactivos y pantallas modulares.',
        puntosClave: [
          'Separación estricta entre UI declarativa (screens/widgets) y lógica en services.',
          'Uso de ThemeData y tokens centralizados para mantener consistencia Dark UI.',
        ],
        url:
            'https://aulasciclos2627.castillalamancha.es/mod/resource/view.php?id=71001',
        icono: Icons.menu_book_rounded,
      ),
      Apunte(
        id: 'a_02',
        cursoId: 'c_ad',
        asignaturaCodigo: 'AD',
        asignaturaNombre: 'Acceso a Datos',
        titulo: 'UT3 · Mapeo Objeto-Relacional con Hibernate y Spring Data JPA',
        unidad: 'Unidad 3',
        formato: 'PDF',
        tamano: '3.8 MB',
        fechaPublicacion: '09 Dic',
        resumen:
            'Estrategias de carga Lazy/Eager, prevención del problema N+1 mediante EntityGraph y transacciones declarativas @Transactional.',
        puntosClave: [
          'Evitar FetchType.EAGER en relaciones @OneToMany de alta cardinalidad.',
          'Proyecciones con DTOs en consultas JPQL para reducir consumo de memoria.',
        ],
        url:
            'https://aulasciclos2627.castillalamancha.es/mod/resource/view.php?id=71002',
        icono: Icons.schema_outlined,
      ),
    ];

    _mensajes = [
      MensajeChat(
        id: 'ai_welcome',
        esUsuario: false,
        hora: '18:00',
        texto:
            '¡Hola! Inicia sesión en la pestaña "Aula Web" y pulsa "Sincronizar" para cargar tus asignaturas, apuntes y tareas reales desde el Aula Virtual en SQLite. Mientras tanto, aquí tienes una vista previa:',
        tareasSugeridas: _tareas.where((t) => !t.entregada).take(3).toList(),
      ),
    ];
  }
}
