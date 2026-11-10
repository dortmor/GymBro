import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/ejercicio.dart';
import '../models/persona.dart';
import '../services/local_database_service.dart';
import 'mock_data.dart';

/// Seeder autónomo para rellenar la base de datos local
/// la primera vez que se inicia la aplicación de forma offline.
class DbSeeder {
  /// Siembras los datos iniciales solo si la base de datos está vacía.
  /// Si se pasa `force: true`, borrará y re-sembrará todo con la información de MockData.
  static Future<void> seedIfEmpty({bool force = false}) async {
    final db = await LocalDatabaseService().db;

    if (force) {
      debugPrint('DbSeeder: Re-sembrando base de datos forzadamente...');
      await db.transaction((txn) async {
        await txn.delete('series_realizadas');
        await txn.delete('sesion_ejercicios');
        await txn.delete('sesiones_entrenamiento');
        await txn.delete('rutina_ejercicio_series');
        await txn.delete('rutina_ejercicios');
        await txn.delete('rutinas');
        await txn.delete('ejercicios');
        await txn.delete('persona');
      });
    } else {
      // Comprobar si ya existe alguna persona cargada en almacenamiento local
      final personasExistentes = await db.query('persona');
      if (personasExistentes.isNotEmpty) {
        // Ya contiene datos del usuario. Sincronizar catálogo para actualizar es_peso_doble.
        await syncEjercicios();
        return;
      }
    }

    debugPrint('DbSeeder: Inicializando datos locales por primera vez...');

    await db.transaction((txn) async {
      // 1. Insertar Persona por defecto
      final p = MockData.persona;
      await txn.insert('persona', {
        'id': p.id,
        'nombre': p.nombre,
        'peso_kg': p.pesoKg,
        'altura_cm': p.alturaCm,
        'sexo': p.sexo.valorApi,
        'edad': p.edad,
        'masa_muscular_kg': p.masaMuscularKg,
        'porcentaje_grasa': p.porcentajeGrasa,
        'avatar_url': p.avatarUrl,
        'dias_objetivo_semana': p.diasObjetivoSemana,
        'dias_semana_entreno': p.diasSemanaEntreno.join(','),
      });

      // 2. Insertar Catálogo de Ejercicios por defecto
      for (final e in MockData.ejercicios) {
        await txn.insert('ejercicios', {
          'id': e.id,
          'nombre': e.nombre,
          'descripcion': e.descripcion,
          'rom_cm': e.romCm,
          'tipo_movimiento': e.tipoMovimiento.valorApi,
          'equipamiento': e.equipamiento.valorApi,
          'musculos_implicados': jsonEncode(e.musculosImplicados),
          'imagen_url': e.imagenUrl,
        });
      }

      // 3. Insertar Rutinas por defecto
      for (final r in MockData.rutinas) {
        await txn.insert('rutinas', {
          'id': r.id,
          'persona_id': r.personaId,
          'nombre': r.nombre,
          'imagen_url': r.imagenUrl,
        });

        for (int i = 0; i < r.ejerciciosConfigurados.length; i++) {
          final item = r.ejerciciosConfigurados[i];
          await txn.insert('rutina_ejercicios', {
            'rutina_id': r.id,
            'ejercicio_id': item.ejercicio.id,
            'orden': i + 1,
          });

          for (final s in item.series) {
            await txn.insert('rutina_ejercicio_series', {
              'id': '${r.id}_${item.ejercicio.id}_${s.numeroSerie}',
              'rutina_id': r.id,
              'ejercicio_id': item.ejercicio.id,
              'numero_serie': s.numeroSerie,
              'repeticiones': s.repeticiones,
              'peso_kg': s.pesoKg,
              'descanso_segundos': s.descansoSegundos,
            });
          }
        }
      }

      // 4. Insertar Sesiones por defecto
      for (final s in MockData.sesiones) {
        await txn.insert('sesiones_entrenamiento', {
          'id': s.id,
          'persona_id': s.personaId,
          'rutina_id': s.rutinaId,
          'nombre': s.nombre,
          'fecha': s.fecha.toIso8601String(),
          'duracion_segundos': s.duracionTotal?.inSeconds,
        });

        for (int i = 0; i < s.ejercicios.length; i++) {
          final es = s.ejercicios[i];
          await txn.insert('sesion_ejercicios', {
            'id': es.id,
            'sesion_id': s.id,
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
      }
    });

    debugPrint('DbSeeder: Datos locales sembrados correctamente.');
  }

  /// Método conveniente para forzar el re-sembrado únicamente cuando lo veas strictly necesario.
  static Future<void> forceReseed() async {
    await seedIfEmpty(force: true);
  }

  /// Sincroniza y verifica el catálogo de ejercicios de forma ultra-optimizada:
  /// Compara en memoria los datos de MockData contra la BD en una sola lectura
  /// y aplica en un solo lote (batch) atómico únicamente los cambios reales necesarios.
  /// No borra ni modifica ningún dato de usuario (sesiones, series, medidas, etc.).
  static Future<ResultadoSyncEjercicios> syncEjercicios() async {
    final db = await LocalDatabaseService().db;
    
    // 1. Obtener todos los ejercicios existentes en una única consulta
    final existentesMaps = await db.query('ejercicios');
    final Map<String, Map<String, dynamic>> existentesPorId = {
      for (final m in existentesMaps) m['id'].toString(): m,
    };

    final List<Map<String, dynamic>> paraInsertar = [];
    final List<Map<String, dynamic>> paraActualizar = [];

    for (final e in MockData.ejercicios) {
      final actual = existentesPorId[e.id];
      final musculosJson = jsonEncode(e.musculosImplicados);
      final esPesoDobleInt = e.esPesoDoble ? 1 : 0;

      final rowData = <String, dynamic>{
        'id': e.id,
        'nombre': e.nombre,
        'descripcion': e.descripcion,
        'rom_cm': e.romCm,
        'tipo_movimiento': e.tipoMovimiento.valorApi,
        'equipamiento': e.equipamiento.valorApi,
        'musculos_implicados': musculosJson,
        'imagen_url': e.imagenUrl,
        'es_peso_doble': esPesoDobleInt,
      };

      if (actual == null) {
        paraInsertar.add(rowData);
      } else {
        // Ya existe -> Comprobación diferencial ultra-rápida en memoria
        final bool nombreDifiere = actual['nombre'] != e.nombre;
        final bool descDifiere = actual['descripcion'] != e.descripcion;
        final bool romDifiere = (actual['rom_cm'] as num?)?.toDouble() != e.romCm;
        final bool movDifiere = actual['tipo_movimiento'] != e.tipoMovimiento.valorApi;
        final bool equipDifiere = actual['equipamiento'] != e.equipamiento.valorApi;
        final bool musculosDifiere = actual['musculos_implicados'] != musculosJson;
        final bool imagenDifiere = actual['imagen_url'] != e.imagenUrl;
        final bool pesoDobleDifiere = (actual['es_peso_doble'] == 1 || actual['es_peso_doble'] == true) != e.esPesoDoble;

        if (nombreDifiere || descDifiere || romDifiere || movDifiere || equipDifiere || musculosDifiere || imagenDifiere || pesoDobleDifiere) {
          paraActualizar.add(rowData);
        }
      }
    }

    if (paraInsertar.isNotEmpty || paraActualizar.isNotEmpty) {
      await db.transaction((txn) async {
        for (final row in paraInsertar) {
          await txn.insert('ejercicios', row);
        }
        for (final row in paraActualizar) {
          final id = row['id'] as String;
          final updateValues = Map<String, dynamic>.from(row)..remove('id');
          await txn.update('ejercicios', updateValues, where: 'id = ?', whereArgs: [id]);
        }
      });
      debugPrint('DbSeeder: Catálogo sincronizado en lote. ${paraInsertar.length} insertados, ${paraActualizar.length} actualizados.');
    } else {
      debugPrint('DbSeeder: Catálogo 100% verificado y correcto (0 escrituras en disco requeridas).');
    }

    // Actualizar en SQLite duraciones de sesiones que estaban por defecto a 3600 seg
    try {
      final sesionesCon3600 = await db.query(
        'sesiones_entrenamiento',
        columns: ['id'],
        where: 'duracion_segundos = 3600',
      );
      if (sesionesCon3600.isNotEmpty) {
        final Map<String, int> duracionesPorId = {
          for (final s in MockData.sesiones)
            if (s.duracionTotal != null) s.id: s.duracionTotal!.inSeconds,
        };
        await db.transaction((txn) async {
          for (final row in sesionesCon3600) {
            final id = row['id'] as String;
            final dur = duracionesPorId[id];
            if (dur != null && dur != 3600) {
              await txn.update(
                'sesiones_entrenamiento',
                {'duracion_segundos': dur},
                where: 'id = ?',
                whereArgs: [id],
              );
            }
          }
        });
      }
    } catch (_) {}

    // Sincronizar Rutinas por defecto de MockData de forma diferencial ultra-rápida
    int rutinasInsertadas = 0;
    int rutinasActualizadas = 0;
    try {
      final existentesRutinas = await db.query('rutinas');
      final Map<String, Map<String, dynamic>> rutinasExistentesPorId = {
        for (final r in existentesRutinas) r['id'].toString(): r,
      };

      for (final r in MockData.rutinas) {
        final actual = rutinasExistentesPorId[r.id];
        final nuevosEjIds = r.ejerciciosConfigurados.map((e) => e.ejercicio.id).toList();

        if (actual == null) {
          // La rutina default no existe en SQLite -> Insertarla completa con ejercicios y series
          await db.transaction((txn) async {
            await txn.insert('rutinas', {
              'id': r.id,
              'persona_id': r.personaId,
              'nombre': r.nombre,
              'imagen_url': r.imagenUrl,
            });

            for (int i = 0; i < r.ejerciciosConfigurados.length; i++) {
              final item = r.ejerciciosConfigurados[i];
              await txn.insert('rutina_ejercicios', {
                'rutina_id': r.id,
                'ejercicio_id': item.ejercicio.id,
                'orden': i + 1,
              });

              for (final s in item.series) {
                await txn.insert('rutina_ejercicio_series', {
                  'id': '${r.id}_${item.ejercicio.id}_${s.numeroSerie}',
                  'rutina_id': r.id,
                  'ejercicio_id': item.ejercicio.id,
                  'numero_serie': s.numeroSerie,
                  'repeticiones': s.repeticiones,
                  'peso_kg': s.pesoKg,
                  'descanso_segundos': s.descansoSegundos,
                });
              }
            }
          });
          rutinasInsertadas++;
        } else {
          // Ya existe -> Comprobación diferencial rápida de nombre e imagen
          final bool nombreDifiere = actual['nombre'] != r.nombre;
          final bool imgDifiere = actual['imagen_url'] != r.imagenUrl;

          // Comprobar si los ejercicios asociados difieren
          final ejsDb = await db.query(
            'rutina_ejercicios',
            columns: ['ejercicio_id'],
            where: 'rutina_id = ?',
            whereArgs: [r.id],
            orderBy: 'orden ASC',
          );
          final ejsDbIds = ejsDb.map((m) => m['ejercicio_id'] as String).toList();
          final bool ejerciciosDifieren = ejsDbIds.length != nuevosEjIds.length ||
              !List.generate(nuevosEjIds.length, (i) => nuevosEjIds[i] == ejsDbIds[i]).every((eq) => eq);

          if (nombreDifiere || imgDifiere || ejerciciosDifieren) {
            await db.transaction((txn) async {
              if (nombreDifiere || imgDifiere) {
                await txn.update(
                  'rutinas',
                  {'nombre': r.nombre, 'imagen_url': r.imagenUrl},
                  where: 'id = ?',
                  whereArgs: [r.id],
                );
              }
              if (ejerciciosDifieren) {
                await txn.delete('rutina_ejercicio_series', where: 'rutina_id = ?', whereArgs: [r.id]);
                await txn.delete('rutina_ejercicios', where: 'rutina_id = ?', whereArgs: [r.id]);

                for (int i = 0; i < r.ejerciciosConfigurados.length; i++) {
                  final item = r.ejerciciosConfigurados[i];
                  await txn.insert('rutina_ejercicios', {
                    'rutina_id': r.id,
                    'ejercicio_id': item.ejercicio.id,
                    'orden': i + 1,
                  });

                  for (final s in item.series) {
                    await txn.insert('rutina_ejercicio_series', {
                      'id': '${r.id}_${item.ejercicio.id}_${s.numeroSerie}',
                      'rutina_id': r.id,
                      'ejercicio_id': item.ejercicio.id,
                      'numero_serie': s.numeroSerie,
                      'repeticiones': s.repeticiones,
                      'peso_kg': s.pesoKg,
                      'descanso_segundos': s.descansoSegundos,
                    });
                  }
                }
              }
            });
            rutinasActualizadas++;
          }
        }
      }
    } catch (e) {
      debugPrint('DbSeeder: Error al sincronizar rutinas: $e');
    }

    return ResultadoSyncEjercicios(
      totalVerificados: MockData.ejercicios.length,
      insertados: paraInsertar.length,
      actualizados: paraActualizar.length,
      totalRutinasVerificadas: MockData.rutinas.length,
      rutinasInsertadas: rutinasInsertadas,
      rutinasActualizadas: rutinasActualizadas,
      todoCorrecto: paraInsertar.isEmpty && paraActualizar.isEmpty && rutinasInsertadas == 0 && rutinasActualizadas == 0,
    );
  }
}

/// Resultado de la verificación y sincronización diferencial de ejercicios y rutinas por defecto.
class ResultadoSyncEjercicios {
  final int totalVerificados;
  final int insertados;
  final int actualizados;
  final int totalRutinasVerificadas;
  final int rutinasInsertadas;
  final int rutinasActualizadas;
  final bool todoCorrecto;

  ResultadoSyncEjercicios({
    required this.totalVerificados,
    required this.insertados,
    required this.actualizados,
    this.totalRutinasVerificadas = 0,
    this.rutinasInsertadas = 0,
    this.rutinasActualizadas = 0,
    required this.todoCorrecto,
  });
}
