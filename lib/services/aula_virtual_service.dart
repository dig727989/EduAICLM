import 'package:flutter/material.dart';
import '../models/apunte.dart';
import '../models/curso.dart';
import '../models/mensaje_chat.dart';
import '../models/tarea.dart';

/// Servicio central de datos y lógica de negocio del Aula Virtual (Mock realista 2º DAM).
class AulaVirtualService extends ChangeNotifier {
  int _seccionActiva = 0; // 0: IA, 1: Asignaturas, 2: Tareas y Apuntes, 3: Aula Web
  String _busqueda = '';
  String? _cursoSeleccionadoId;
  bool _sincronizando = false;
  String _ultimaSincronizacion = 'Hace 4 min';
  String _urlAulaWebActiva = 'https://aulavirtual.educamosclm.es/my/';
  String _tituloAulaWebActivo = 'Portal Principal · EducamosCLM';

  late final List<Curso> _cursos;
  late List<Tarea> _tareas;
  late final List<Apunte> _apuntes;
  late final List<MensajeChat> _mensajes;

  static const List<String> sugerenciasRapidasIA = [
    '¿Qué entregas tengo esta semana?',
    'Tareas pendientes de PMDM y AD',
    'Planificar estudio de hoy',
    'Resumen de apuntes de Flutter',
    '¿Qué tareas ya he entregado?',
  ];

  AulaVirtualService() {
    _inicializarDatosMock();
  }

  // Getters de estado general
  int get seccionActiva => _seccionActiva;
  String get busqueda => _busqueda;
  String? get cursoSeleccionadoId => _cursoSeleccionadoId;
  bool get sincronizando => _sincronizando;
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
          a.unidad.toLowerCase().contains(q);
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

  /// Simula una sincronización con el servidor Moodle de EducamosCLM.
  Future<void> sincronizarConEducamos() async {
    if (_sincronizando) return;
    _sincronizando = true;
    notifyListeners();

    await Future<void>.delayed(const Duration(milliseconds: 900));

    _sincronizando = false;
    _ultimaSincronizacion = 'Justo ahora';
    notifyListeners();
  }

