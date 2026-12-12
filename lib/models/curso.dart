import 'package:flutter/material.dart';

/// Modelo que representa una asignatura matriculada en el Aula Virtual.
class Curso {
  final String id;
  final String codigo;
  final String nombre;
  final String profesor;
  final String aula;
  final IconData icono;
  final double progreso;
  final String urlAulaVirtual;

  const Curso({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.profesor,
    required this.aula,
    required this.icono,
    required this.progreso,
    required this.urlAulaVirtual,
  });
}
