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
    this.profesor = 'Aula Virtual CLM',
    this.aula = 'Ciclos Formativos',
    this.icono = Icons.school_outlined,
    this.progreso = 0.0,
    required this.urlAulaVirtual,
  });

  /// Genera siglas legibles a partir del nombre o shortname de Moodle.
  static String generarCodigo(String nombre, {String? shortname}) {
    if (shortname != null && shortname.trim().isNotEmpty) {
      final limpio = shortname.trim();
      if (limpio.length <= 8) return limpio.toUpperCase();
    }
    final palabras = nombre
        .replaceAll(RegExp(r'[^\w\sáéíóúÁÉÍÓÚñÑ]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2)
        .toList();
    if (palabras.isEmpty) {
      return nombre.length >= 4
          ? nombre.substring(0, 4).toUpperCase()
          : nombre.toUpperCase();
    }
    final siglas = palabras.take(4).map((w) => w[0].toUpperCase()).join();
    return siglas.isEmpty ? 'CURSO' : siglas;
  }

  static IconData iconoParaNombre(String texto) {
    final lower = texto.toLowerCase();
    if (lower.contains('móvil') ||
        lower.contains('multimedia') ||
        lower.contains('pmdm')) {
      return Icons.phone_iphone_rounded;
    }
    if (lower.contains('datos') || lower.contains('sql') || lower.contains('ad')) {
      return Icons.storage_rounded;
    }
    if (lower.contains('servicio') ||
        lower.contains('proceso') ||
        lower.contains('psp')) {
      return Icons.hub_outlined;
    }
    if (lower.contains('interfaz') ||
        lower.contains('interfaces') ||
        lower.contains('diseño')) {
      return Icons.layers_outlined;
    }
    if (lower.contains('gestión') ||
        lower.contains('empresa') ||
        lower.contains('sge')) {
      return Icons.account_tree_outlined;
    }
    if (lower.contains('inglés') || lower.contains('english')) {
      return Icons.translate_rounded;
    }
    return Icons.code_rounded;
  }

  Map<String, dynamic> toSqlMap() {
    return {
      'id': id,
      'nombre': nombre,
      'url': urlAulaVirtual,
      'codigo': codigo,
      'categoria': profesor,
      'progreso': progreso,
    };
  }

  factory Curso.fromSqlMap(Map<String, dynamic> map) {
    final nombre = (map['nombre'] as String?) ?? 'Asignatura';
    final codigoGuardado = (map['codigo'] as String?)?.trim();
    final codigo = (codigoGuardado != null && codigoGuardado.isNotEmpty)
        ? codigoGuardado
        : generarCodigo(nombre);
    final categoria = (map['categoria'] as String?)?.trim();
    final progresoRaw = map['progreso'];
    final progreso = progresoRaw is num ? progresoRaw.toDouble() : 0.0;

    return Curso(
      id: map['id'].toString(),
      codigo: codigo,
      nombre: nombre,
      profesor: (categoria != null && categoria.isNotEmpty)
          ? categoria
          : 'Aula Ciclos CLM',
      aula: 'Moodle 26/27',
      icono: iconoParaNombre('$codigo $nombre'),
      progreso: progreso.clamp(0.0, 1.0),
      urlAulaVirtual: (map['url'] as String?) ?? '',
    );
  }
}
