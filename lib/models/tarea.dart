import 'package:flutter/material.dart';
import 'curso.dart';

/// Modelo que representa una tarea evaluable (`mod/assign` o `mod/quiz`) del Aula Virtual.
class Tarea {
  final String id;
  final String cursoId;
  final String asignaturaCodigo;
  final String asignaturaNombre;
  final String titulo;

  /// Bloque o tema de Moodle donde está la tarea (p. ej. "Tema 1", "UT2").
  final String bloque;
  final String descripcion;
  final String fechaLimiteTexto;
  final bool entregada;
  final double? calificacion;
  final String formatoEntrega;
  final String urlEntrega;
  final IconData icono;

  const Tarea({
    required this.id,
    required this.cursoId,
    required this.asignaturaCodigo,
    required this.asignaturaNombre,
    required this.titulo,
    this.bloque = 'General',
    this.descripcion = 'Tarea sincronizada desde el Aula Virtual de Castilla-La Mancha.',
    required this.fechaLimiteTexto,
    required this.entregada,
    this.calificacion,
    this.formatoEntrega = 'Entrega Moodle (mod/assign)',
    required this.urlEntrega,
    this.icono = Icons.assignment_outlined,
  });

  String get estado => entregada ? 'entregada' : 'pendiente';

  bool get esCuestionario => urlEntrega.toLowerCase().contains('/mod/quiz/');

  Tarea copyWith({
    bool? entregada,
    double? calificacion,
    String? fechaLimiteTexto,
    String? descripcion,
    String? bloque,
  }) {
    return Tarea(
      id: id,
      cursoId: cursoId,
      asignaturaCodigo: asignaturaCodigo,
      asignaturaNombre: asignaturaNombre,
      titulo: titulo,
      bloque: bloque ?? this.bloque,
      descripcion: descripcion ?? this.descripcion,
      fechaLimiteTexto: fechaLimiteTexto ?? this.fechaLimiteTexto,
      entregada: entregada ?? this.entregada,
      calificacion: calificacion ?? this.calificacion,
      formatoEntrega: formatoEntrega,
      urlEntrega: urlEntrega,
      icono: icono,
    );
  }

  Map<String, dynamic> toSqlMap() {
    return {
      'id': id,
      'curso_id': cursoId,
      'asignatura': asignaturaNombre,
      'codigo_asignatura': asignaturaCodigo,
      'titulo': titulo,
      'bloque': bloque,
      'fecha_limite': fechaLimiteTexto,
      'estado': estado,
      'url': urlEntrega,
      'descripcion': descripcion,
    };
  }

  factory Tarea.fromSqlMap(Map<String, dynamic> map) {
    final asignatura = (map['asignatura'] as String?) ?? 'Asignatura';
    final codigoRaw = (map['codigo_asignatura'] as String?)?.trim();
    final codigo = (codigoRaw != null && codigoRaw.isNotEmpty)
        ? codigoRaw
        : Curso.generarCodigo(asignatura);
    final estadoStr = ((map['estado'] as String?) ?? 'pendiente').toLowerCase();
    final esEntregada =
        estadoStr == 'entregada' || estadoStr == 'completada' || estadoStr == 'done';
    final fecha = (map['fecha_limite'] as String?)?.trim();
    final bloque = (map['bloque'] as String?)?.trim();
    final url = (map['url'] as String?) ?? '';
    final esQuiz = url.toLowerCase().contains('/mod/quiz/');

    return Tarea(
      id: map['id'].toString(),
      cursoId: map['curso_id'].toString(),
      asignaturaCodigo: codigo,
      asignaturaNombre: asignatura,
      titulo: (map['titulo'] as String?) ?? 'Tarea',
      bloque: (bloque != null && bloque.isNotEmpty) ? bloque : 'General',
      descripcion: (map['descripcion'] as String?) ??
          'Abre la tarea en Aula Web para consultar la rúbrica completa o subir tu entrega.',
      fechaLimiteTexto:
          (fecha != null && fecha.isNotEmpty) ? fecha : 'Sin fecha',
      entregada: esEntregada,
      formatoEntrega: esQuiz
          ? 'Cuestionario Moodle (mod/quiz)'
          : 'Entrega Moodle (mod/assign)',
      urlEntrega: url,
      icono: esQuiz ? Icons.quiz_outlined : Icons.assignment_outlined,
    );
  }
}
