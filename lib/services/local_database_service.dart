import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Interfaz unificada de base de datos local para GymBro.
abstract class GymBroDatabase {
  Future<List<Map<String, dynamic>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  });

  Future<int> insert(String table, Map<String, dynamic> values);

  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<Object?>? whereArgs,
  });

  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  });

  Future<List<Map<String, dynamic>>> rawQuery(String sql);

  Future<T> transaction<T>(Future<T> Function(GymBroDatabase txn) action);
}

/// Implementación basada en SQLite nativo (`sqflite`).
class SqfliteDatabaseAdapter implements GymBroDatabase {
  final Database _sqliteDb;

  SqfliteDatabaseAdapter(this._sqliteDb);

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    return await _sqliteDb.query(
      table,
      distinct: distinct,
      columns: columns,
      where: where,
      whereArgs: whereArgs,
      groupBy: groupBy,
      having: having,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    return await _sqliteDb.insert(table, values);
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    return await _sqliteDb.update(table, values, where: where, whereArgs: whereArgs);
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    return await _sqliteDb.delete(table, where: where, whereArgs: whereArgs);
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(String sql) async {
    return await _sqliteDb.rawQuery(sql);
  }

  @override
  Future<T> transaction<T>(Future<T> Function(GymBroDatabase txn) action) async {
    return await _sqliteDb.transaction((txn) async {
      final txnAdapter = SqfliteTxnAdapter(txn);
      return await action(txnAdapter);
    });
  }
}

class SqfliteTxnAdapter implements GymBroDatabase {
  final DatabaseExecutor _txn;

  SqfliteTxnAdapter(this._txn);

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    return await _txn.query(
      table,
      distinct: distinct,
      columns: columns,
      where: where,
      whereArgs: whereArgs,
      groupBy: groupBy,
      having: having,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    return await _txn.insert(table, values);
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    return await _txn.update(table, values, where: where, whereArgs: whereArgs);
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    return await _txn.delete(table, where: where, whereArgs: whereArgs);
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(String sql) async {
    return await _txn.rawQuery(sql);
  }

  @override
  Future<T> transaction<T>(Future<T> Function(GymBroDatabase txn) action) async {
    return await action(this);
  }
}

/// Implementación de almacenamiento permanente respaldada por `SharedPreferences`.
class SharedPrefsDatabaseAdapter implements GymBroDatabase {
  static final Map<String, List<Map<String, dynamic>>> _memoryStore = {};

  Future<List<Map<String, dynamic>>> _getTable(String table) async {
    if (_memoryStore.containsKey(table) && _memoryStore[table] != null) {
      return _memoryStore[table]!;
    }

    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('gymbro_table_$table');
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final decoded = jsonDecode(jsonStr) as List;
        final list = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _memoryStore[table] = list;
        return list;
      } catch (e) {
        debugPrint('Error al decodificar tabla $table desde SharedPreferences: $e');
      }
    }
    _memoryStore[table] = [];
    return _memoryStore[table]!;
  }

  Future<void> _saveTable(String table) async {
    final list = _memoryStore[table] ?? [];
    final jsonStr = jsonEncode(list);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gymbro_table_$table', jsonStr);
  }

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final items = await _getTable(table);
    List<Map<String, dynamic>> result = items.map((e) => Map<String, dynamic>.from(e)).toList();

    if (where != null && whereArgs != null && whereArgs.isNotEmpty) {
      final matches = RegExp(r'(\w+)\s*=\s*\?').allMatches(where);
      final columns = matches.map((m) => m.group(1)).toList();

      if (columns.isNotEmpty && columns.length <= whereArgs.length) {
        result = result.where((item) {
          for (int i = 0; i < columns.length; i++) {
            final col = columns[i];
            if (col != null) {
              final val = item[col]?.toString();
              final target = whereArgs[i]?.toString();
              if (val != target) return false;
            }
          }
          return true;
        }).toList();
      }
    }

