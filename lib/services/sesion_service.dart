import '../data/db_seeder.dart';
import '../data/mock_data.dart';
import '../models/ejercicio_en_sesion.dart';
import '../models/serie_realizada.dart';
import '../models/sesion_entrenamiento.dart';
import 'ejercicio_service.dart';
import 'local_database_service.dart';

/// Servicio local para administrar las Sesiones de Entrenamiento.
class SesionService {
  final LocalDatabaseService _dbService = LocalDatabaseService();
  final EjercicioService _ejercicioService = EjercicioService();

  Future<List<SesionEntrenamiento>> obtenerTodas(String personaId) async {
    final db = await _dbService.db;
    
    var maps = await db.query(
      'sesiones_entrenamiento',
      where: 'persona_id = ?',
      whereArgs: [personaId],
      orderBy: 'fecha DESC',
    );

    if (maps.isEmpty) {
      maps = await db.query('sesiones_entrenamiento', orderBy: 'fecha DESC');
    }

    if (maps.isEmpty) {
      await DbSeeder.seedIfEmpty();
      maps = await db.query(
        'sesiones_entrenamiento',
        where: 'persona_id = ?',
        whereArgs: [personaId],
        orderBy: 'fecha DESC',
      );
      if (maps.isEmpty) {
        maps = await db.query('sesiones_entrenamiento', orderBy: 'fecha DESC');
      }
    }

    if (maps.isEmpty) {
      return MockData.sesiones;
    }

    return _mapearSesionesDesdeDb(maps);
  }

  Future<List<DateTime>> obtenerFechasEntrenamiento(String personaId) async {
    final db = await _dbService.db;
    final maps = await db.query(
      'sesiones_entrenamiento',
      columns: ['fecha'],
      where: 'persona_id = ?',
      whereArgs: [personaId],
      orderBy: 'fecha DESC',
    );
    if (maps.isEmpty) {
      return MockData.sesiones.map((s) => s.fecha).toList();
    }
    return maps.map((m) => DateTime.parse(m['fecha'] as String)).toList();
  }

  Future<List<SesionEntrenamiento>> obtenerRecientes(String personaId, int limit) async {
    final db = await _dbService.db;
    final maps = await db.query(
      'sesiones_entrenamiento',
      where: 'persona_id = ?',
      whereArgs: [personaId],
      orderBy: 'fecha DESC',
      limit: limit,
    );
    if (maps.isEmpty) {
      return MockData.sesiones.take(limit).toList();
    }
    return _mapearSesionesDesdeDb(maps);
  }

  Future<List<SesionEntrenamiento>> obtenerParaMes(String personaId, int year, int month) async {
    final db = await _dbService.db;
    final startDate = DateTime(year, month, 1).toIso8601String();
    final endDate = DateTime(year, month + 1, 1).toIso8601String(); // Exclusive

    final maps = await db.query(
      'sesiones_entrenamiento',
      where: 'persona_id = ? AND fecha >= ? AND fecha < ?',
      whereArgs: [personaId, startDate, endDate],
      orderBy: 'fecha DESC',
    );

    if (maps.isEmpty) {
      return MockData.sesiones.where((s) => s.fecha.year == year && s.fecha.month == month).toList();
    }
    return _mapearSesionesDesdeDb(maps);
  }

