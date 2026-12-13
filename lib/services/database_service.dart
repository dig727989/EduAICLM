import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/apunte.dart';
import '../models/curso.dart';
import '../models/tarea.dart';

/// Servicio de persistencia local en SQLite para cachear cursos, tareas y apuntes
/// extraídos del Aula Virtual (`aulasciclos2627.castillalamancha.es`).
class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();

  factory DatabaseService() => instance;

  DatabaseService._internal();

  static const String _dbName = 'edu_ai_clm_cache.db';
  /// v2: añade la columna `bloque` (tema/bloque de Moodle) a la tabla `tareas`.
  static const int _dbVersion = 2;

  Database? _database;
  bool modoPresentacionActivo = false;

  bool get _esEntornoSinPluginNativo {
    if (kIsWeb) return true;
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    return bindingName.contains('Test');
  }

  Future<Database?> get database async {
    if (_esEntornoSinPluginNativo) return null;
    if (_database != null) return _database;
    try {
      final dbPath = await getDatabasesPath();
      final fullPath = p.join(dbPath, _dbName);
      _database = await openDatabase(
        fullPath,
        version: _dbVersion,
        onCreate: _crearTablas,
        onUpgrade: _migrarTablas,
      );
      return _database;
    } catch (e) {
      debugPrint(
        '[EduAICLM][DatabaseService] SQLite no disponible en este entorno: $e',
      );
      return null;
    }
  }

  Future<void> _crearTablas(Database db, int version) async {
    await db.execute('''
      CREATE TABLE cursos (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        url TEXT NOT NULL,
        codigo TEXT,
        categoria TEXT,
        progreso REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE tareas (
        id TEXT PRIMARY KEY,
        curso_id TEXT NOT NULL,
        asignatura TEXT NOT NULL,
        codigo_asignatura TEXT,
        titulo TEXT NOT NULL,
        bloque TEXT,
        fecha_limite TEXT,
        estado TEXT NOT NULL,
        url TEXT NOT NULL,
        descripcion TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE apuntes (
        id TEXT PRIMARY KEY,
        curso_id TEXT NOT NULL,
        asignatura TEXT NOT NULL,
        codigo_asignatura TEXT,
        titulo TEXT NOT NULL,
        tipo_recurso TEXT NOT NULL,
        url TEXT NOT NULL,
        unidad TEXT
      )
    ''');
  }

  /// Migración no destructiva: conserva la caché existente (Modo Presentación).
  Future<void> _migrarTablas(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE tareas ADD COLUMN bloque TEXT');
      debugPrint('[EduAICLM][DatabaseService] Migración SQLite v2: columna tareas.bloque añadida.');
    }
  }

  /// Reemplaza de forma atómica toda la caché sincronizada en una única transacción.
  /// Si el Modo Presentación está activo, bloquea cualquier borrado o sobrescritura
  /// destructiva de la caché SQLite existente.
  Future<void> guardarSincronizacionCompleta({
    required List<Curso> cursos,
    required List<Tarea> tareas,
    required List<Apunte> apuntes,
  }) async {
    if (modoPresentacionActivo) {
      final hayCache = await tieneDatosCacheados();
      if (hayCache || cursos.isEmpty) {
        debugPrint(
          '[EduAICLM][DatabaseService] Modo Presentación activo: '
          'bloqueado borrado/sobrescritura de caché SQLite.',
        );
        return;
      }
    }

    if (cursos.isEmpty) {
      debugPrint(
        '[EduAICLM][DatabaseService] Lista de cursos vacía; se conserva la caché actual.',
      );
      return;
    }

    final db = await database;
    if (db == null) return;

    await db.transaction((txn) async {
      await txn.delete('apuntes');
      await txn.delete('tareas');
      await txn.delete('cursos');

      final batch = txn.batch();

      for (final curso in cursos) {
        batch.insert(
          'cursos',
          curso.toSqlMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final tarea in tareas) {
        batch.insert(
          'tareas',
          tarea.toSqlMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final apunte in apuntes) {
        batch.insert(
          'apuntes',
          apunte.toSqlMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await batch.commit(noResult: true);
    });
  }

  /// Actualiza el estado ('pendiente' / 'entregada') de una tarea en SQLite.
  Future<void> actualizarEstadoTarea(String tareaId, bool entregada) async {
    final db = await database;
    if (db == null) return;

    await db.update(
      'tareas',
      {'estado': entregada ? 'entregada' : 'pendiente'},
      where: 'id = ?',
      whereArgs: [tareaId],
    );
  }

  Future<List<Curso>> obtenerCursos() async {
    final db = await database;
    if (db == null) return const [];
    final rows = await db.query('cursos', orderBy: 'nombre ASC');
    return rows.map(Curso.fromSqlMap).toList();
  }

  Future<List<Tarea>> obtenerTareas() async {
    final db = await database;
    if (db == null) return const [];
    final rows = await db.query('tareas');
    return rows.map(Tarea.fromSqlMap).toList();
  }

  Future<List<Apunte>> obtenerApuntes() async {
    final db = await database;
    if (db == null) return const [];
    final rows = await db.query('apuntes');
    return rows.map(Apunte.fromSqlMap).toList();
  }

  /// Limpia la caché SQLite salvo que el Modo Presentación esté activado.
  Future<bool> limpiarCache() async {
    if (modoPresentacionActivo) {
      debugPrint(
        '[EduAICLM][DatabaseService] Borrado bloqueado por Modo Presentación.',
      );
      return false;
    }
    final db = await database;
    if (db == null) return false;
    await db.transaction((txn) async {
      await txn.delete('apuntes');
      await txn.delete('tareas');
      await txn.delete('cursos');
    });
    return true;
  }

  Future<bool> tieneDatosCacheados() async {
    final db = await database;
    if (db == null) return false;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM cursos'),
    );
    return (count ?? 0) > 0;
  }
}
