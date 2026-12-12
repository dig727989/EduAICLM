import 'package:flutter/material.dart';
import 'curso.dart';

/// Modelo que representa una tarea evaluable (`mod/assign`) del Aula Virtual.
class Tarea {
  final String id;
  final String cursoId;
  final String asignaturaCodigo;
  final String asignaturaNombre;
  final String titulo;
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
    this.descripcion = 'Tarea sincronizada desde el Aula Virtual de Castilla-La Mancha.',
    required this.fechaLimiteTexto,
    required this.entregada,
    this.calificacion,
    this.formatoEntrega = 'Entrega Moodle (mod/assign)',
    required this.urlEntrega,
    this.icono = Icons.assignment_outlined,
  });

  String get estado => entregada ? 'entregada' : 'pendiente';

  Tarea copyWith({
    bool? entregada,
    double? calificacion,
    String? fechaLimiteTexto,
    String? descripcion,
  }) {
    return Tarea(
      id: id,
      cursoId: cursoId,
      asignaturaCodigo: asignaturaCodigo,
      asignaturaNombre: asignaturaNombre,
      titulo: titulo,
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

    return Tarea(
      id: map['id'].toString(),
      cursoId: map['curso_id'].toString(),
      asignaturaCodigo: codigo,
      asignaturaNombre: asignatura,
      titulo: (map['titulo'] as String?) ?? 'Tarea',
      descripcion: (map['descripcion'] as String?) ??
          'Abre la tarea en Aula Web para consultar la rúbrica completa o subir tu entrega.',
      fechaLimiteTexto:
          (fecha != null && fecha.isNotEmpty) ? fecha : 'Ver en Moodle',
      entregada: esEntregada,
      formatoEntrega: 'Entrega Moodle (mod/assign)',
      urlEntrega: (map['url'] as String?) ?? '',
      icono: Icons.assignment_outlined,
    );
  }
}
