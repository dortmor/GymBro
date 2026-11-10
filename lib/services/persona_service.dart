import '../data/db_seeder.dart';
import '../data/mock_data.dart';
import '../models/persona.dart';
import 'local_database_service.dart';

/// Servicio de almacenamiento local para el Perfil (Persona).
class PersonaService {
  final LocalDatabaseService _dbService = LocalDatabaseService();

  Persona _mapPersona(Map<String, dynamic> map) {
    List<int> parseDias(dynamic val) {
      if (val is List) return val.map((e) => int.parse(e.toString())).toList();
      if (val is String && val.isNotEmpty) {
        return val.split(',').map((e) => int.tryParse(e.trim()) ?? 1).toList();
      }
      return [1, 3, 5];
    }

    return Persona(
      id: map['id'] as String,
      nombre: map['nombre'] as String,
      pesoKg: (map['peso_kg'] as num).toDouble(),
      alturaCm: (map['altura_cm'] as num).toDouble(),
      sexo: SexoApi.desdeApi(map['sexo'] as String?),
      edad: map['edad'] as int,
      masaMuscularKg: map['masa_muscular_kg'] != null ? (map['masa_muscular_kg'] as num).toDouble() : null,
      porcentajeGrasa: map['porcentaje_grasa'] != null ? (map['porcentaje_grasa'] as num).toDouble() : null,
      avatarUrl: map['avatar_url'] as String?,
      diasObjetivoSemana: map['dias_objetivo_semana'] != null ? map['dias_objetivo_semana'] as int : 4,
      diasSemanaEntreno: parseDias(map['dias_semana_entreno']),
    );
  }

  Future<Persona> obtener(String id) async {
    final db = await _dbService.db;
    
    // 1. Consultar si existe el perfil en el almacenamiento local
    var maps = await db.query(
      'persona',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isEmpty) {
      maps = await db.query('persona', limit: 1);
    }

    if (maps.isNotEmpty) {
      return _mapPersona(maps.first);
    }

    // 2. Si no hay ningún registro guardado, sembrar por primera vez y reintentar
    await DbSeeder.seedIfEmpty();
    maps = await db.query('persona', limit: 1);

    if (maps.isNotEmpty) {
      return _mapPersona(maps.first);
    }

    return MockData.persona;
  }

  Future<Persona> actualizar(Persona persona) async {
    final db = await _dbService.db;
    await db.update(
      'persona',
      {
        'nombre': persona.nombre,
        'peso_kg': persona.pesoKg,
        'altura_cm': persona.alturaCm,
        'sexo': persona.sexo.valorApi,
        'edad': persona.edad,
        'masa_muscular_kg': persona.masaMuscularKg,
        'porcentaje_grasa': persona.porcentajeGrasa,
        'avatar_url': persona.avatarUrl,
        'dias_objetivo_semana': persona.diasObjetivoSemana,
        'dias_semana_entreno': persona.diasSemanaEntreno.join(','),
      },
      where: 'id = ?',
      whereArgs: [persona.id],
    );
    return persona;
  }
}