    if (orderBy != null) {
      if (orderBy.contains('nombre ASC')) {
        result.sort((a, b) => (a['nombre'] ?? '').toString().compareTo((b['nombre'] ?? '').toString()));
      } else if (orderBy.contains('fecha DESC')) {
        result.sort((a, b) => (b['fecha'] ?? '').toString().compareTo((a['fecha'] ?? '').toString()));
      } else if (orderBy.contains('orden ASC')) {
        result.sort((a, b) => ((a['orden'] as num?) ?? 0).compareTo((b['orden'] as num?) ?? 0));
      } else if (orderBy.contains('numero_serie ASC')) {
        result.sort((a, b) => ((a['numero_serie'] as num?) ?? 0).compareTo((b['numero_serie'] as num?) ?? 0));
      }
    }

    if (limit != null && limit > 0 && result.length > limit) {
      result = result.sublist(0, limit);
    }

    return result;
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    final items = await _getTable(table);
    final map = Map<String, dynamic>.from(values);
    final idStr = map['id']?.toString();

    final index = items.indexWhere((e) => idStr != null && e['id']?.toString() == idStr);
    if (index >= 0) {
      items[index] = map;
    } else {
      items.add(map);
    }
    await _saveTable(table);
    return 1;
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    final items = await _getTable(table);
    int count = 0;

    if (where != null && whereArgs != null && whereArgs.isNotEmpty) {
      final matches = RegExp(r'(\w+)\s*=\s*\?').allMatches(where);
      final columns = matches.map((m) => m.group(1)).toList();

      if (columns.isNotEmpty && columns.length <= whereArgs.length) {
        for (int i = 0; i < items.length; i++) {
          bool matchesAll = true;
          for (int c = 0; c < columns.length; c++) {
            final col = columns[c];
            if (col != null) {
              if (items[i][col]?.toString() != whereArgs[c]?.toString()) {
                matchesAll = false;
                break;
              }
            }
          }
          if (matchesAll) {
            items[i].addAll(values);
            count++;
          }
        }
      }
    } else {
      for (int i = 0; i < items.length; i++) {
        items[i].addAll(values);
        count++;
      }
    }

    await _saveTable(table);
    return count;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    final items = await _getTable(table);
    int initialLength = items.length;

    if (where != null && whereArgs != null && whereArgs.isNotEmpty) {
      final matches = RegExp(r'(\w+)\s*=\s*\?').allMatches(where);
      final columns = matches.map((m) => m.group(1)).toList();

      if (columns.isNotEmpty && columns.length <= whereArgs.length) {
        items.removeWhere((item) {
          for (int i = 0; i < columns.length; i++) {
            final col = columns[i];
            if (col != null) {
              final val = item[col]?.toString();
              final target = whereArgs[i]?.toString();
              if (val != target) return false;
            }
          }
          return true;
        });
      }
    } else if (where == null || where.isEmpty) {
      items.clear();
    }

    await _saveTable(table);
    return initialLength - items.length;
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(String sql) async {
    final lower = sql.toLowerCase();
    if (lower.contains('count(*)')) {
      String table = 'persona';
      if (lower.contains('from ejercicios')) {
        table = 'ejercicios';
      } else if (lower.contains('from rutinas')) {
        table = 'rutinas';
      } else if (lower.contains('from sesiones_entrenamiento')) {
        table = 'sesiones_entrenamiento';
      }
      final items = await _getTable(table);
      return [
        {'COUNT(*)': items.length, 'count': items.length}
      ];
    }
    if (lower.contains('from persona')) {
      return await query('persona');
    }
    return [];
  }

  @override
  Future<T> transaction<T>(Future<T> Function(GymBroDatabase txn) action) async {
    return await action(this);
  }
}

/// Servicio singleton principal de base de datos GymBro.
class LocalDatabaseService {
  static final LocalDatabaseService _instance = LocalDatabaseService._internal();
  factory LocalDatabaseService() => _instance;
  LocalDatabaseService._internal();

  static GymBroDatabase? _databaseAdapter;

