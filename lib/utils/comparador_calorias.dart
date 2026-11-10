import 'dart:math';

class ReferenciaAlimento {
  final String nombre;
  final double kcal;
  final String emoji;
  const ReferenciaAlimento(this.nombre, this.kcal, this.emoji);
}

/// Traduce las calorías gastadas en una sesión a un alimento equivalente dinámico.
class ComparadorCalorias {
  static final Random _random = Random();

  /// Obtiene la lista de alimentos correspondientes al intervalo de calorías.
  /// Contiene intervalos de 10 en 10 kcal entre 150 y 250 kcal con 4 opciones dinámicas por rango.
  static List<ReferenciaAlimento> obtenerOpciones(double kcal) {
    if (kcal < 80) {
      return const [
        ReferenciaAlimento('un café con leche desnatada', 60, '☕'),
        ReferenciaAlimento('dos mandarinas dulces', 70, '🍊'),
        ReferenciaAlimento('una taza de té con una cucharadita de miel', 50, '🍵'),
        ReferenciaAlimento('un kiwi con un puñadito de arándanos', 65, '🥝'),
      ];
    } else if (kcal < 110) {
      return const [
        ReferenciaAlimento('un plátano mediano', 105, '🍌'),
        ReferenciaAlimento('un yogur natural desnatado', 90, '🥣'),
        ReferenciaAlimento('una manzana fuji crujiente', 95, '🍎'),
        ReferenciaAlimento('dos tortitas de maíz hinchado', 85, '🌽'),
      ];
    } else if (kcal < 130) {
      return const [
        ReferenciaAlimento('dos huevos cocidos medianos', 120, '🥚'),
        ReferenciaAlimento('una barrita ligera de cereales', 115, '🍫'),
        ReferenciaAlimento('una lata de atún claro al natural', 120, '🐟'),
        ReferenciaAlimento('un racimo pequeño de uvas frescas', 110, '🍇'),
      ];
    } else if (kcal < 150) {
      return const [
        ReferenciaAlimento('una lata de refresco clásico', 140, '🥤'),
        ReferenciaAlimento('un vaso de leche entera', 145, '🥛'),
        ReferenciaAlimento('dos tortitas de arroz con lonchas de pavo', 135, '🍘'),
        ReferenciaAlimento('una barrita de sésamo con miel', 140, '🍯'),
      ];
    } else if (kcal < 160) {
      // 150 - 160 kcal
      return const [
        ReferenciaAlimento('una barrita proteica crujiente', 155, '🍫'),
        ReferenciaAlimento('dos tostadas integrales con tomate rallado', 152, '🍞'),
        ReferenciaAlimento('un vaso de kéfir con semillas de chía', 155, '🥛'),
        ReferenciaAlimento('un puñadito de 25g de almendras crudas', 158, '🥜'),
      ];
    } else if (kcal < 170) {
      // 160 - 170 kcal
      return const [
        ReferenciaAlimento('una copa de vino tinto y unas aceitunas', 165, '🍷'),
        ReferenciaAlimento('un bol de avena con canela en agua', 162, '🥣'),
        ReferenciaAlimento('dos huevos revueltos con una pizca de aceite', 168, '🍳'),
        ReferenciaAlimento('una manzana asada con nueces picadas', 164, '🍎'),
      ];
    } else if (kcal < 180) {
      // 170 - 180 kcal
      return const [
        ReferenciaAlimento('un yogur griego con una cucharadita de miel', 175, '🍯'),
        ReferenciaAlimento('dos tortitas caseras de avena y clara', 172, '🥞'),
        ReferenciaAlimento('un batido cremoso de proteína con agua', 170, '🥤'),
        ReferenciaAlimento('una rebanada de pan de molde con pechuga de pavo', 178, '🥪'),
      ];
    } else if (kcal < 190) {
      // 180 - 190 kcal
      return const [
        ReferenciaAlimento('una bolsa pequeña de palomitas de maíz al punto de sal', 185, '🍿'),
        ReferenciaAlimento('30g de nueces de California seleccionadas', 188, '🌰'),
        ReferenciaAlimento('un café bombón con dos galletas María', 182, '☕'),
        ReferenciaAlimento('una tostada de pan de centeno con aguacate', 186, '🥑'),
      ];
    } else if (kcal < 200) {
      // 190 - 200 kcal
      return const [
        ReferenciaAlimento('una ración de jamón ibérico con colines', 195, '🥓'),
        ReferenciaAlimento('un sándwich vegetal sencillo con lechuga y tomate', 192, '🥪'),
        ReferenciaAlimento('un dónut clásico glaseado pequeño', 198, '🍩'),
        ReferenciaAlimento('un bol de yogur de soja con granola crujiente', 194, '🥣'),
      ];
    } else if (kcal < 210) {
      // 200 - 210 kcal
      return const [
        ReferenciaAlimento('una empanadilla de atún y tomate al horno', 205, '🥟'),
        ReferenciaAlimento('un tercio de cerveza con un puñado de chips', 208, '🍺'),
        ReferenciaAlimento('dos plátanos maduros medianos', 202, '🍌'),
        ReferenciaAlimento('40g de queso curado manchego con picos', 206, '🧀'),
      ];
    } else if (kcal < 220) {
      // 210 - 220 kcal
      return const [
        ReferenciaAlimento('una porción de tarta de zanahoria casera', 215, '🥕'),
        ReferenciaAlimento('una taza de chocolate caliente espeso', 218, '☕'),
        ReferenciaAlimento('dos galletas artesanales con chips de chocolate', 212, '🍪'),
        ReferenciaAlimento('una tostada de pan de hogaza con aceite virgen extra', 216, '🥖'),
      ];
    } else if (kcal < 230) {
      // 220 - 230 kcal
      return const [
        ReferenciaAlimento('un cruasán de mantequilla recién horneado', 225, '🥐'),
        ReferenciaAlimento('una tarrina pequeña de helado artesano de vainilla', 222, '🍨'),
        ReferenciaAlimento('un bagel integral con queso crema ligero', 228, '🥯'),
        ReferenciaAlimento('dos barritas de muesli con avellanas y miel', 226, '🍫'),
      ];
    } else if (kcal < 240) {
      // 230 - 240 kcal
      return const [
        ReferenciaAlimento('un muffin de arándanos esponjoso', 235, '🧁'),
        ReferenciaAlimento('una ración de calamares tiernos a la plancha', 232, '🦑'),
        ReferenciaAlimento('tres albóndigas caseras en salsa de tomate', 238, '🧆'),
        ReferenciaAlimento('una barrita flapjack tradicional de avena y miel', 236, '🍯'),
      ];
    } else if (kcal <= 250) {
      // 240 - 250 kcal
      return const [
        ReferenciaAlimento('un trozo generoso de brownie de chocolate negro', 248, '🍫'),
        ReferenciaAlimento('un pincho de tortilla española de patatas', 245, '🥔'),
        ReferenciaAlimento('dos porciones de queso brie con nueces', 242, '🧀'),
        ReferenciaAlimento('una crep dulce rellena de chocolate negro', 247, '🥞'),
      ];
    } else if (kcal < 350) {
      return const [
        ReferenciaAlimento('dos porciones de pizza margarita crujiente', 300, '🍕'),
        ReferenciaAlimento('un plato de pasta con salsa de tomate y atún', 320, '🍝'),
        ReferenciaAlimento('un plato de arroz basmati con pechuga de pollo', 340, '🍗'),
        ReferenciaAlimento('un taco grande mexicano de ternera picada', 290, '🌮'),
      ];
    } else if (kcal < 500) {
      return const [
        ReferenciaAlimento('una hamburguesa completa con queso cheddar', 450, '🍔'),
        ReferenciaAlimento('un burrito de pollo con arroz, frijoles y maíz', 480, '🌯'),
        ReferenciaAlimento('un buen plato de paella mixta tradicional', 460, '🥘'),
        ReferenciaAlimento('un gofre belga con nata montada y sirope', 430, '🧇'),
      ];
    } else {
      return const [
        ReferenciaAlimento('una pizza artesanal individual completa', 700, '🍕'),
        ReferenciaAlimento('un banquete completo de sushi variado (12 piezas)', 600, '🍱'),
        ReferenciaAlimento('una costillada a la barbacoa con patatas asadas', 800, '🍖'),
        ReferenciaAlimento('una porción grande de cheesecake con arándanos', 550, '🍰'),
      ];
    }
  }

  /// Retorna un alimento representativo del rango calórico.
  static ReferenciaAlimento masCercana(double kcal) {
    final opciones = obtenerOpciones(kcal);
    return opciones.first;
  }

  /// Retorna un alimento dinámico equivalente a las calorías quemadas,
  /// eligiendo aleatoriamente entre las opciones del intervalo correspondiente.
  static String comparar(double kcal) {
    if (kcal <= 0) {
      return '🔥 ¡Empezando a quemar energía!';
    }

    final opciones = obtenerOpciones(kcal);
    final elegido = opciones[_random.nextInt(opciones.length)];
    return '${elegido.emoji} Has quemado el equivalente a ${elegido.nombre}';
  }
}

