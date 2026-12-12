import 'package:flutter/material.dart';

/// Modelo que representa un apunte, guía técnica o recurso didáctico.
class Apunte {
  final String id;
  final String cursoId;
  final String asignaturaCodigo;
  final String asignaturaNombre;
  final String titulo;
  final String unidad;
  final String formato;
  final String tamano;
  final String fechaPublicacion;
  final String resumen;
  final List<String> puntosClave;
  final IconData icono;

  const Apunte({
    required this.id,
    required this.cursoId,
    required this.asignaturaCodigo,
    required this.asignaturaNombre,
    required this.titulo,
    required this.unidad,
    required this.formato,
    required this.tamano,
    required this.fechaPublicacion,
    required this.resumen,
    required this.puntosClave,
    this.icono = Icons.description_outlined,
  });
}