  /// Alterna el estado de entrega de una tarea y actualiza las tarjetas del chat.
  void alternarEstadoEntrega(String tareaId) {
    _tareas = _tareas.map((tarea) {
      if (tarea.id == tareaId) {
        final nuevoEstado = !tarea.entregada;
        return tarea.copyWith(
          entregada: nuevoEstado,
          fechaLimiteTexto: nuevoEstado ? 'Entregada hoy' : '15 Dic · 23:59',
        );
      }
      return tarea;
    }).toList();

    // Actualizar referencias en los mensajes del chat para reflejar el estado en vivo
    for (int i = 0; i < _mensajes.length; i++) {
      final msg = _mensajes[i];
      if (msg.tareasSugeridas.isNotEmpty) {
        final actualizadas = msg.tareasSugeridas.map((t) {
          return _tareas.firstWhere((actual) => actual.id == t.id, orElse: () => t);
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

  /// Envía una consulta al Asistente IA y genera una respuesta contextual con tarjetas de tareas.
  Future<void> enviarMensajeIA(String textoUsuario, {bool cambiarAVistaIA = false}) async {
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

    await Future<void>.delayed(const Duration(milliseconds: 450));

    final respuesta = _generarRespuestaContextual(limpio, horaActual);
    _mensajes.add(respuesta);
    notifyListeners();
  }

  MensajeChat _generarRespuestaContextual(String consulta, String hora) {
    final q = consulta.toLowerCase();
    final pendientes = _tareas.where((t) => !t.entregada).toList();
    final entregadas = _tareas.where((t) => t.entregada).toList();

    if (q.contains('pmdm') || q.contains('flutter') || q.contains('móvil')) {
      final tareasPmdm = _tareas
          .where((t) => t.asignaturaCodigo == 'PMDM' || (q.contains('ad') && t.asignaturaCodigo == 'AD'))
          .where((t) => !t.entregada)
          .toList();
      return MensajeChat(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        esUsuario: false,
        hora: hora,
        texto:
            'He revisado tus módulos de desarrollo. En PMDM recuerda aplicar separación en capas (theme, models, services, screens, widgets) antes de subir el repositorio. Aquí tienes las entregas activas relacionadas:',
        tareasSugeridas: tareasPmdm.isNotEmpty ? tareasPmdm : pendientes.take(2).toList(),
      );
    }

    if (q.contains('entregad') || q.contains('completad') || q.contains('nota')) {
      return MensajeChat(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        esUsuario: false,
        hora: hora,
        texto:
            'Actualmente llevas ${entregadas.length} prácticas entregadas y calificadas en EducamosCLM con una media de 9.25. Puedes revisar sus detalles o volver a abrirlas:',
        tareasSugeridas: entregadas,
      );
    }

    if (q.contains('planifica') || q.contains('estudio') || q.contains('hoy')) {
      return MensajeChat(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        esUsuario: false,
        hora: hora,
        texto:
            'Plan recomendado para hoy (bloque de 2h 30m):\n'
            '1. Prioridad alta (60 min): cerrar la UI en Flutter de PMDM, que vence primero.\n'
            '2. Prioridad media (50 min): probar los endpoints JWT con Postman para Acceso a Datos.\n'
            '3. Repaso (40 min): revisar los apuntes de Sockets TCP en PSP.',
        tareasSugeridas: pendientes.take(3).toList(),
      );
    }

    if (q.contains('apunte') || q.contains('resumen')) {
      final apunteDestacado = _apuntes.first;
      return MensajeChat(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        esUsuario: false,
        hora: hora,
        texto:
            'Resumen rápido de "${apunteDestacado.titulo}" (${apunteDestacado.asignaturaCodigo}):\n'
            '• ${apunteDestacado.puntosClave.join('\n• ')}\n\n'
            'Te dejo debajo la práctica asociada donde debes aplicar estos conceptos:',
        tareasSugeridas: pendientes.where((t) => t.asignaturaCodigo == 'PMDM').toList(),
      );
    }

    return MensajeChat(
      id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
      esUsuario: false,
      hora: hora,
      texto:
          'Tienes ${pendientes.length} entregas pendientes sincronizadas con EducamosCLM para esta semana. Te recomiendo empezar por las de fecha límite más próxima:',
      tareasSugeridas: pendientes.take(3).toList(),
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
        urlAulaVirtual: 'https://aulavirtual.educamosclm.es/course/view.php?id=2041',
      ),
      Curso(
        id: 'c_ad',
        codigo: 'AD',
        nombre: 'Acceso a Datos',
        profesor: 'Javier Morales',
        aula: 'Lab Datos · 2º DAM',
        icono: Icons.storage_rounded,
        progreso: 0.65,
        urlAulaVirtual: 'https://aulavirtual.educamosclm.es/course/view.php?id=2042',
      ),
      Curso(
        id: 'c_psp',
        codigo: 'PSP',
        nombre: 'Prog. de Servicios y Procesos',
        profesor: 'Carlos Ortega',
        aula: 'Lab Redes · 2º DAM',
        icono: Icons.hub_outlined,
        progreso: 0.72,
        urlAulaVirtual: 'https://aulavirtual.educamosclm.es/course/view.php?id=2043',
      ),
      Curso(
        id: 'c_di',
        codigo: 'DI',
        nombre: 'Desarrollo de Interfaces',
        profesor: 'Lucía Navarro',
        aula: 'Aula UX-102 · 2º DAM',
        icono: Icons.layers_outlined,
        progreso: 0.84,
        urlAulaVirtual: 'https://aulavirtual.educamosclm.es/course/view.php?id=2044',
      ),
      Curso(
        id: 'c_sge',
        codigo: 'SGE',
        nombre: 'Sistemas de Gestión Empresarial',
        profesor: 'Miguel Ángel Ruiz',
        aula: 'Aula ERP-105 · 2º DAM',
        icono: Icons.account_tree_outlined,
        progreso: 0.90,
        urlAulaVirtual: 'https://aulavirtual.educamosclm.es/course/view.php?id=2045',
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
        urlEntrega: 'https://aulavirtual.educamosclm.es/mod/assign/view.php?id=88101',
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
        urlEntrega: 'https://aulavirtual.educamosclm.es/mod/assign/view.php?id=88102',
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
        urlEntrega: 'https://aulavirtual.educamosclm.es/mod/assign/view.php?id=88103',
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
        urlEntrega: 'https://aulavirtual.educamosclm.es/mod/assign/view.php?id=88104',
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
        urlEntrega: 'https://aulavirtual.educamosclm.es/mod/assign/view.php?id=88089',
        icono: Icons.extension_outlined,
      ),
      Tarea(
        id: 't_06',
        cursoId: 'c_pmdm',
        asignaturaCodigo: 'PMDM',
        asignaturaNombre: 'Prog. Multimedia y Dispositivos Móviles',
        titulo: 'Laboratorio 3: Persistencia Local SQLite & Drift',
        descripcion:
            'Implementación de caché offline-first con migraciones versionadas y sincronización diferencial al recuperar conectividad.',
        fechaLimiteTexto: 'Entregada · 9.0',
        entregada: true,
        calificacion: 9.0,
        formatoEntrega: 'Repositorio GitHub',
        urlEntrega: 'https://aulavirtual.educamosclm.es/mod/assign/view.php?id=88072',
        icono: Icons.sd_storage_outlined,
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
        formato: 'PDF + Código',
        tamano: '4.2 MB',
        fechaPublicacion: '11 Dic',
        resumen:
            'Guía práctica para estructurar proyectos Flutter desacoplando tema visual, modelos inmutables, capa de servicios reactivos y pantallas modulares.',
        puntosClave: [
          'Separación estricta entre UI declarativa (screens/widgets) y lógica en services.',
          'Uso de ThemeData y tokens centralizados para mantener consistencia Dark UI.',
          'Optimización del árbol de elementos con constructores const y ListenableBuilder.',
        ],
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
          'Control de concurrencia optimista mediante la anotación @Version.',
        ],
        icono: Icons.schema_outlined,
      ),
      Apunte(
        id: 'a_03',
        cursoId: 'c_psp',
        asignaturaCodigo: 'PSP',
        asignaturaNombre: 'Prog. de Servicios y Procesos',
        titulo: 'UT3 · Programación Distribuida: Sockets TCP/UDP y TLS 1.3',
        unidad: 'Unidad 3',
        formato: 'Markdown / Repo',
        tamano: '1.9 MB',
        fechaPublicacion: '07 Dic',
        resumen:
            'Patrones cliente-servidor concurrentes, serialización JSON sobre sockets y configuración de KeyStore/TrustStore en la JVM.',
        puntosClave: [
          'Diferencias operativas entre ServerSocket bloqueante y canales NIO.',
          'Dimensionamiento de ThreadPoolExecutor según carga I/O vs CPU.',
          'Handshake TLS y validación de certificados X.509autofirmados en laboratorio.',
        ],
        icono: Icons.lan_outlined,
      ),
      Apunte(
        id: 'a_04',
        cursoId: 'c_di',
        asignaturaCodigo: 'DI',
        asignaturaNombre: 'Desarrollo de Interfaces',
        titulo: 'UT4 · Psicología del Color en Interfaces Oscuras y Accesibilidad',
        unidad: 'Unidad 4',
        formato: 'Slides PDF',
        tamano: '6.1 MB',
        fechaPublicacion: '05 Dic',
        resumen:
            'Jerarquía por elevación lumínica (#0D0F12 -> #12151A -> #1E222B), micro-interacciones y contraste accesible con acentos neón.',
        puntosClave: [
          'Las superficies más cercanas al usuario deben ser ligeramente más claras en Dark Mode.',
          'Reservar el acento neón (#3EE08F) exclusivamente para CTAs primarios e indicadores.',
          'Mantener un ratio mínimo 4.5:1 entre texto secundario y fondo.',
        ],
        icono: Icons.auto_awesome_mosaic_outlined,
      ),
      Apunte(
        id: 'a_05',
        cursoId: 'c_sge',
        asignaturaCodigo: 'SGE',
        asignaturaNombre: 'Sistemas de Gestión Empresarial',
        titulo: 'UT2 · Arquitectura MVC y ORM de Odoo 17 con Docker Compose',
        unidad: 'Unidad 2',
        formato: 'Guía Laboratorio',
        tamano: '2.7 MB',
        fechaPublicacion: '02 Dic',
        resumen:
            'Despliegue reproducible de contenedores Odoo + PostgreSQL 16 y ciclo de desarrollo de módulos empresariales.',
        puntosClave: [
          'Estructura canónica de __manifest__.py, models/, views/ y security/.',
          'Campos computados con @api.depends y restricciones @api.constrains.',
          'Depuración en caliente con --dev=xml,reload en entorno Docker.',
        ],
        icono: Icons.terminal_rounded,
      ),
    ];

    _mensajes = [
      MensajeChat(
        id: 'ai_welcome',
        esUsuario: false,
        hora: '16:15',
        texto:
            '¡Hola! Tu sesión con EducamosCLM está sincronizada. He detectado 4 entregas pendientes en 2º DAM para los próximos días. Estas son las más prioritarias por fecha de cierre:',
        tareasSugeridas: _tareas.where((t) => !t.entregada).take(3).toList(),
      ),
    ];
  }
}
