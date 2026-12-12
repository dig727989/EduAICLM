import 'package:flutter/material.dart';

/// Modelo que representa una tarea evaluable o entrega del Aula Virtual.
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
    required this.descripcion,
    required this.fechaLimiteTexto,
    required this.entregada,
    this.calificacion,
    required this.formatoEntrega,
    required this.urlEntrega,
    this.icono = Icons.assignment_outlined,
  });

  Tarea copyWith({
    bool? entregada,
    double? calificacion,
    String? fechaLimiteTexto,
  }) {
    return Tarea(
      id: id,
      cursoId: cursoId,
      asignaturaCodigo: asignaturaCodigo,
      asignaturaNombre: asignaturaNombre,
      titulo: titulo,
      descripcion: descripcion,
      fechaLimiteTexto: fechaLimiteTexto ?? this.fechaLimiteTexto,
      entregada: entregada ?? this.entregada,
      calificacion: calificacion ?? this.calificacion,
      formatoEntrega: formatoEntrega,
      urlEntrega: urlEntrega,
      icono: icono,
    );
  }
}
