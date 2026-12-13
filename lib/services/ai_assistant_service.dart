import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../models/apunte.dart';
import '../models/curso.dart';
import '../models/mensaje_chat.dart';
import '../models/tarea.dart';
import 'database_service.dart';

/// Respuesta procesada del Asistente IA lista para mostrarse en el chat.
class AiAssistantResponse {
  final String mensaje;
  final List<ItemRelacionadoIA> tareasRelacionadas;
  final bool esError;

  const AiAssistantResponse({
    required this.mensaje,
    this.tareasRelacionadas = const [],
    this.esError = false,
  });
}

/// Servicio que conecta el Asistente IA con la API REST de Google Gemini
/// inyectando el contexto real almacenado en SQLite (`DatabaseService`).
class AiAssistantService {
  static const String geminiEndpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent';

  /// Lectura exclusiva por variable de compilación (--dart-define=GEMINI_API_KEY=...).
  static const String _envApiKey = String.fromEnvironment('GEMINI_API_KEY');

  static const String _systemInstructionText = '''
Eres EduAI, el asistente académico inteligente integrado en la app móvil de un alumno de Formación Profesional en Castilla-La Mancha (aulasciclos2627.castillalamancha.es).
Tu objetivo es responder preguntas en lenguaje natural en español usando ÚNICAMENTE los datos reales de asignaturas, tareas y apuntes que recibes desde SQLite junto con la fecha y hora actual del dispositivo.

REGLAS OBLIGATORIAS:
1. Responde SIEMPRE y EXCLUSIVAMENTE con un objeto JSON válido que cumpla este esquema exacto:
{
  "mensaje": "Texto claro, directo y natural respondiendo al alumno en español",
  "tareas_relacionadas": [
    {
      "asignatura": "Nombre de la asignatura",
      "titulo": "Título de la tarea o apunte",
      "fecha_limite": "Fecha legible o 'Sin fecha'",
      "url": "URL exacta del recurso en aulasciclos2627.castillalamancha.es"
    }
  ]
}
2. No inventes tareas, apuntes ni URLs que no aparezcan en el JSON de contexto. Copia siempre el valor exacto del campo "url".
3. Si incluyes un apunte o recurso que no tiene fecha de entrega, pon "Sin fecha" en "fecha_limite".
4. Si las listas de datos reales en SQLite están vacías, indícale amablemente al alumno que primero inicie sesión en la pestaña "Aula Web" y pulse el botón "Sincronizar" para descargar sus asignaturas, tareas y apuntes reales, devolviendo "tareas_relacionadas": [].
5. Si la pregunta no requiere adjuntar ninguna tarjeta concreta, devuelve "tareas_relacionadas": [].
''';

  final DatabaseService _databaseService;
  final http.Client _httpClient;
  final String? _apiKeyOverride;

  AiAssistantService({
    DatabaseService? databaseService,
    http.Client? httpClient,
    @visibleForTesting String? apiKeyOverride,
  })  : _databaseService = databaseService ?? DatabaseService.instance,
        _httpClient = httpClient ?? http.Client(),
        _apiKeyOverride = apiKeyOverride;

  String get _resolvedApiKey {
    if (_apiKeyOverride != null) {
      return _apiKeyOverride.trim();
    }
    final rawKey =
        (dotenv.isInitialized ? dotenv.env['GEMINI_API_KEY'] : null) ??
            _envApiKey;
    return rawKey.trim();
  }

  bool get tieneApiKey => _resolvedApiKey.isNotEmpty;

