import 'package:flutter/material.dart';
import 'curso.dart';

/// Modelo que representa un apunte o recurso (`mod/resource`, `mod/folder`, `mod/url`).
class Apunte {
  final String id;
  final String cursoId;
  final String asignaturaCodigo;
  final String asignaturaNombre;
  final String titulo;
  final String unidad;
  final String formato; // Equivale a `tipo_recurso` en SQLite
  final String tamano;
  final String fechaPublicacion;
  final String resumen;
  final List<String> puntosClave;
  final String url;
  final IconData icono;

  const Apunte({
    required this.id,
    required this.cursoId,
    required this.asignaturaCodigo,
    required this.asignaturaNombre,
    required this.titulo,
    this.unidad = 'Recurso del curso',
    required this.formato,
    this.tamano = 'Moodle',
    this.fechaPublicacion = 'Aula Virtual',
    this.resumen = 'Recurso didáctico sincronizado desde el Aula Virtual.',
    this.puntosClave = const [
      'Recurso oficial disponible en el Aula Virtual.',
      'Pulsa "Abrir recurso" para visualizarlo o descargarlo en Aula Web.',
    ],
    this.url = '',
    this.icono = Icons.description_outlined,
  });

  String get tipoRecurso => formato;

  /// Devuelve una copia con el bloque/tema actualizado (se usa al fusionar fuentes).
  Apunte copyWith({String? unidad}) {
    final nuevaUnidad = unidad ?? this.unidad;
    return Apunte(
      id: id,
      cursoId: cursoId,
      asignaturaCodigo: asignaturaCodigo,
      asignaturaNombre: asignaturaNombre,
      titulo: titulo,
      unidad: nuevaUnidad,
      formato: formato,
      tamano: tamano,
      fechaPublicacion:
          fechaPublicacion == this.unidad ? nuevaUnidad : fechaPublicacion,
      resumen: resumen,
      puntosClave: puntosClave,
      url: url,
      icono: icono,
    );
  }

  static IconData iconoParaTipo(String tipo) {
    final lower = tipo.toLowerCase();
    if (lower.contains('folder') || lower.contains('carpeta')) {
      return Icons.folder_open_rounded;
    }
    if (lower.contains('url') || lower.contains('enlace')) {
      return Icons.link_rounded;
    }
    if (lower.contains('page') ||
        lower.contains('book') ||
        lower.contains('página') ||
        lower.contains('libro')) {
      return Icons.menu_book_rounded;
    }
    return Icons.description_outlined;
  }

  Map<String, dynamic> toSqlMap() {
    return {
      'id': id,
      'curso_id': cursoId,
      'asignatura': asignaturaNombre,
      'codigo_asignatura': asignaturaCodigo,
      'titulo': titulo,
      'tipo_recurso': formato,
      'url': url,
      'unidad': unidad,
    };
  }

  factory Apunte.fromSqlMap(Map<String, dynamic> map) {
    final asignatura = (map['asignatura'] as String?) ?? 'Asignatura';
    final codigoRaw = (map['codigo_asignatura'] as String?)?.trim();
    final codigo = (codigoRaw != null && codigoRaw.isNotEmpty)
        ? codigoRaw
        : Curso.generarCodigo(asignatura);
    final tipo = (map['tipo_recurso'] as String?) ?? 'Archivo';
    final unidad = (map['unidad'] as String?) ?? 'Contenido';
    final url = (map['url'] as String?) ?? '';

    return Apunte(
      id: map['id'].toString(),
      cursoId: map['curso_id'].toString(),
      asignaturaCodigo: codigo,
      asignaturaNombre: asignatura,
      titulo: (map['titulo'] as String?) ?? 'Recurso',
      unidad: unidad,
      formato: tipo,
      tamano: tipo,
      fechaPublicacion: unidad,
      resumen:
          'Recurso de "$asignatura" ($unidad) sincronizado desde el Aula Virtual.',
      puntosClave: [
        'Tipo de recurso en Moodle: $tipo',
        if (url.isNotEmpty) 'URL directa: $url',
      ],
      url: url,
      icono: iconoParaTipo(tipo),
    );
  }
}