  Future<List<SesionEntrenamiento>> _mapearSesionesDesdeDb(List<Map<String, Object?>> maps) async {
    final db = await _dbService.db;

    // BATCH LOADING (Optimized N+1)
    // 1. Get all Sesion IDs
    final sesionIds = maps.map((m) => m['id'] as String).toList();
    if (sesionIds.isEmpty) return [];

    // 2. Query all sesion_ejercicios for these sessions
    final placeholders = List.filled(sesionIds.length, '?').join(',');
    final ejMaps = await db.query(
      'sesion_ejercicios',
      where: 'sesion_id IN ($placeholders)',
      whereArgs: sesionIds,
      orderBy: 'orden ASC',
    );

    final esIds = ejMaps.map((m) => m['id'] as String).toList();
    
    // 3. Query all series for these sesion_ejercicios
    List<Map<String, Object?>> seriesMaps = [];
    // SQLite limit for IN clause is 999. Chunking if necessary.
    for (int i = 0; i < esIds.length; i += 900) {
      final chunk = esIds.sublist(i, i + 900 > esIds.length ? esIds.length : i + 900);
      final chunkPlaceholders = List.filled(chunk.length, '?').join(',');
      final sMaps = await db.query(
        'series_realizadas',
        where: 'sesion_ejercicio_id IN ($chunkPlaceholders)',
        whereArgs: chunk,
        orderBy: 'numero_serie ASC',
      );
      seriesMaps.addAll(sMaps);
    }

    // 4. Group series by sesion_ejercicio_id (deduplicating by numero_serie)
    final seriesByEsId = <String, List<SerieRealizada>>{};
    for (final sm in seriesMaps) {
      final esId = sm['sesion_ejercicio_id'] as String;
      final numSerie = sm['numero_serie'] as int;
      final list = seriesByEsId.putIfAbsent(esId, () => []);
      if (!list.any((s) => s.numeroSerie == numSerie)) {
        list.add(SerieRealizada(
          id: sm['id'] as String,
          ejercicioId: sm['ejercicio_id'] as String,
          numeroSerie: numSerie,
          repeticiones: sm['repeticiones'] as int,
          pesoKg: (sm['peso_kg'] as num).toDouble(),
          rir: sm['rir'] as int?,
          descansoSegundos: sm['descanso_segundos'] as int? ?? 90,
        ));
      }
    }

    // 5. Query ALL ejercicios and map them
    final allEjercicios = await _ejercicioService.obtenerTodos();
    final ejerciciosById = {for (var e in allEjercicios) e.id: e};

    // 6. Group ejercicios by sesion_id (deduplicating by exercise ID)
    final ejerciciosBySesionId = <String, List<EjercicioEnSesion>>{};
    for (final em in ejMaps) {
      final sesionId = em['sesion_id'] as String;
      final esId = em['id'] as String;
      final ejId = em['ejercicio_id'] as String;

      final ejercicio = ejerciciosById[ejId];
      if (ejercicio != null) {
        final list = ejerciciosBySesionId.putIfAbsent(sesionId, () => []);
        if (!list.any((e) => e.ejercicio.id == ejId)) {
          final series = seriesByEsId[esId] ?? [];
          list.add(
            EjercicioEnSesion(
              id: esId,
              ejercicio: ejercicio,
              series: series,
            ),
          );
        }
      }
    }

    // 7. Assemble final result
    final List<SesionEntrenamiento> result = [];
    for (final m in maps) {
      final sesionId = m['id'] as String;
      final duracionSegs = m['duracion_segundos'] as int?;

      result.add(
        SesionEntrenamiento(
          id: sesionId,
          personaId: m['persona_id'] as String,
          rutinaId: m['rutina_id'] as String?,
          nombre: m['nombre'] as String?,
          fecha: DateTime.parse(m['fecha'] as String),
          ejercicios: ejerciciosBySesionId[sesionId] ?? [],
          duracionTotal: duracionSegs != null ? Duration(seconds: duracionSegs) : null,
        ),
      );
    }
    return result;
  }

  Future<SesionEntrenamiento?> obtenerUltimaSesionDeRutina(String rutinaId, {String personaId = '1'}) async {
    final todas = await obtenerTodas(personaId);
    final deEstaRutina = todas.where((s) => s.rutinaId == rutinaId).toList();
    if (deEstaRutina.isEmpty) return null;

    deEstaRutina.sort((a, b) => b.fecha.compareTo(a.fecha));
    return deEstaRutina.first;
  }

  Future<List<SesionEntrenamiento>> obtenerPorMes(
    String personaId,
    int anio,
    int mes,
  ) async {
    final todas = await obtenerTodas(personaId);
    return todas
        .where((s) => s.fecha.year == anio && s.fecha.month == mes)
        .toList();
  }