  /// Lee el contexto actualizado de SQLite y envía la pregunta a Gemini.
  /// Si `modoPresentacion` está activo y falla Internet, responde al instante
  /// usando directamente los datos reales cacheados en SQLite.
  Future<AiAssistantResponse> consultar(
    String preguntaAlumno, {
    bool modoPresentacion = false,
    List<Curso> fallbackCursos = const [],
    List<Tarea> fallbackTareas = const [],
    List<Apunte> fallbackApuntes = const [],
  }) async {
    // 1. Leer siempre desde SQLite primero
    var cursos = await _databaseService.obtenerCursos();
    var tareas = await _databaseService.obtenerTareas();
    var apuntes = await _databaseService.obtenerApuntes();

    if (modoPresentacion && cursos.isEmpty && fallbackCursos.isNotEmpty) {
      cursos = fallbackCursos;
      tareas = fallbackTareas;
      apuntes = fallbackApuntes;
    }

    final apiKey = _resolvedApiKey;
    if (apiKey.isEmpty) {
      if (modoPresentacion && (cursos.isNotEmpty || tareas.isNotEmpty)) {
        return _respuestaLocalModoPresentacion(
          preguntaAlumno: preguntaAlumno,
          cursos: cursos,
          tareas: tareas,
          apuntes: apuntes,
        );
      }
      debugPrint(
        '[EduAICLM][AiAssistantService] Aviso: GEMINI_API_KEY está vacía en .env / entorno.',
      );
      return const AiAssistantResponse(
        mensaje:
            'No se ha detectado ninguna clave de API para Gemini (`GEMINI_API_KEY`). '
            'Añádela en el archivo `.env` para activar el asistente en tiempo real.',
        esError: true,
      );
    }

    try {
      final ahora = DateTime.now();
      final contextoCompacto = buildCompactContextJson(
        ahora: ahora,
        cursos: cursos,
        tareas: tareas,
        apuntes: apuntes,
      );

      final promptUsuario =
          'Contexto:$contextoCompacto Pregunta:${preguntaAlumno.replaceAll(RegExp(r'\s+'), ' ').trim()}';

      final body = jsonEncode({
        'systemInstruction': {
          'parts': [
            {'text': _systemInstructionText},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': promptUsuario},
            ],
          },
        ],
        'generationConfig': {
          'responseMimeType': 'application/json',
          'temperature': 0.2,
        },
      });

      final response = await _httpClient
          .post(
            Uri.parse(geminiEndpoint),
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: body,
          )
          .timeout(const Duration(seconds: 30));

      final decodedBody =
          utf8.decode(response.bodyBytes, allowMalformed: true);

      if (response.statusCode != 200) {
        final detalleApi = _extraerMensajeErrorApi(decodedBody);
        debugPrint(
          '[EduAICLM][AiAssistantService] Error HTTP ${response.statusCode}: '
          '$detalleApi | Body: $decodedBody',
        );
        return AiAssistantResponse(
          mensaje:
              'No se pudo obtener respuesta de Gemini (HTTP ${response.statusCode}): $detalleApi',
          esError: true,
        );
      }

      return parseGeminiRestResponse(decodedBody);
    } on TimeoutException catch (e) {
      debugPrint(
        '[EduAICLM][AiAssistantService] Tiempo de espera agotado al llamar a Gemini: $e',
      );
      if (modoPresentacion && (cursos.isNotEmpty || tareas.isNotEmpty)) {
        return _respuestaLocalModoPresentacion(
          preguntaAlumno: preguntaAlumno,
          cursos: cursos,
          tareas: tareas,
          apuntes: apuntes,
        );
      }
      return const AiAssistantResponse(
        mensaje:
            'La consulta a Gemini superó el tiempo de espera. Comprueba tu conexión a Internet e inténtalo de nuevo.',
        esError: true,
      );
    } catch (e) {
      debugPrint('[EduAICLM][AiAssistantService] Error de red o ejecución: $e');
      if (modoPresentacion && (cursos.isNotEmpty || tareas.isNotEmpty)) {
        return _respuestaLocalModoPresentacion(
          preguntaAlumno: preguntaAlumno,
          cursos: cursos,
          tareas: tareas,
          apuntes: apuntes,
        );
      }
      return AiAssistantResponse(
        mensaje:
            'Error de conexión al consultar al Asistente IA. Verifica tu red e inténtalo de nuevo ($e).',
        esError: true,
      );
    }
  }

  /// Respuesta instantánea de respaldo sobre la caché local SQLite cuando
  /// el Modo Presentación está activo y no hay conectividad exterior.
  static AiAssistantResponse _respuestaLocalModoPresentacion({
    required String preguntaAlumno,
    required List<Curso> cursos,
    required List<Tarea> tareas,
    required List<Apunte> apuntes,
  }) {
    final q = preguntaAlumno.toLowerCase();
    final pendientes = tareas.where((t) => !t.entregada).toList();

    if (q.contains('apunte') || q.contains('recurso') || q.contains('pdf')) {
      final items = apuntes
          .take(4)
          .map(
            (a) => ItemRelacionadoIA(
              asignatura: a.asignaturaNombre,
              titulo: a.titulo,
              fechaLimite: 'Sin fecha',
              url: a.url,
              bloque: a.unidad,
            ),
          )
          .toList();
      return AiAssistantResponse(
        mensaje:
            'Modo Presentación (caché SQLite): tienes ${apuntes.length} apuntes y recursos guardados localmente en tus ${cursos.length} asignaturas.',
        tareasRelacionadas: items,
      );
    }

    return AiAssistantResponse(
      mensaje:
          'Modo Presentación (caché SQLite): tienes ${pendientes.length} entregas pendientes registradas localmente en tus ${cursos.length} asignaturas. Aquí tienes las principales:',
      tareasRelacionadas:
          pendientes.take(4).map(ItemRelacionadoIA.fromTarea).toList(),
    );
  }

  /// Construye un JSON minificado de una sola línea, sin saltos de línea ni
  /// campos nulos o vacíos, para minimizar tokens y latencia en Gemini.
  @visibleForTesting
  static String buildCompactContextJson({
    required DateTime ahora,
    required List<Curso> cursos,
    required List<Tarea> tareas,
    required List<Apunte> apuntes,
  }) {
    String cleanStr(String? s) =>
        (s ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();

    Map<String, dynamic> compactMap(Map<String, dynamic> source) {
      final out = <String, dynamic>{};
      source.forEach((key, value) {
        if (value == null) return;
        if (value is String) {
          final limpio = cleanStr(value);
          if (limpio.isNotEmpty) out[key] = limpio;
        } else if (value is List) {
          if (value.isNotEmpty) out[key] = value;
        } else {
          out[key] = value;
        }
      });
      return out;
    }

    final payload = compactMap({
      'ahora': ahora.toIso8601String(),
      'asignaturas': cursos
          .map(
            (c) => compactMap({
              'id': c.id,
              'nombre': c.nombre,
              'url': c.urlAulaVirtual,
            }),
          )
          .where((m) => m.isNotEmpty)
          .toList(),
      'tareas': tareas
          .map(
            (t) => compactMap({
              'titulo': t.titulo,
              'asignatura': t.asignaturaNombre,
              'bloque': t.bloque,
              'fecha_limite':
                  t.fechaLimiteTexto == 'Sin fecha' ? '' : t.fechaLimiteTexto,
              'estado': t.estado,
              'url': t.urlEntrega,
            }),
          )
          .where((m) => m.isNotEmpty)
          .toList(),
      'apuntes': apuntes
          .map(
            (a) => compactMap({
              'titulo': a.titulo,
              'asignatura': a.asignaturaNombre,
              'bloque': a.unidad,
              'tipo': a.tipoRecurso,
              'url': a.url,
            }),
          )
          .where((m) => m.isNotEmpty)
          .toList(),
    });

    return jsonEncode(payload);
  }

  /// Decodifica la respuesta REST de `generateContent` y valida el esquema JSON exigido.
  static AiAssistantResponse parseGeminiRestResponse(String rawHttpBody) {
    try {
      final root = jsonDecode(rawHttpBody);
      if (root is! Map<String, dynamic>) {
        throw const FormatException('La respuesta raíz de Gemini no es un objeto JSON.');
      }

      final candidates = root['candidates'];
      if (candidates is! List || candidates.isEmpty) {
        throw const FormatException('Gemini no devolvió ningún candidato de respuesta.');
      }

      final content = (candidates.first as Map<String, dynamic>)['content'];
      final parts = (content as Map<String, dynamic>?)?['parts'];
      if (parts is! List || parts.isEmpty) {
        throw const FormatException('El candidato de Gemini no contiene bloques de texto.');
      }

      var rawModelJson =
          ((parts.first as Map<String, dynamic>)['text'] ?? '').toString().trim();
      if (rawModelJson.isEmpty) {
        throw const FormatException('El texto JSON devuelto por Gemini está vacío.');
      }

      // Limpiar posibles bloques markdown ```json ... ``` por seguridad
      if (rawModelJson.startsWith('```')) {
        rawModelJson = rawModelJson
            .replaceFirst(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '')
            .replaceFirst(RegExp(r'\s*```$'), '')
            .trim();
      }

      final structured = jsonDecode(rawModelJson);
      if (structured is! Map<String, dynamic>) {
        throw const FormatException('El contenido estructurado no es un objeto JSON.');
      }

      final mensaje = (structured['mensaje'] ?? '').toString().trim();
      if (mensaje.isEmpty) {
        throw const FormatException('Falta el campo obligatorio "mensaje" en el JSON.');
      }

      final listaRaw = structured['tareas_relacionadas'];
      final items = <ItemRelacionadoIA>[];
      if (listaRaw is List) {
        for (final elemento in listaRaw) {
          if (elemento is Map<String, dynamic>) {
            items.add(ItemRelacionadoIA.fromJson(elemento));
          }
        }
      }

      return AiAssistantResponse(
        mensaje: mensaje,
        tareasRelacionadas: items,
      );
    } on FormatException catch (e) {
      debugPrint(
        '[EduAICLM][AiAssistantService] JSON mal formateado recibido de Gemini: '
        '${e.message} | Raw: $rawHttpBody',
      );
      return AiAssistantResponse(
        mensaje:
            'La respuesta de la IA llegó con un formato JSON no válido (${e.message}). Intenta reformular tu pregunta.',
        esError: true,
      );
    } catch (e) {
      debugPrint(
        '[EduAICLM][AiAssistantService] Error interpretando respuesta de Gemini: '
        '$e | Raw: $rawHttpBody',
      );
      return AiAssistantResponse(
        mensaje:
            'Ocurrió un problema al procesar la respuesta del Asistente IA ($e).',
        esError: true,
      );
    }
  }

  static String _extraerMensajeErrorApi(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic> && error['message'] != null) {
          return error['message'].toString();
        }
      }
    } catch (_) {}
    return 'Error en la petición a la API de Gemini.';
  }
}
