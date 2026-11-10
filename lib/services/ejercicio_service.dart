import 'dart:convert';
import '../data/db_seeder.dart';
import '../data/mock_data.dart';
import '../models/ejercicio.dart';
import 'local_database_service.dart';

/// Servicio local para administrar el catálogo de Ejercicios.
class EjercicioService {
  final LocalDatabaseService _dbService = LocalDatabaseService();

  Ejercicio _mapRow(Map<String, dynamic> map) {
    List<String> musculos = [];
    if (map['musculos_implicados'] != null) {
      try {
        final decoded = jsonDecode(map['musculos_implicados'] as String);
        if (decoded is List) {
          musculos = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {
        musculos = [];
      }
    }

    return Ejercicio(
      id: map['id'] as String,
      nombre: map['nombre'] as String,
      descripcion: map['descripcion'] as String,
      romCm: (map['rom_cm'] as num).toDouble(),
      tipoMovimiento: TipoMovimientoApi.desdeApi(map['tipo_movimiento'] as String?),
      equipamiento: EquipamientoApi.desdeApi(map['equipamiento'] as String?),
      musculosImplicados: musculos,
      imagenUrl: map['imagen_url'] as String?,
      esPesoDoble: map['es_peso_doble'] == 1 || map['es_peso_doble'] == true,
    );
  }

  Future<List<Ejercicio>> obtenerTodos() async {
    final db = await _dbService.db;
    
    var maps = await db.query('ejercicios', orderBy: 'nombre ASC');

    if (maps.isNotEmpty) {
      return maps.map((m) => _mapRow(m)).toList();
    }

    await DbSeeder.seedIfEmpty();
    maps = await db.query('ejercicios', orderBy: 'nombre ASC');

    if (maps.isNotEmpty) {
      return maps.map((m) => _mapRow(m)).toList();
    }

    return MockData.ejercicios;
  }

  Future<Ejercicio> obtenerPorId(String id) async {
    final db = await _dbService.db;
    var maps = await db.query('ejercicios', where: 'id = ?', whereArgs: [id]);

    if (maps.isNotEmpty) {
      return _mapRow(maps.first);
    }

    await DbSeeder.seedIfEmpty();
    maps = await db.query('ejercicios', where: 'id = ?', whereArgs: [id]);

    if (maps.isNotEmpty) {
      return _mapRow(maps.first);
    }

    return MockData.ejercicios.firstWhere(
      (e) => e.id == id,
      orElse: () => MockData.ejercicios.first,
    );
  }

  Future<List<Ejercicio>> obtenerPorGrupoMuscular(String grupo) async {
    final todos = await obtenerTodos();
    return todos.where((e) => e.musculosImplicados.contains(grupo)).toList();
  }

  Future<Ejercicio> crear(Ejercicio ejercicio) async {
    final db = await _dbService.db;
    await db.insert('ejercicios', {
      'id': ejercicio.id,
      'nombre': ejercicio.nombre,
      'descripcion': ejercicio.descripcion,
      'rom_cm': ejercicio.romCm,
      'tipo_movimiento': ejercicio.tipoMovimiento.valorApi,
      'equipamiento': ejercicio.equipamiento.valorApi,
      'musculos_implicados': jsonEncode(ejercicio.musculosImplicados),
      'imagen_url': ejercicio.imagenUrl,
      'es_peso_doble': ejercicio.esPesoDoble ? 1 : 0,
    });
    return ejercicio;
  }

  Future<Ejercicio> actualizar(Ejercicio ejercicio) async {
    final db = await _dbService.db;
    await db.update(
      'ejercicios',
      {
        'nombre': ejercicio.nombre,
        'descripcion': ejercicio.descripcion,
        'rom_cm': ejercicio.romCm,
        'tipo_movimiento': ejercicio.tipoMovimiento.valorApi,
        'musculos_implicados': jsonEncode(ejercicio.musculosImplicados),
        'imagen_url': ejercicio.imagenUrl,
        'es_peso_doble': ejercicio.esPesoDoble ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [ejercicio.id],
    );
    return ejercicio;
  }

  Future<void> eliminar(String id) async {
    final db = await _dbService.db;
    await db.delete('ejercicios', where: 'id = ?', whereArgs: [id]);
  }
}
