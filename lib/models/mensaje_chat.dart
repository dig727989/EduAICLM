import 'package:flutter/material.dart';
import 'curso.dart';
import 'tarea.dart';

/// Elemento estructurado devuelto por Gemini dentro de `tareas_relacionadas`.
/// Puede representar tanto una tarea (`mod/assign`) como un apunte o curso.
class ItemRelacionadoIA {
  final String asignatura;
  final String titulo;
  final String fechaLimite;
  final String url;
  final String bloque;

  const ItemRelacionadoIA({
    required this.asignatura,
    required this.titulo,
    required this.fechaLimite,
    required this.url,
    this.bloque = '',
  });

  bool get esTareaEntrega {
    final lower = url.toLowerCase();
    return lower.contains('/mod/assign/') || lower.contains('/mod/quiz/');
  }

  String get codigoAsignatura => Curso.generarCodigo(asignatura);

  String get etiquetaBoton => esTareaEntrega ? 'Ir a entrega' : 'Abrir';

  IconData get icono {
    final lower = url.toLowerCase();
    if (lower.contains('/mod/quiz/')) return Icons.quiz_outlined;
    if (esTareaEntrega) return Icons.assignment_outlined;
    if (lower.contains('/mod/folder/')) return Icons.folder_open_rounded;
    if (lower.contains('/mod/url/')) return Icons.link_rounded;
    if (lower.contains('/course/view.php')) return Icons.school_outlined;
    return Icons.description_outlined;
  }

  factory ItemRelacionadoIA.fromJson(Map<String, dynamic> json) {
    final asignatura = (json['asignatura'] ?? 'Aula Virtual').toString().trim();
    final titulo = (json['titulo'] ?? 'Recurso').toString().trim();
    final fecha = (json['fecha_limite'] ?? 'Sin fecha').toString().trim();
    final url = (json['url'] ?? '').toString().trim();
    final bloque = (json['bloque'] ?? '').toString().trim();

    return ItemRelacionadoIA(
      asignatura: asignatura.isNotEmpty ? asignatura : 'Aula Virtual',
      titulo: titulo.isNotEmpty ? titulo : 'Recurso',
      fechaLimite: fecha.isNotEmpty ? fecha : 'Sin fecha',
      url: url,
      bloque: bloque,
    );
  }

  factory ItemRelacionadoIA.fromTarea(Tarea tarea) {
    return ItemRelacionadoIA(
      asignatura: tarea.asignaturaNombre,
      titulo: tarea.titulo,
      fechaLimite: tarea.fechaLimiteTexto.isNotEmpty
          ? tarea.fechaLimiteTexto
          : 'Sin fecha',
      url: tarea.urlEntrega,
      bloque: tarea.bloque,
    );
  }
}

/// Modelo que representa un mensaje en la conversación con el Asistente IA.
class MensajeChat {
  final String id;
  final String texto;
  final bool esUsuario;
  final String hora;
  final bool esError;
  final List<ItemRelacionadoIA> tareasRelacionadas;

  const MensajeChat({
    required this.id,
    required this.texto,
    required this.esUsuario,
    required this.hora,
    this.esError = false,
    this.tareasRelacionadas = const [],
  });
}