  Future<SesionEntrenamiento> obtenerPorId(String id) async {
    final db = await _dbService.db;
    var maps = await db.query(
      'sesiones_entrenamiento',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isEmpty) {
      await DbSeeder.seedIfEmpty();
      maps = await db.query(
        'sesiones_entrenamiento',
        where: 'id = ?',
        whereArgs: [id],
      );
    }

    if (maps.isNotEmpty) {
      final m = maps.first;
      final ejercicios = await _obtenerEjerciciosEnSesion(id);
      final duracionSegs = m['duracion_segundos'] as int?;

      return SesionEntrenamiento(
        id: id,
        personaId: m['persona_id'] as String,
        rutinaId: m['rutina_id'] as String?,
        nombre: m['nombre'] as String?,
        fecha: DateTime.parse(m['fecha'] as String),
        ejercicios: ejercicios,
        duracionTotal: duracionSegs != null ? Duration(seconds: duracionSegs) : null,
      );
    }

    return MockData.sesiones.firstWhere(
      (s) => s.id == id,
      orElse: () => MockData.sesiones.first,
    );
  }

  Future<List<EjercicioEnSesion>> _obtenerEjerciciosEnSesion(String sesionId) async {
    final db = await _dbService.db;
    final maps = await db.query(
      'sesion_ejercicios',
      where: 'sesion_id = ?',
      whereArgs: [sesionId],
      orderBy: 'orden ASC',
    );

    final List<EjercicioEnSesion> list = [];
    for (final m in maps) {
      final esId = m['id'] as String;
      final ejId = m['ejercicio_id'] as String;

      try {
        final ejercicio = await _ejercicioService.obtenerPorId(ejId);
        final series = await _obtenerSeriesRealizadas(esId);
        list.add(
          EjercicioEnSesion(
            id: esId,
            ejercicio: ejercicio,
            series: series,
          ),
        );
      } catch (_) {}
    }
    return list;
  }

  Future<List<SerieRealizada>> _obtenerSeriesRealizadas(String sesionEjercicioId) async {
    final db = await _dbService.db;
    final maps = await db.query(
      'series_realizadas',
      where: 'sesion_ejercicio_id = ?',
      whereArgs: [sesionEjercicioId],
      orderBy: 'numero_serie ASC',
    );

    final List<SerieRealizada> series = [];
    for (final m in maps) {
      final numSerie = m['numero_serie'] as int;
      if (!series.any((s) => s.numeroSerie == numSerie)) {
        series.add(
          SerieRealizada(
            id: m['id'] as String,
            ejercicioId: m['ejercicio_id'] as String,
            numeroSerie: numSerie,
            repeticiones: m['repeticiones'] as int,
            pesoKg: (m['peso_kg'] as num).toDouble(),
            rir: m['rir'] as int?,
            descansoSegundos: m['descanso_segundos'] as int? ?? 90,
          ),
        );
      }
    }
    return series;
  }

  Future<SesionEntrenamiento> crear(SesionEntrenamiento sesion) async {
    final db = await _dbService.db;
    await db.transaction((txn) async {
      await txn.insert('sesiones_entrenamiento', {
        'id': sesion.id,
        'persona_id': sesion.personaId,
        'rutina_id': sesion.rutinaId,
        'nombre': sesion.nombre,
        'fecha': sesion.fecha.toIso8601String(),
        'duracion_segundos': sesion.duracionTotal?.inSeconds,
      });

      for (int i = 0; i < sesion.ejercicios.length; i++) {
        final es = sesion.ejercicios[i];
        await txn.insert('sesion_ejercicios', {
          'id': es.id,
          'sesion_id': sesion.id,
          'ejercicio_id': es.ejercicio.id,
          'orden': i + 1,
        });

        for (final sr in es.series) {
          await txn.insert('series_realizadas', {
            'id': sr.id,
            'sesion_ejercicio_id': es.id,
            'ejercicio_id': sr.ejercicioId,
            'numero_serie': sr.numeroSerie,
            'repeticiones': sr.repeticiones,
            'peso_kg': sr.pesoKg,
            'rir': sr.rir,
            'descanso_segundos': sr.descansoSegundos,
          });
        }
      }
    });
    return sesion;
  }

