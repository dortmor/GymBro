enum Sexo { hombre, mujer, otro }

extension SexoApi on Sexo {
  String get valorApi {
    switch (this) {
      case Sexo.hombre:
        return 'male';
      case Sexo.mujer:
        return 'female';
      case Sexo.otro:
        return 'other';
    }
  }

  static Sexo desdeApi(String? valor) {
    switch (valor) {
      case 'male':
        return Sexo.hombre;
      case 'female':
        return Sexo.mujer;
      default:
        return Sexo.otro;
    }
  }
}

/// Perfil del usuario. Se rellena en la pantalla de perfil.
class Persona {
  final String id;
  String nombre;
  double pesoKg;
  double alturaCm;
  Sexo sexo;
  int edad;
  double? masaMuscularKg;
  double? porcentajeGrasa;
  String? avatarUrl;
  int diasObjetivoSemana;
  List<int> diasSemanaEntreno;

  Persona({
    required this.id,
    required this.nombre,
    required this.pesoKg,
    required this.alturaCm,
    required this.sexo,
    required this.edad,
    this.masaMuscularKg,
    this.porcentajeGrasa,
    this.avatarUrl,
    this.diasObjetivoSemana = 4,
    List<int>? diasSemanaEntreno,
  }) : diasSemanaEntreno = diasSemanaEntreno ?? [1, 3, 5];

  double get imc => pesoKg / ((alturaCm / 100) * (alturaCm / 100));

  factory Persona.fromJson(Map<String, dynamic> json) {
    List<int> parseDias(dynamic val) {
      if (val is List) return val.map((e) => int.parse(e.toString())).toList();
      if (val is String && val.isNotEmpty) {
        return val.split(',').map((e) => int.tryParse(e.trim()) ?? 1).toList();
      }
      return [1, 3, 5];
    }

    return Persona(
      id: json['id'].toString(),
      nombre: json['name'] ?? json['nombre'] ?? '',
      pesoKg: (json['weight_kg'] ?? json['peso_kg'] ?? 0).toDouble(),
      alturaCm: (json['height_cm'] ?? json['altura_cm'] ?? 0).toDouble(),
      sexo: SexoApi.desdeApi(json['sex'] ?? json['sexo']),
      edad: json['age'] ?? json['edad'] ?? 0,
      masaMuscularKg: json['muscle_mass_kg']?.toDouble() ?? json['masa_muscular_kg']?.toDouble(),
      porcentajeGrasa: json['body_fat_pct']?.toDouble() ?? json['porcentaje_grasa']?.toDouble(),
      avatarUrl: json['avatar_url'],
      diasObjetivoSemana: json['dias_objetivo_semana'] ?? 4,
      diasSemanaEntreno: parseDias(json['dias_semana_entreno']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': nombre,
      'weight_kg': pesoKg,
      'height_cm': alturaCm,
      'sex': sexo.valorApi,
      'age': edad,
      'muscle_mass_kg': masaMuscularKg,
      'body_fat_pct': porcentajeGrasa,
      'avatar_url': avatarUrl,
      'dias_objetivo_semana': diasObjetivoSemana,
      'dias_semana_entreno': diasSemanaEntreno.join(','),
    };
  }

  Persona copyWith({
    String? nombre,
    double? pesoKg,
    double? alturaCm,
    double? masaMuscularKg,
    double? porcentajeGrasa,
    Sexo? sexo,
    int? edad,
    String? avatarUrl,
    int? diasObjetivoSemana,
    List<int>? diasSemanaEntreno,
  }) {
    return Persona(
      id: id,
      nombre: nombre ?? this.nombre,
      pesoKg: pesoKg ?? this.pesoKg,
      alturaCm: alturaCm ?? this.alturaCm,
      sexo: sexo ?? this.sexo,
      edad: edad ?? this.edad,
      masaMuscularKg: masaMuscularKg ?? this.masaMuscularKg,
      porcentajeGrasa: porcentajeGrasa ?? this.porcentajeGrasa,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      diasObjetivoSemana: diasObjetivoSemana ?? this.diasObjetivoSemana,
      diasSemanaEntreno: diasSemanaEntreno ?? this.diasSemanaEntreno,
    );
  }
}
