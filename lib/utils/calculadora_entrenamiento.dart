import 'dart:math';
import '../models/sesion_entrenamiento.dart';

/// Cálculos derivados de una sesión: volumen, tonelaje, trabajo mecánico,
/// intensidad y densidad. Se mantiene separada de los modelos a propósito,
/// para no acoplar lógica de negocio a las entidades de datos.
class CalculadoraEntrenamiento {
  /// Volumen = nº total de series realizadas en la sesión.
  static int volumen(SesionEntrenamiento sesion) => sesion.volumenTotal;

  /// Tonelaje = Σ (peso x repeticiones) de todas las series.
  static double tonelaje(SesionEntrenamiento sesion) => sesion.tonelajeTotal;

  /// Trabajo mecánico (Julios) = Σ (peso_kg x 9.81 x rom_metros x repeticiones).
  static double trabajoMecanico(SesionEntrenamiento sesion) {
    double total = 0;
    for (final ejEnSesion in sesion.ejercicios) {
      final romMetros = ejEnSesion.ejercicio.romCm / 100;
      final factorPeso = ejEnSesion.ejercicio.factorMultiplicadorPeso;
      for (final serie in ejEnSesion.series) {
        total += (serie.pesoKg * factorPeso) * 9.81 * romMetros * serie.repeticiones;
      }
    }
    return total;
  }

  /// Intensidad relativa aproximada a partir del RIR
  /// (regla práctica de Helms: 0 RIR ≈ 100% del esfuerzo, 5 RIR ≈ ~86%).
  /// Si el RIR no se especifica (null), se asume RIR 0 (100% esfuerzo al fallo).
  static double intensidadPorRIR(int? rir) {
    if (rir == null) return 1.0;
    const tabla = {0: 1.0, 1: 0.97, 2: 0.94, 3: 0.91, 4: 0.88, 5: 0.86};
    if (tabla.containsKey(rir)) return tabla[rir]!;
    final estimado = 0.86 - (rir - 5) * 0.02;
    return estimado.clamp(0.5, 1.0);
  }

  /// Intensidad media de toda la sesión (media de las intensidades por serie).
  static double intensidadMediaSesion(SesionEntrenamiento sesion) {
    final series = sesion.ejercicios.expand((e) => e.series).toList();
    if (series.isEmpty) return 1.0;
    final suma = series.fold<double>(
      0,
      (acc, s) => acc + intensidadPorRIR(s.rir),
    );
    return suma / series.length;
  }

  /// Densidad de la sesión = tonelaje / tiempo total, en kg/min.
  static double densidad(SesionEntrenamiento sesion) {
    final descansoTotalSeg = sesion.ejercicios
        .expand((e) => e.series)
        .fold(0, (acc, s) => acc + s.descansoSegundos);
    final segundosTotales = sesion.duracionTotal?.inSeconds ?? descansoTotalSeg;
    final minutos = segundosTotales / 60;
    if (minutos == 0) return 0;
    return sesion.tonelajeTotal / minutos;
  }

  /// Estimación fisiológica del gasto calórico basada en las métricas reales
  /// de la sesión: trabajo mecánico (ROM, repeticiones, peso), intensidad (RIR),
  /// densidad (tonelaje/tiempo), duración total y peso corporal del usuario.
  static double caloriasEstimadas(SesionEntrenamiento sesion, [double pesoCorporalKg = 70.0]) {
    final pesoCorporal = pesoCorporalKg <= 0 ? 70.0 : pesoCorporalKg;

    // 1. Duración real de la sesión (o fallback en base a descansos/ejercicios existentes)
    final descansoTotalSeg = sesion.ejercicios
        .expand((e) => e.series)
        .fold(0, (acc, s) => acc + s.descansoSegundos);
    final segundosTotales = sesion.duracionTotal?.inSeconds ??
        (descansoTotalSeg > 0
            ? descansoTotalSeg
            : (sesion.ejercicios.isNotEmpty ? 2700 : 0));

    final horasTotales = segundosTotales / 3600.0;

    // 2. Gasto metabólico base de reposo/recuperación entre series (1.8 METs)
    const metReposo = 1.8;
    final caloriasBaseReposo = metReposo * pesoCorporal * horasTotales;

    // 3. Trabajo mecánico real (Julios) y conversión a gasto calórico fisiológico
    // (Eficiencia muscular metabólica media: η ≈ 18% -> 1 kcal = 4184 J -> 4184 * 0.18 = 753.12 J/kcal)
    final trabajoJulios = trabajoMecanico(sesion);
    const factorEficienciaMuscular = 753.12;
    final caloriasTrabajoMecanico = trabajoJulios / factorEficienciaMuscular;

    // 4. Multiplicador de intensidad por RIR (esfuerzo percibido)
    final factorRIR = intensidadMediaSesion(sesion);

    // 5. Multiplicador por densidad de entrenamiento (kg / min)
    final d = densidad(sesion);
    final factorDensidad = 1.0 + (d / 1000.0).clamp(0.0, 0.35);

    // 6. Gasto calórico total combinado (evitando duplicidades)
    final totalCalculado = caloriasBaseReposo + (caloriasTrabajoMecanico * factorRIR * factorDensidad);

    // 7. Retorno con umbral mínimo de 50 kcal
    return max(50.0, totalCalculado);
  }
}

