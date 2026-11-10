import 'ejercicio.dart';
import 'serie_realizada.dart';

/// Agrupa las series de un ejercicio concreto dentro de una sesión.
class EjercicioEnSesion {
  final String id;
  final Ejercicio ejercicio;
  final List<SerieRealizada> series;

  EjercicioEnSesion({
    required this.id,
    required this.ejercicio,
    required this.series,
  });

  double get tonelajeEjercicio =>
      series.fold(0.0, (acc, s) => acc + (s.tonelaje * ejercicio.factorMultiplicadorPeso));

  int get volumenEjercicio => series.length; // nº de series (volumen simple)

  factory EjercicioEnSesion.fromJson(Map<String, dynamic> json) {
    return EjercicioEnSesion(
      id: json['id'].toString(),
      ejercicio: Ejercicio.fromJson(json['exercise']),
      series: (json['performed_sets'] as List<dynamic>? ?? [])
          .map((s) => SerieRealizada.fromJson(s))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'exercise_id': ejercicio.id,
      'performed_sets_attributes': series.map((s) => s.toJson()).toList(),
    };
  }
}
