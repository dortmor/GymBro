import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:gymbro/data/db_seeder.dart';
import 'package:gymbro/models/rutina.dart';
import 'package:gymbro/services/ejercicio_service.dart';
import 'package:gymbro/services/local_database_service.dart';
import 'package:gymbro/services/rutina_service.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await LocalDatabaseService().deleteDb();
  });

  tearDown(() async {
    await LocalDatabaseService().deleteDb();
  });

  test('Permite crear una nueva rutina personalizada con ejercicios filtrados y guardarla localmente', () async {
    await DbSeeder.seedIfEmpty();

    final ejercicioService = EjercicioService();
    final ejercicios = await ejercicioService.obtenerTodos();
    expect(ejercicios, isNotEmpty);

    final rutinaService = RutinaService();
    final nuevaRutina = Rutina(
      id: 'rutina_custom_101',
      personaId: '1',
      nombre: 'Rutina Hipertrofia Pecho',
      ejercicios: [ejercicios.first],
    );

    await rutinaService.crear(nuevaRutina);

    final rutinasGuardadas = await rutinaService.obtenerTodas('1');
    final creada = rutinasGuardadas.firstWhere((r) => r.id == 'rutina_custom_101');

    expect(creada.nombre, equals('Rutina Hipertrofia Pecho'));
    expect(creada.ejercicios.length, equals(1));
    expect(creada.ejercicios.first.id, equals(ejercicios.first.id));
  });
}
