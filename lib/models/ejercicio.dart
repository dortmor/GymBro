enum TipoMovimiento { unilateral, bilateral }

extension TipoMovimientoApi on TipoMovimiento {
  String get valorApi => name;

  String get etiqueta {
    switch (this) {
      case TipoMovimiento.unilateral:
        return 'Unilateral';
      case TipoMovimiento.bilateral:
        return 'Bilateral';
    }
  }

  static TipoMovimiento desdeApi(String? valor) {
    return valor == 'unilateral' ? TipoMovimiento.unilateral : TipoMovimiento.bilateral;
  }
}

enum Equipamiento { maquina, polea, mancuerna, barra, corporal }

extension EquipamientoApi on Equipamiento {
  String get valorApi => name;

  String get etiqueta {
    switch (this) {
      case Equipamiento.maquina:
        return 'Máquina';
      case Equipamiento.polea:
        return 'Polea';
      case Equipamiento.mancuerna:
        return 'Mancuerna';
      case Equipamiento.barra:
        return 'Barra';
      case Equipamiento.corporal:
        return 'Corporal';
    }
  }

  static Equipamiento desdeApi(String? valor) {
    switch (valor?.toLowerCase()) {
      case 'maquina':
        return Equipamiento.maquina;
      case 'polea':
        return Equipamiento.polea;
      case 'mancuerna':
        return Equipamiento.mancuerna;
      case 'barra':
        return Equipamiento.barra;
      case 'corporal':
      case 'peso_corporal':
        return Equipamiento.corporal;
      default:
        return Equipamiento.maquina;
    }
  }
}

/// Catálogo de ejercicios (pantalla "Selección de ejercicios").
class Ejercicio {
  final String id;
  String nombre;
  String descripcion;
  double romCm; // rango de movimiento, usado para trabajo mecánico
  TipoMovimiento tipoMovimiento;
  Equipamiento equipamiento;
  List<String> musculosImplicados; // ["Pecho", "Tríceps"]
  String? imagenUrl;
  bool esPesoDoble;

  Ejercicio({
    required this.id,
    required this.nombre,
    required this.descripcion,
    required this.romCm,
    required this.tipoMovimiento,
    this.equipamiento = Equipamiento.maquina,
    required this.musculosImplicados,
    this.imagenUrl,
    bool? esPesoDoble,
    bool? es_peso_doble,
  }) : esPesoDoble = esPesoDoble ?? es_peso_doble ?? false;

  double get factorMultiplicadorPeso => esPesoDoble ? 2.0 : 1.0;

  /// Grupo muscular principal, usado para los filtros tipo chip
  /// de la pantalla de selección de ejercicios.
  String get grupoPrincipal =>
      musculosImplicados.isNotEmpty ? musculosImplicados.first : 'General';

  /// Obtiene la ruta del asset de imagen para el ejercicio.
  String get assetPath {
    if (imagenUrl != null && imagenUrl!.isNotEmpty) {
      return imagenUrl!;
    }
    final nombreLimpio = nombre
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ñ', 'n')
        .replaceAll(RegExp(r'[^a-z0-9_]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    return 'assets/ejercicios/$nombreLimpio.png';
  }

  /// Obtiene la ruta del asset de imagen para un grupo muscular especifico,
  /// normalizando tildes y caracteres especiales.
  static String getGrupoMuscularAssetPath(String musculo) {
    final norm = musculo
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ñ', 'n');
    if (norm == 'hombro posterior') return 'assets/grupos_musculares/hombro_posterior.png';
    return 'assets/grupos_musculares/$norm.png';
  }

  factory Ejercicio.fromJson(Map<String, dynamic> json) {
    return Ejercicio(
      id: json['id'].toString(),
      nombre: json['name'] ?? json['nombre'] ?? '',
      descripcion: json['description'] ?? json['descripcion'] ?? '',
      romCm: (json['rom_cm'] ?? json['romCm'] ?? 0).toDouble(),
      tipoMovimiento: TipoMovimientoApi.desdeApi(json['movement_type'] ?? json['tipo_movimiento']),
      equipamiento: EquipamientoApi.desdeApi(json['equipment'] ?? json['equipamiento']),
      musculosImplicados: (json['muscle_groups'] ?? json['musculos_implicados'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      imagenUrl: json['image_url'] ?? json['imagen_url'],
      esPesoDoble: json['es_peso_doble'] == true || json['is_double_weight'] == true || json['es_peso_doble'] == 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': nombre,
      'description': descripcion,
      'rom_cm': romCm,
      'movement_type': tipoMovimiento.valorApi,
      'equipment': equipamiento.valorApi,
      'muscle_groups': musculosImplicados,
      'image_url': imagenUrl,
      'es_peso_doble': esPesoDoble,
    };
  }
}