  Future<GymBroDatabase> get db async {
    if (_databaseAdapter != null) return _databaseAdapter!;
    _databaseAdapter = await _initDatabaseAdapter();
    return _databaseAdapter!;
  }

  Future<String?> obtenerPathBaseDatos() async {
    if (kIsWeb) return null;
    return await _getFixedDatabasePath();
  }

  Future<String> _getFixedDatabasePath() async {
    if (kIsWeb) return 'gymbro_local.db';

    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return inMemoryDatabasePath;
    }

    try {
      final envVars = Platform.environment;
      final homeDir = envVars['HOME'] ?? envVars['USERPROFILE'] ?? envVars['APPDATA'];
      if (homeDir != null && homeDir.isNotEmpty) {
        final dir = Directory(join(homeDir, '.gymbro_data'));
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final path = join(dir.path, 'gymbro_local.db');
        return path;
      }
    } catch (e) {
      debugPrint('Nota: usando directorio por defecto de sqflite: $e');
    }

    final dbPath = await getDatabasesPath();
    return join(dbPath, 'gymbro_local.db');
  }

  Future<GymBroDatabase> _initDatabaseAdapter() async {
    if (kIsWeb) {
      debugPrint('GymBro: Usando motor Web persistente localStorage (SharedPreferences)');
      return SharedPrefsDatabaseAdapter();
    } else {
      try {
        if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
          sqfliteFfiInit();
          databaseFactory = databaseFactoryFfi;
        }
        final path = await _getFixedDatabasePath();
        final db = await openDatabase(
          path,
          version: 1,
          onCreate: _onCreateSqlite,
          onOpen: _onOpenSqlite,
        );
        return SqfliteDatabaseAdapter(db);
      } catch (e) {
        debugPrint('GymBro: Usando motor local de respaldo (SharedPreferences): $e');
        return SharedPrefsDatabaseAdapter();
      }
    }
  }

  Future<void> _onOpenSqlite(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS persona (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        peso_kg REAL NOT NULL,
        altura_cm REAL NOT NULL,
        sexo TEXT NOT NULL,
        edad INTEGER NOT NULL,
        masa_muscular_kg REAL,
        porcentaje_grasa REAL,
        avatar_url TEXT,
        dias_objetivo_semana INTEGER DEFAULT 4,
        dias_semana_entreno TEXT DEFAULT '1,3,5'
      )
    ''');
    try {
      await db.execute('ALTER TABLE persona ADD COLUMN dias_objetivo_semana INTEGER DEFAULT 4');
    } catch (_) {}
    try {
      await db.execute("ALTER TABLE persona ADD COLUMN dias_semana_entreno TEXT DEFAULT '1,3,5'");
    } catch (_) {}

    try {
      await db.execute("ALTER TABLE ejercicios ADD COLUMN es_peso_doble INTEGER DEFAULT 0");
    } catch (_) {}

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ejercicios (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        descripcion TEXT NOT NULL,
        rom_cm REAL NOT NULL,
        tipo_movimiento TEXT NOT NULL,
        musculos_implicados TEXT NOT NULL,
        imagen_url TEXT,
        es_peso_doble INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS rutinas (
        id TEXT PRIMARY KEY,
        persona_id TEXT NOT NULL,
        nombre TEXT NOT NULL,
        imagen_url TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS rutina_ejercicios (
        rutina_id TEXT NOT NULL,
        ejercicio_id TEXT NOT NULL,
        orden INTEGER NOT NULL,
        PRIMARY KEY (rutina_id, ejercicio_id, orden)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS rutina_ejercicio_series (
        id TEXT PRIMARY KEY,
        rutina_id TEXT NOT NULL,
        ejercicio_id TEXT NOT NULL,
        numero_serie INTEGER NOT NULL,
        repeticiones INTEGER NOT NULL,
        peso_kg REAL NOT NULL DEFAULT 0.0,
        descanso_segundos INTEGER NOT NULL DEFAULT 90
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sesiones_entrenamiento (
        id TEXT PRIMARY KEY,
        persona_id TEXT NOT NULL,
        rutina_id TEXT,
        nombre TEXT,
        fecha TEXT NOT NULL,
        duracion_segundos INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sesion_ejercicios (
        id TEXT PRIMARY KEY,
        sesion_id TEXT NOT NULL,
        ejercicio_id TEXT NOT NULL,
        orden INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS series_realizadas (
        id TEXT PRIMARY KEY,
        sesion_ejercicio_id TEXT NOT NULL,
        ejercicio_id TEXT NOT NULL,
        numero_serie INTEGER NOT NULL,
        repeticiones INTEGER NOT NULL,
        peso_kg REAL NOT NULL,
        rir INTEGER,
        descanso_segundos INTEGER NOT NULL DEFAULT 90
      )
    ''');
  }

  Future<void> _onCreateSqlite(Database db, int version) async {
    await db.execute('''
      CREATE TABLE persona (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        peso_kg REAL NOT NULL,
        altura_cm REAL NOT NULL,
        sexo TEXT NOT NULL,
        edad INTEGER NOT NULL,
        masa_muscular_kg REAL,
        porcentaje_grasa REAL,
        avatar_url TEXT,
        dias_objetivo_semana INTEGER DEFAULT 4,
        dias_semana_entreno TEXT DEFAULT '1,3,5'
      )
    ''');

    await db.execute('''
      CREATE TABLE ejercicios (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        descripcion TEXT NOT NULL,
        rom_cm REAL NOT NULL,
        tipo_movimiento TEXT NOT NULL,
        equipamiento TEXT NOT NULL DEFAULT 'maquina',
        musculos_implicados TEXT NOT NULL,
        imagen_url TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE rutinas (
        id TEXT PRIMARY KEY,
        persona_id TEXT NOT NULL,
        nombre TEXT NOT NULL,
        imagen_url TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE rutina_ejercicios (
        rutina_id TEXT NOT NULL,
        ejercicio_id TEXT NOT NULL,
        orden INTEGER NOT NULL,
        PRIMARY KEY (rutina_id, ejercicio_id, orden)
      )
    ''');

    await db.execute('''
      CREATE TABLE rutina_ejercicio_series (
        id TEXT PRIMARY KEY,
        rutina_id TEXT NOT NULL,
        ejercicio_id TEXT NOT NULL,
        numero_serie INTEGER NOT NULL,
        repeticiones INTEGER NOT NULL,
        peso_kg REAL NOT NULL DEFAULT 0.0,
        descanso_segundos INTEGER NOT NULL DEFAULT 90
      )
    ''');

    await db.execute('''
      CREATE TABLE sesiones_entrenamiento (
        id TEXT PRIMARY KEY,
        persona_id TEXT NOT NULL,
        rutina_id TEXT,
        nombre TEXT,
        fecha TEXT NOT NULL,
        duracion_segundos INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE sesion_ejercicios (
        id TEXT PRIMARY KEY,
        sesion_id TEXT NOT NULL,
        ejercicio_id TEXT NOT NULL,
        orden INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE series_realizadas (
        id TEXT PRIMARY KEY,
        sesion_ejercicio_id TEXT NOT NULL,
        ejercicio_id TEXT NOT NULL,
        numero_serie INTEGER NOT NULL,
        repeticiones INTEGER NOT NULL,
        peso_kg REAL NOT NULL,
        rir INTEGER,
        descanso_segundos INTEGER NOT NULL DEFAULT 90
      )
    ''');
  }

  Future<void> deleteDb() async {
    SharedPrefsDatabaseAdapter._memoryStore.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } catch (_) {}

    if (kIsWeb) {
      _databaseAdapter = null;
    } else {
      if (_databaseAdapter is SqfliteDatabaseAdapter) {
        final dbAdapter = _databaseAdapter as SqfliteDatabaseAdapter;
        try {
          await dbAdapter._sqliteDb.close();
        } catch (_) {}
      }
      try {
        final path = await _getFixedDatabasePath();
        await deleteDatabase(path);
      } catch (_) {}
      _databaseAdapter = null;
    }
  }
}
