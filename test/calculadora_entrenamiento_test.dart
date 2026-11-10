import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/models/ejercicio.dart';
import 'package:gymbro/models/ejercicio_en_sesion.dart';
import 'package:gymbro/models/serie_realizada.dart';
import 'package:gymbro/models/sesion_entrenamiento.dart';
import 'package:gymbro/utils/calculadora_entrenamiento.dart';

void main() {
  group('CalculadoraEntrenamiento - Tests de Calorías Estimadas', () {
    final ejercicioBanca = Ejercicio(
      id: 'e1',
      nombre: 'Press de Banca Plano',
      descripcion: 'Test',
      romCm: 45,
      equipamiento: Equipamiento.barra,
      tipoMovimiento: TipoMovimiento.bilateral,
      musculosImplicados: ['Pecho'],
    );

    final ejercicioSentadilla = Ejercicio(
      id: 'e2',
      nombre: 'Sentadilla',
      descripcion: 'Test',
      romCm: 55,
      equipamiento: Equipamiento.barra,
      tipoMovimiento: TipoMovimiento.bilateral,
      musculosImplicados: ['Cuadriceps'],
    );

    test('Sesión ligera vs Sesión normal vs Sesión intensa son progresivas', () {
      // 1. Sesión ligera: 30 min, 1 ejercicio, 2 series cortas RIR 4
      final sesionLigera = SesionEntrenamiento(
        id: 's_ligera',
        personaId: '1',
        fecha: DateTime.now(),
        duracionTotal: const Duration(minutes: 30),
        ejercicios: [
          EjercicioEnSesion(
            id: 'es1',
            ejercicio: ejercicioBanca,
            series: [
              SerieRealizada(id: 'sr1', ejercicioId: 'e1', repeticiones: 10, pesoKg: 40, numeroSerie: 1, rir: 4),
              SerieRealizada(id: 'sr2', ejercicioId: 'e1', repeticiones: 10, pesoKg: 40, numeroSerie: 2, rir: 4),
            ],
          ),
        ],
      );

      // 2. Sesión normal: 60 min, 2 ejercicios, 6 series RIR 1
      final sesionNormal = SesionEntrenamiento(
        id: 's_normal',
        personaId: '1',
        fecha: DateTime.now(),
        duracionTotal: const Duration(minutes: 60),
        ejercicios: [
          EjercicioEnSesion(
            id: 'es1',
            ejercicio: ejercicioBanca,
            series: [
              SerieRealizada(id: 'sr1', ejercicioId: 'e1', repeticiones: 10, pesoKg: 70, numeroSerie: 1, rir: 1),
              SerieRealizada(id: 'sr2', ejercicioId: 'e1', repeticiones: 10, pesoKg: 70, numeroSerie: 2, rir: 1),
              SerieRealizada(id: 'sr3', ejercicioId: 'e1', repeticiones: 10, pesoKg: 70, numeroSerie: 3, rir: 1),
            ],
          ),
          EjercicioEnSesion(
            id: 'es2',
            ejercicio: ejercicioSentadilla,
            series: [
              SerieRealizada(id: 'sr4', ejercicioId: 'e2', repeticiones: 10, pesoKg: 90, numeroSerie: 1, rir: 1),
              SerieRealizada(id: 'sr5', ejercicioId: 'e2', repeticiones: 10, pesoKg: 90, numeroSerie: 2, rir: 1),
              SerieRealizada(id: 'sr6', ejercicioId: 'e2', repeticiones: 10, pesoKg: 90, numeroSerie: 3, rir: 1),
            ],
          ),
        ],
      );

      // 3. Sesión intensa: 75 min, 2 ejercicios pesados al fallo (RIR 0)
      final sesionIntensa = SesionEntrenamiento(
        id: 's_intensa',
        personaId: '1',
        fecha: DateTime.now(),
        duracionTotal: const Duration(minutes: 75),
        ejercicios: [
          EjercicioEnSesion(
            id: 'es1',
            ejercicio: ejercicioBanca,
            series: [
              SerieRealizada(id: 'sr1', ejercicioId: 'e1', repeticiones: 12, pesoKg: 85, numeroSerie: 1, rir: 0),
              SerieRealizada(id: 'sr2', ejercicioId: 'e1', repeticiones: 12, pesoKg: 85, numeroSerie: 2, rir: 0),
              SerieRealizada(id: 'sr3', ejercicioId: 'e1', repeticiones: 10, pesoKg: 85, numeroSerie: 3, rir: 0),
              SerieRealizada(id: 'sr4', ejercicioId: 'e1', repeticiones: 10, pesoKg: 85, numeroSerie: 4, rir: 0),
            ],
          ),
          EjercicioEnSesion(
            id: 'es2',
            ejercicio: ejercicioSentadilla,
            series: [
              SerieRealizada(id: 'sr5', ejercicioId: 'e2', repeticiones: 12, pesoKg: 120, numeroSerie: 1, rir: 0),
              SerieRealizada(id: 'sr6', ejercicioId: 'e2', repeticiones: 12, pesoKg: 120, numeroSerie: 2, rir: 0),
              SerieRealizada(id: 'sr7', ejercicioId: 'e2', repeticiones: 10, pesoKg: 120, numeroSerie: 3, rir: 0),
              SerieRealizada(id: 'sr8', ejercicioId: 'e2', repeticiones: 10, pesoKg: 120, numeroSerie: 4, rir: 0),
            ],
          ),
        ],
      );

      final calLigera = CalculadoraEntrenamiento.caloriasEstimadas(sesionLigera, 70);
      final calNormal = CalculadoraEntrenamiento.caloriasEstimadas(sesionNormal, 70);
      final calIntensa = CalculadoraEntrenamiento.caloriasEstimadas(sesionIntensa, 70);

      expect(calLigera < calNormal, isTrue);
      expect(calNormal < calIntensa, isTrue);
    });

    test('Garantiza un mínimo de 50 kcal para sesiones vacías o breves', () {
      final sesionVacia = SesionEntrenamiento(
        id: 's_vacia',
        personaId: '1',
        fecha: DateTime.now(),
        ejercicios: [],
      );

      final cal = CalculadoraEntrenamiento.caloriasEstimadas(sesionVacia);
      expect(cal, equals(50.0));
    });

    test('Maneja correctamente fallbacks cuando faltan datos (duración null, rir null, peso <= 0)', () {
      final sesionSinDatos = SesionEntrenamiento(
        id: 's_sin_datos',
        personaId: '1',
        fecha: DateTime.now(),
        duracionTotal: null,
        ejercicios: [
          EjercicioEnSesion(
            id: 'es1',
            ejercicio: ejercicioBanca,
            series: [
              SerieRealizada(id: 'sr1', ejercicioId: 'e1', repeticiones: 10, pesoKg: 50, numeroSerie: 1, rir: null),
            ],
          ),
        ],
      );

      final cal = CalculadoraEntrenamiento.caloriasEstimadas(sesionSinDatos, 0);
      expect(cal, greaterThanOrEqualTo(50.0));
    });
  });

  group('Ejercicio - Normalización de Assets', () {
    test('getGrupoMuscularAssetPath normaliza correctamente acentos y nombres', () {
      expect(Ejercicio.getGrupoMuscularAssetPath('Cuádriceps'), equals('assets/grupos_musculares/cuadriceps.png'));
      expect(Ejercicio.getGrupoMuscularAssetPath('Glúteos'), equals('assets/grupos_musculares/gluteos.png'));
      expect(Ejercicio.getGrupoMuscularAssetPath('Bíceps'), equals('assets/grupos_musculares/biceps.png'));
      expect(Ejercicio.getGrupoMuscularAssetPath('Tríceps'), equals('assets/grupos_musculares/triceps.png'));
      expect(Ejercicio.getGrupoMuscularAssetPath('Hombro posterior'), equals('assets/grupos_musculares/hombro_posterior.png'));
      expect(Ejercicio.getGrupoMuscularAssetPath('Espalda alta'), equals('assets/grupos_musculares/espalda alta.png'));
    });

    test('Ejercicio con esPesoDoble multiplica el tonelaje x2', () {
      final ejDual = Ejercicio(
        id: 'e_dual',
        nombre: 'Prensa Dual',
        descripcion: 'Test',
        romCm: 50,
        equipamiento: Equipamiento.maquina,
        tipoMovimiento: TipoMovimiento.bilateral,
        musculosImplicados: ['Cuadriceps'],
        esPesoDoble: true,
      );

      final ejEnSesion = EjercicioEnSesion(
        id: 'es_dual',
        ejercicio: ejDual,
        series: [
          SerieRealizada(id: 'sr1', ejercicioId: 'e_dual', repeticiones: 10, pesoKg: 50, numeroSerie: 1),
        ],
      );

      // 50kg * 10 reps * 2 (factor doble) = 1000kg
      expect(ejEnSesion.tonelajeEjercicio, equals(1000.0));
    });
  });
}
