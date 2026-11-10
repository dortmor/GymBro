/// Una serie ejecutada dentro de una sesión
/// (equivale a tu campo "Entrenamiento" original: series, reps, peso, RIR, descanso).
class SerieRealizada {
  final String id;
  final String ejercicioId;
  int repeticiones;
  double pesoKg;
  int? rir; // Reps in Reserve
  int descansoSegundos;
  int numeroSerie; // orden dentro del ejercicio (1ª, 2ª, 3ª serie...)

  SerieRealizada({
    required this.id,
    required this.ejercicioId,
    required this.repeticiones,
    required this.pesoKg,
    required this.numeroSerie,
    this.rir,
    this.descansoSegundos = 90,
  });

  double get tonelaje => pesoKg * repeticiones;

  factory SerieRealizada.fromJson(Map<String, dynamic> json) {
    return SerieRealizada(
      id: json['id'].toString(),
      ejercicioId: (json['exercise_id'] ?? '').toString(),
      repeticiones: json['reps'] ?? 0,
      pesoKg: (json['weight_kg'] ?? 0).toDouble(),
      numeroSerie: json['set_number'] ?? 1,
      rir: json['rir'],
      descansoSegundos: json['rest_seconds'] ?? 90,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'set_number': numeroSerie,
      'reps': repeticiones,
      'weight_kg': pesoKg,
      'rir': rir,
      'rest_seconds': descansoSegundos,
    };
  }

  SerieRealizada copyWith({int? repeticiones, double? pesoKg, int? rir}) {
    return SerieRealizada(
      id: id,
      ejercicioId: ejercicioId,
      repeticiones: repeticiones ?? this.repeticiones,
      pesoKg: pesoKg ?? this.pesoKg,
      numeroSerie: numeroSerie,
      rir: rir ?? this.rir,
      descansoSegundos: descansoSegundos,
    );
  }
}
