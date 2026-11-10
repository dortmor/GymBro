class ReferenciaPeso {
  final String nombre;
  final double kg;
  final String emoji;
  const ReferenciaPeso(this.nombre, this.kg, this.emoji);
}

/// Traduce un peso levantado a un objeto/animal de la vida real,
/// para hacer la cifra más tangible en la interfaz (idea de mejora del brief).
class ComparadorPeso {
  static const List<ReferenciaPeso> _referencias = [
    ReferenciaPeso('un gato doméstico', 4, '🐈'),
    ReferenciaPeso('una maleta de viaje llena', 20, '🧳'),
    ReferenciaPeso('un perro Labrador adulto', 30, '🐕'),
    ReferenciaPeso('una bicicleta', 45, '🚲'),
    ReferenciaPeso('un león adulto', 60, '🦁'),
    ReferenciaPeso('un panda gigante', 100, '🐼'),
    ReferenciaPeso('un piano vertical', 200, '🎹'),
    ReferenciaPeso('un oso pardo', 300, '🐻'),
    ReferenciaPeso('un coche pequeño', 900, '🚗'),
  ];

  static ReferenciaPeso masCercana(double kg) {
    return _referencias.reduce(
      (a, b) => (kg - a.kg).abs() < (kg - b.kg).abs() ? a : b,
    );
  }

  static String comparar(double kg) {
    final ref = masCercana(kg);
    return '${ref.emoji} ¡Eso equivale a levantar ${ref.nombre}!';
  }
}
