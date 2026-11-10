import '../data/db_seeder.dart';
import '../data/mock_data.dart';
import '../models/rutina.dart';
import '../models/serie_realizada.dart';
import 'ejercicio_service.dart';
import 'local_database_service.dart';

/// Servicio local para administrar las Rutinas y sus Ejercicios con Series configuradas.
class RutinaService {
  final LocalDatabaseService _dbService = LocalDatabaseService();
  final EjercicioService _ejercicioService = EjercicioService();

  Future<List<Rutina>> obtenerTodas(String personaId) async {
    final db = await _dbService.db;
    
    var maps = await db.query(
      'rutinas',
      where: 'persona_id = ?',
      whereArgs: [personaId],
    );

    if (maps.isEmpty) {
      maps = await db.query('rutinas');
    }

    if (maps.isNotEmpty) {
      final List<Rutina> result = [];
      for (final map in maps) {
        final rutinaId = map['id'] as String;
        final ejerciciosConfigurados = await _obtenerEjerciciosConfiguradosDeRutina(rutinaId);
        result.add(
          Rutina(
            id: rutinaId,
            personaId: map['persona_id'] as String,
            nombre: map['nombre'] as String,
            ejerciciosConfigurados: ejerciciosConfigurados,
            imagenUrl: map['imagen_url'] as String?,
          ),
        );
      }
      return result;
    }

    await DbSeeder.seedIfEmpty();
    maps = await db.query('rutinas');

    if (maps.isNotEmpty) {
      final List<Rutina> result = [];
      for (final map in maps) {
        final rutinaId = map['id'] as String;
        final ejerciciosConfigurados = await _obtenerEjerciciosConfiguradosDeRutina(rutinaId);
        result.add(
          Rutina(
            id: rutinaId,
            personaId: map['persona_id'] as String,
            nombre: map['nombre'] as String,
            ejerciciosConfigurados: ejerciciosConfigurados,
            imagenUrl: map['imagen_url'] as String?,
          ),
        );
      }
      return result;
    }

    return MockData.rutinas;
  }

  Future<Rutina> obtenerPorId(String id) async {
    final db = await _dbService.db;
    var maps = await db.query('rutinas', where: 'id = ?', whereArgs: [id]);
    
    if (maps.isNotEmpty) {
      final map = maps.first;
      final ejerciciosConfigurados = await _obtenerEjerciciosConfiguradosDeRutina(id);
      return Rutina(
        id: id,
        personaId: map['persona_id'] as String,
        nombre: map['nombre'] as String,
        ejerciciosConfigurados: ejerciciosConfigurados,
        imagenUrl: map['imagen_url'] as String?,
      );
    }

    await DbSeeder.seedIfEmpty();
    maps = await db.query('rutinas', where: 'id = ?', whereArgs: [id]);

    if (maps.isNotEmpty) {
      final map = maps.first;
      final ejerciciosConfigurados = await _obtenerEjerciciosConfiguradosDeRutina(id);
      return Rutina(
        id: id,
        personaId: map['persona_id'] as String,
        nombre: map['nombre'] as String,
        ejerciciosConfigurados: ejerciciosConfigurados,
        imagenUrl: map['imagen_url'] as String?,
      );
    }

    return MockData.rutinas.firstWhere(
      (r) => r.id == id,
      orElse: () => MockData.rutinas.first,
    );
  }

  Future<List<EjercicioEnRutina>> _obtenerEjerciciosConfiguradosDeRutina(String rutinaId) async {
    final db = await _dbService.db;
    final maps = await db.query(
      'rutina_ejercicios',
      where: 'rutina_id = ?',
      whereArgs: [rutinaId],
      orderBy: 'orden ASC',
    );

    final List<EjercicioEnRutina> list = [];
    for (final m in maps) {
      final ejId = m['ejercicio_id'] as String;
      if (list.any((item) => item.ejercicio.id == ejId)) continue;
      try {
        final e = await _ejercicioService.obtenerPorId(ejId);

        // Cargar series desde rutina_ejercicio_series
        final seriesMaps = await db.query(
          'rutina_ejercicio_series',
          where: 'rutina_id = ? AND ejercicio_id = ?',
          whereArgs: [rutinaId, ejId],
          orderBy: 'numero_serie ASC',
        );

        final List<SerieRealizada> series = [];
        for (final sm in seriesMaps) {
          final numSerie = sm['numero_serie'] as int;
          if (!series.any((s) => s.numeroSerie == numSerie)) {
            series.add(
              SerieRealizada(
                id: sm['id'].toString(),
                ejercicioId: ejId,
                numeroSerie: numSerie,
                repeticiones: sm['repeticiones'] as int,
                pesoKg: (sm['peso_kg'] as num).toDouble(),
                descansoSegundos: sm['descanso_segundos'] as int? ?? 90,
              ),
            );
          }
        }

        if (series.isEmpty) {
          series.add(
            SerieRealizada(
              id: 'sr_${rutinaId}_${ejId}_1',
              ejercicioId: ejId,
              numeroSerie: 1,
              repeticiones: 10,
              pesoKg: 0,
              descansoSegundos: 90,
            ),
          );
        }

        list.add(EjercicioEnRutina(ejercicio: e, series: series));
      } catch (_) {}
    }

    if (list.isEmpty) {
      final mockMatches = MockData.rutinas.where((r) => r.id == rutinaId);
      if (mockMatches.isNotEmpty) {
        return mockMatches.first.ejerciciosConfigurados;
      }
    }

    return list;
  }