/// Helper para comparar el tonelaje total levantado con objetos o vehículos de la vida real.
class ComparadorTonelaje {
  static final _random = Random();

  /// Retorna una frase de comparación divertida según el peso levantado (kg).
  static String obtenerComparacion(double tonelajeKg) {
    if (tonelajeKg <= 0) {
      return '¡Estás calentando motores! 💪';
    } else if (tonelajeKg < 150) {
      final opciones = [
        '¡el peso de un microondas y 3 tostadoras! 🍞',
        '¡el peso de un perro Gran Danés gigante! 🐕',
        '¡un saco enorme de patatas de restaurante! 🥔',
        '¡un cortacésped con motor a gasolina! 🚜',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 350) {
      final opciones = [
        '¡un gorila de espalda plateada adulto! 🦍',
        '¡una moto de gran cilindrada! 🏍️',
        '¡un piano vertical de pared! 🎹',
        '¡una lavadora industrial completa! 🧺',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 750) {
      final opciones = [
        '¡un caballo de carreras pura sangre! 🐎',
        '¡un piano de cola de concierto! 🎹',
        '¡2 osos polares macho adultos! 🐻‍❄️',
        '¡una moto de nieve con remolque! 🛷',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 1500) {
      final opciones = [
        '¡un coche utilitario de ciudad! 🚗',
        '¡una vaca frisona madura! 🐄',
        '¡un cocodrilo marino gigante! 🐊',
        '¡una jirafa en crecimiento! 🦒',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 3000) {
      final opciones = [
        '¡un SUV todoterreno 4x4! 🚙',
        '¡una jirafa macho adulta! 🦒',
        '¡2 coches utilitarios pequeños! 🚗🚗',
        '¡un rinoceronte blanco adulto! 🦏',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 7000) {
      final opciones = [
        '¡un elefante africano gigante! 🐘',
        '¡un hipopótamo y 2 rinocerontes! 🦏',
        '¡una furgoneta de carga completa! 🚐',
        '¡una lancha motora deportiva! 🚤',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 7500) {
      final opciones = [
        '¡un camión de reparto de bebidas totalmente cargado! 🚛',
        '¡el peso de 4 coches compactos utilitarios juntos! 🚗🚗🚗🚗',
        '¡un yate fueraborda de recreo con motor marino! 🚤',
        '¡un ancla principal de un superpetrolero gigante! ⚓',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 8000) {
      final opciones = [
        '¡un helicóptero utilitario bimotor Bell 412! 🚁',
        '¡un elefante africano macho adulto en su peso récord! 🐘',
        '¡el peso de 5 coches utilitarios pequeños! 🚗🚗🚗',
        '¡una excavadora compacta sobre orugas para obras! 🚜',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 8500) {
      final opciones = [
        '¡un camión blindado de transporte de caudales! 🚐',
        '¡un tranvía urbano moderno ligero! 🚋',
        '¡un monolito de piedra maciza de monumento! 🗿',
        '¡el peso de 14 vacas frisonas de ganadería juntas! 🐄🐄',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 9000) {
      final opciones = [
        '¡un camión volquete de obras cargado de grava! 🚚',
        '¡un helicóptero naval Sikorsky Seahawk! 🚁',
        '¡el peso de 2 hipopótamos gigantes y 2 rinocerontes! 🦛🦏',
        '¡un transformador eléctrico de subestación urbana! ⚡',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 9500) {
      final opciones = [
        '¡un autobús escolar mediano completo! 🚌',
        '¡una lancha de salvamento marítimo de alta velocidad! 🚤',
        '¡el peso equivalente a 6 coches berlinas familiares! 🚗🚗🚗',
        '¡un telescopio astronómico de observatorio de montaña! 🔭',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 10000) {
      final opciones = [
        '¡una campana gigante de catedral de bronce macizo! 🔔',
        '¡un avión de negocios privado Cessna Citation! 🛩️',
        '¡un tractor agrícola gigante con doble rueda y remolque! 🚜',
        '¡el peso de 2 elefantes asiáticos adultos juntos! 🐘🐘',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 10500) {
      final opciones = [
        '¡un tanque blindado ligero de reconocimiento militar! 🛡️',
        '¡un camión cisterna urbano de reparto de combustible! ⛽',
        '¡un contenedor marítimo de 20 pies cargado de mercancía! 📦',
        '¡el peso de 7 coches utilitarios urbanos apilados! 🚗🚗',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 11000) {
      final opciones = [
        '¡un camión de bomberos con depósito de agua completo! 🚒',
        '¡un vagón de metro subterráneo de pasajeros! 🚇',
        '¡una turbina eólica: rotor con tres aspas gigantes! 💨',
        '¡el peso de 18 toros bravos adultos! 🐂🐂',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 11500) {
      final opciones = [
        '¡un helicóptero de combate artillado pesado! 🚁',
        '¡una máquina apisonadora de asfalto para autopistas! 🚜',
        '¡un grupo electrógeno industrial para rascacielos! ⚡',
        '¡el peso de 8 todoterrenos 4x4 compactos juntos! 🚙🚙',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 12000) {
      final opciones = [
        '¡un autobús interurbano de línea regular con pasaje! 🚍',
        '¡un cañón de artillería naval costera de grueso calibre! 💣',
        '¡un módulo de propulsión de transbordador espacial! 🚀',
        '¡el peso de 24 caballos de tiro percherones juntos! 🐎🐎',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 12500) {
      final opciones = [
        '¡un caza de combate F-16 Falcon cargado de combustible! ✈️',
        '¡un camión de recogida de basura con compactador lleno! 🚛',
        '¡una grúa móvil autopropulsada de tres ejes! 🏗️',
        '¡el peso de 3 elefantes de sabana adultos! 🐘🐘🐘',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 13000) {
      final opciones = [
        '¡una máquina quitanieves de alta montaña para puertos! ❄️',
        '¡un transbordador fluvial de pasajeros de corta distancia! ⛴️',
        '¡el peso equivalente a 9 coches familiares modernos! 🚗🚗🚗',
        '¡un ancla de sujeción de plataforma petrolífera en alta mar! ⚓',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 13500) {
      final opciones = [
        '¡un autobús urbano articulado de dos secciones! 🚌',
        '¡un vehículo de combate de infantería acorazado! 🪖',
        '¡un rodillo compactador de tierras de gran tonelaje! 🚜',
        '¡el peso de 20 vacas de pasto maduras juntas! 🐄🐄',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 14000) {
      final opciones = [
        '¡un helicóptero de rescate marítimo Super Puma! 🚁',
        '¡un generador hidroeléctrico de turbina Francis! 🌊',
        '¡un camión hormigonera con cuba cargada al máximo! 🚚',
        '¡el peso de 10 turismos utilitarios completos! 🚗🚗🚗🚗',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 14500) {
      final opciones = [
        '¡un tanque acorazado de zapadores y transmisiones! 🛡️',
        '¡un avión reactor privado de largo alcance Gulfstream! ✈️',
        '¡una máquina bateadora de balasto para vías de tren! 🚂',
        '¡el peso de 35 osos polares macho adultos! 🐻‍❄️🐻‍❄️',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 15000) {
      final opciones = [
        '¡un camión de bomberos nodriza con autoescalera gigante! 🚒',
        '¡una campana mayor de abadía de aleación maciza! 🔔',
        '¡un molino de molienda de mineral de cantera! 🪨',
        '¡el peso de 10 todoterrenos 4x4 de gran tamaño! 🚙🚙',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 15500) {
      final opciones = [
        '¡un caza reactor supersónico Eurofighter Typhoon! ✈️',
        '¡un vagón tolva de tren para transporte de carbón! 🚃',
        '¡un barco remolcador de maniobras portuarias! 🚢',
        '¡el peso de 4 elefantes africanos adultos juntos! 🐘🐘🐘🐘',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 16000) {
      final opciones = [
        '¡una pala cargadora gigante para minería a cielo abierto! 🚜',
        '¡un vehículo blindado lanzamisiles de defensa aérea! 🚀',
        '¡una prensa hidráulica de estampación de acero! 🏭',
        '¡el peso de 11 berlinas de lujo con equipaje! 🚗🚗',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 16500) {
      final opciones = [
        '¡un helicóptero militar de transporte pesado CH-47 Chinook! 🚁',
        '¡un puente grúa de nave industrial de siderurgia! 🏗️',
        '¡un vagón de tren de pasajeros de cercanías! 🚆',
        '¡el peso de 25 sementales de carreras pura sangre! 🐎🐎',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 17000) {
      final opciones = [
        '¡un camión tráiler con cabeza tractora y semirremolque! 🚛',
        '¡un submarino biplaza de investigación en fosas abisales! 🤿',
        '¡una grúa torre automontable de construcción! 🏗️',
        '¡el peso de 12 coches híbridos todocamino! 🚙🚙',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 17500) {
      final opciones = [
        '¡un avión de caza de superioridad aérea F-15 Eagle! ✈️',
        '¡un tanque blindado ligero de combate sobre ruedas! 🪖',
        '¡una máquina fresadora de pavimento de carreteras! 🛣️',
        '¡el peso de 5 hipopótamos gigantes machos territoriales! 🦛🦛',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 18000) {
      final opciones = [
        '¡un autobús de dos pisos londinense con pasaje completo! 🚍',
        '¡un ancla de fondeo de portaaviones oceánico! ⚓',
        '¡una perforadora de túneles con cabeza giratoria! 🚇',
        '¡el peso de 13 coches utilitarios urbanos juntos! 🚗🚗',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 18500) {
      final opciones = [
        '¡un avión de entrenamiento y ataque militar Hawk! ✈️',
        '¡un camión articulado de transporte de áridos de mina! 🚚',
        '¡un motor turbofán gigante de avión transcontinental! 🛫',
        '¡el peso de 5 elefantes de sabana adultos! 🐘🐘🐘🐘🐘',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 19000) {
      final opciones = [
        '¡un vehículo de combate acorazado Bradley de orugas! 🛡️',
        '¡una lancha patrullera de aduanas de casco de acero! 🛥️',
        '¡una tolva de recepción de grano de silo portuario! 🌾',
        '¡el peso de 14 berlinas medianas de pasajeros! 🚗🚗',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 19500) {
      final opciones = [
        '¡un vagón cisterna de ferrocarril de mercancías! 🚃',
        '¡una excavadora de cadenas para demolición pesada! 🚜',
        '¡una turbina generadora de vapor para central eléctrica! ⚡',
        '¡el peso de 30 vacas lecheras de granja juntas! 🐄🐄',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 20000) {
      final opciones = [
        '¡un caza de quinta generación F-35 Lightning II cargado! ✈️',
        '¡un camión de bomberos con brazo articulado de 50 metros! 🚒',
        '¡un yate a motor de crucero de dos cubiertas! 🛥️',
        '¡el peso exacto de 15 coches medianos apilados! 🚗🚗🚗',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 35000) {
      final opciones = [
        '¡un camión de bomberos con escala telescópica gigante! 🚒',
        '¡un camión de basura municipal de gran tonelaje! 🚛',
        '¡un helicóptero militar gigante Mi-26! 🚁',
        '¡un autobús articulado de dos pisos completo! 🚍',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 50000) {
      final opciones = [
        '¡un tanque de combate M1 Abrams! 🪖',
        '¡un yate de lujo a motor de alta gama! 🛥️',
        '¡un avión de transporte militar C-130 Hercules! ✈️',
        '¡una ballena azul jorobada! 🐋',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 100000) {
      final opciones = [
        '¡un avión comercial Boeing 737! ✈️',
        '¡2 tanques de combate Abrams! 🪖🪖',
        '¡2 yates de recreo a motor! 🛥️🛥️',
        '¡una ballena azul adulta gigante! 🐋',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else if (tonelajeKg < 250000) {
      final opciones = [
        '¡la mismísima Estatua de la Libertad! 🗽',
        '¡un barco carguero de tamaño medio! 🚢',
        '¡un cohete espacial Saturn V! 🚀',
        '¡3 aviones de transporte militar! ✈️✈️✈️',
      ];
      return opciones[_random.nextInt(opciones.length)];
    } else {
      final opciones = [
        '¡el mismísimo buque TITANIC! 🚢',
        '¡2 cruceros transatlánticos gigantes! 🛳️🛳️',
        '¡una estación espacial completa! 🛰️',
        '¡un súper rascacielos de pesas! 🏢',
      ];
      return opciones[_random.nextInt(opciones.length)];
    }
  }
}
