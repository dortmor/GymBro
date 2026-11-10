import 'ejercicio_en_sesion.dart';

/// La sesión completa: lo que ves en "Historial"
/// (p.ej. "DÍA DE PIERNA — 29/11/2024 — Total peso: 250kg").
class SesionEntrenamiento {
  final String id;
  final String personaId;
  DateTime fecha;
  String? nombre; // "DÍA DE PIERNA", "FULL BODY"
  String? rutinaId; // si viene de una plantilla prediseñada
  List<EjercicioEnSesion> ejercicios;
  Duration? duracionTotal;

  SesionEntrenamiento({
    required this.id,
    required this.personaId,
    required this.fecha,
    required this.ejercicios,
    this.nombre,
    this.rutinaId,
    this.duracionTotal,
  });

  double get tonelajeTotal =>
      ejercicios.fold(0.0, (acc, e) => acc + e.tonelajeEjercicio);

  int get volumenTotal =>
      ejercicios.fold(0, (acc, e) => acc + e.volumenEjercicio);

  factory SesionEntrenamiento.fromJson(Map<String, dynamic> json) {
    return SesionEntrenamiento(
      id: json['id'].toString(),
      personaId: (json['person_id'] ?? '').toString(),
      fecha: DateTime.parse(json['date']),
      nombre: json['name'],
      rutinaId: json['routine_id']?.toString(),
      ejercicios: (json['session_exercises'] as List<dynamic>? ?? [])
          .map((e) => EjercicioEnSesion.fromJson(e))
          .toList(),
      duracionTotal: json['duration_seconds'] != null
          ? Duration(seconds: json['duration_seconds'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'person_id': personaId,
      'routine_id': rutinaId,
      'name': nombre,
      'date': fecha.toIso8601String(),
      'duration_seconds': duracionTotal?.inSeconds,
      'session_exercises_attributes': ejercicios.map((e) => e.toJson()).toList(),
    };
  }
}