  Future<Rutina> crear(Rutina rutina) async {
    final db = await _dbService.db;
    await db.transaction((txn) async {
      await txn.insert('rutinas', {
        'id': rutina.id,
        'persona_id': rutina.personaId,
        'nombre': rutina.nombre,
        'imagen_url': rutina.imagenUrl,
      });

      for (int i = 0; i < rutina.ejerciciosConfigurados.length; i++) {
        final item = rutina.ejerciciosConfigurados[i];
        await txn.insert('rutina_ejercicios', {
          'rutina_id': rutina.id,
          'ejercicio_id': item.ejercicio.id,
          'orden': i + 1,
        });

        final seriesAGuardar = item.series.isNotEmpty
            ? item.series
            : [
                SerieRealizada(
                  id: 'sr_${rutina.id}_${item.ejercicio.id}_1',
                  ejercicioId: item.ejercicio.id,
                  numeroSerie: 1,
                  repeticiones: 10,
                  pesoKg: 0,
                  descansoSegundos: 90,
                )
              ];

        for (final s in seriesAGuardar) {
          await txn.insert('rutina_ejercicio_series', {
            'id': '${rutina.id}_${item.ejercicio.id}_${s.numeroSerie}',
            'rutina_id': rutina.id,
            'ejercicio_id': item.ejercicio.id,
            'numero_serie': s.numeroSerie,
            'repeticiones': s.repeticiones,
            'peso_kg': s.pesoKg,
            'descanso_segundos': s.descansoSegundos,
          });
        }
      }
    });
    return rutina;
  }

  Future<Rutina> actualizar(Rutina rutina) async {
    final db = await _dbService.db;
    await db.transaction((txn) async {
      await txn.update(
        'rutinas',
        {
          'nombre': rutina.nombre,
          'imagen_url': rutina.imagenUrl,
        },
        where: 'id = ?',
        whereArgs: [rutina.id],
      );

      await txn.delete(
        'rutina_ejercicios',
        where: 'rutina_id = ?',
        whereArgs: [rutina.id],
      );

      await txn.delete(
        'rutina_ejercicio_series',
        where: 'rutina_id = ?',
        whereArgs: [rutina.id],
      );

      for (int i = 0; i < rutina.ejerciciosConfigurados.length; i++) {
        final item = rutina.ejerciciosConfigurados[i];
        await txn.insert('rutina_ejercicios', {
          'rutina_id': rutina.id,
          'ejercicio_id': item.ejercicio.id,
          'orden': i + 1,
        });

        final seriesAGuardar = item.series.isNotEmpty
            ? item.series
            : [
                SerieRealizada(
                  id: 'sr_${rutina.id}_${item.ejercicio.id}_1',
                  ejercicioId: item.ejercicio.id,
                  numeroSerie: 1,
                  repeticiones: 10,
                  pesoKg: 0,
                  descansoSegundos: 90,
                )
              ];

        for (final s in seriesAGuardar) {
          await txn.insert('rutina_ejercicio_series', {
            'id': '${rutina.id}_${item.ejercicio.id}_${s.numeroSerie}',
            'rutina_id': rutina.id,
            'ejercicio_id': item.ejercicio.id,
            'numero_serie': s.numeroSerie,
            'repeticiones': s.repeticiones,
            'peso_kg': s.pesoKg,
            'descanso_segundos': s.descansoSegundos,
          });
        }
      }
    });
    return rutina;
  }

  Future<void> eliminar(String id) async {
    final db = await _dbService.db;
    await db.transaction((txn) async {
      await txn.delete('rutina_ejercicio_series', where: 'rutina_id = ?', whereArgs: [id]);
      await txn.delete('rutina_ejercicios', where: 'rutina_id = ?', whereArgs: [id]);
      await txn.delete('rutinas', where: 'id = ?', whereArgs: [id]);
    });
  }
}
