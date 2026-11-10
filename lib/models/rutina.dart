import 'ejercicio.dart';
import 'serie_realizada.dart';

/// Configuración de un ejercicio dentro de una rutina con sus series planificadas.
class EjercicioEnRutina {
  final Ejercicio ejercicio;
  List<SerieRealizada> series;

  EjercicioEnRutina({
    required this.ejercicio,
    List<SerieRealizada>? series,
  }) : series = (series != null && series.isNotEmpty)
            ? series
            : [
                SerieRealizada(
                  id: 's1_${ejercicio.id}',
                  ejercicioId: ejercicio.id,
                  numeroSerie: 1,
                  repeticiones: 10,
                  pesoKg: 0,
                  descansoSegundos: 90,
                ),
                SerieRealizada(
                  id: 's2_${ejercicio.id}',
                  ejercicioId: ejercicio.id,
                  numeroSerie: 2,
                  repeticiones: 10,
                  pesoKg: 0,
                  descansoSegundos: 90,
                ),
                SerieRealizada(
                  id: 's3_${ejercicio.id}',
                  ejercicioId: ejercicio.id,
                  numeroSerie: 3,
                  repeticiones: 10,
                  pesoKg: 0,
                  descansoSegundos: 90,
                ),
              ];

  int get numeroSeries => series.length;

  EjercicioEnRutina copyWith({
    Ejercicio? ejercicio,
    List<SerieRealizada>? series,
  }) {
    return EjercicioEnRutina(
      ejercicio: ejercicio ?? this.ejercicio,
      series: series ?? List.from(this.series),
    );
  }
}

/// Plantilla de rutina compuesta por múltiples ejercicios configurados con sus series.
class Rutina {
  final String id;
  final String personaId;
  String nombre;
  List<EjercicioEnRutina> ejerciciosConfigurados;
  String? imagenUrl;

  Rutina({
    required this.id,
    required this.personaId,
    required this.nombre,
    List<EjercicioEnRutina>? ejerciciosConfigurados,
    List<Ejercicio>? ejercicios,
    this.imagenUrl,
  }) : ejerciciosConfigurados = ejerciciosConfigurados ??
            (ejercicios ?? [])
                .map((e) => EjercicioEnRutina(ejercicio: e))
                .toList();

  List<Ejercicio> get ejercicios =>
      ejerciciosConfigurados.map((e) => e.ejercicio).toList();

  set ejercicios(List<Ejercicio> nuevosEjercicios) {
    ejerciciosConfigurados =
        nuevosEjercicios.map((e) => EjercicioEnRutina(ejercicio: e)).toList();
  }

  int get numeroDeEjercicios => ejerciciosConfigurados.length;

  factory Rutina.fromJson(Map<String, dynamic> json) {
    return Rutina(
      id: json['id'].toString(),
      personaId: (json['person_id'] ?? '').toString(),
      nombre: json['name'] ?? '',
      ejercicios: (json['exercises'] as List<dynamic>? ?? [])
          .map((e) => Ejercicio.fromJson(e))
          .toList(),
      imagenUrl: json['image_url'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'person_id': personaId,
      'name': nombre,
      'exercise_ids': ejercicios.map((e) => e.id).toList(),
    };
  }
}