  Future<SesionEntrenamiento> actualizar(SesionEntrenamiento sesion) async {
    await eliminar(sesion.id);
    return await crear(sesion);
  }

  Future<void> eliminar(String id) async {
    final db = await _dbService.db;
    await db.transaction((txn) async {
      final ejMaps = await txn.query(
        'sesion_ejercicios',
        columns: ['id'],
        where: 'sesion_id = ?',
        whereArgs: [id],
      );

      for (final m in ejMaps) {
        final esId = m['id'] as String;
        await txn.delete('series_realizadas', where: 'sesion_ejercicio_id = ?', whereArgs: [esId]);
      }

      await txn.delete('sesion_ejercicios', where: 'sesion_id = ?', whereArgs: [id]);
      await txn.delete('sesiones_entrenamiento', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<RegistroEjercicioEvolucion>> obtenerHistorialEjercicio(String ejercicioId, {String personaId = '1'}) async {
    final sesiones = await obtenerTodas(personaId);
    final List<RegistroEjercicioEvolucion> result = [];

    for (final sesion in sesiones) {
      final ejEnSesion = sesion.ejercicios.where((e) => e.ejercicio.id == ejercicioId);
      if (ejEnSesion.isNotEmpty) {
        for (final es in ejEnSesion) {
          if (es.series.isNotEmpty) {
            double pesoMax = 0;
            int repsTotal = 0;
            final factor = es.ejercicio.factorMultiplicadorPeso;
            for (final s in es.series) {
              final pesoReal = s.pesoKg * factor;
              if (pesoReal > pesoMax) {
                pesoMax = pesoReal;
              }
              repsTotal += s.repeticiones;
            }

            result.add(
              RegistroEjercicioEvolucion(
                fecha: sesion.fecha,
                rutinaId: sesion.rutinaId,
                nombreRutina: sesion.nombre ?? 'Entrenamiento Libre',
                pesoMaximo: pesoMax,
                totalRepeticiones: repsTotal,
                totalSeries: es.series.length,
                series: es.series,
                factorMultiplicadorPeso: factor,
              ),
            );
          }
        }
      }
    }

    // Ordenar cronológicamente (más antiguo primero para la gráfica)
    result.sort((a, b) => a.fecha.compareTo(b.fecha));
    return result;
  }

  Future<Map<String, int>> obtenerConteoUsoEjercicios({String personaId = '1'}) async {
    final sesiones = await obtenerTodas(personaId);
    final Map<String, int> conteo = {};
    for (final s in sesiones) {
      for (final es in s.ejercicios) {
        conteo[es.ejercicio.id] = (conteo[es.ejercicio.id] ?? 0) + 1;
      }
    }
    return conteo;
  }

  Future<RegistroEjercicioEvolucion?> obtenerUltimoRegistroDeEjercicio(String ejercicioId, {String personaId = '1'}) async {
    final historial = await obtenerHistorialEjercicio(ejercicioId, personaId: personaId);
    if (historial.isEmpty) return null;
    return historial.last;
  }
}

/// Modelo de datos para la evolución del peso e historial de un ejercicio por fechas y rutina.
class RegistroEjercicioEvolucion {
  final DateTime fecha;
  final String? rutinaId;
  final String nombreRutina;
  final double pesoMaximo;
  final int totalRepeticiones;
  final int totalSeries;
  final List<SerieRealizada> series;
  final double factorMultiplicadorPeso;

  double get pesoMedio {
    if (series.isEmpty) return 0;
    final total = series.fold<double>(0, (sum, s) => sum + (s.pesoKg * factorMultiplicadorPeso));
    return total / series.length;
  }

  RegistroEjercicioEvolucion({
    required this.fecha,
    this.rutinaId,
    required this.nombreRutina,
    required this.pesoMaximo,
    required this.totalRepeticiones,
    required this.totalSeries,
    required this.series,
    this.factorMultiplicadorPeso = 1.0,
  });



}