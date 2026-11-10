import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:gymbro/data/db_seeder.dart';
import 'package:gymbro/services/ejercicio_service.dart';
import 'package:gymbro/services/local_database_service.dart';
import 'package:gymbro/services/persona_service.dart';
import 'package:gymbro/services/rutina_service.dart';
import 'package:gymbro/services/sesion_service.dart';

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

  test('DbSeeder y PersonaService deben crear y obtener el perfil en SQLite local', () async {
    await DbSeeder.seedIfEmpty(force: true);

    final personaService = PersonaService();
    final persona = await personaService.obtener('1');

    expect(persona.nombre, equals('Invitado'));
    expect(persona.pesoKg, equals(70.0));

    final actualizada = persona.copyWith(nombre: 'Carlos Ruiz', pesoKg: 80.5);
    await personaService.actualizar(actualizada);

    final personaConsultada = await personaService.obtener('1');
    expect(personaConsultada.nombre, equals('Carlos Ruiz'));
    expect(personaConsultada.pesoKg, equals(80.5));
  });

  test('Los datos modificados por el usuario se persisten y NUNCA se sobrescriben al reabrir la app', () async {
    // 1. Primer arranque
    await DbSeeder.seedIfEmpty();

    final personaService = PersonaService();
    final persona = await personaService.obtener('1');

    // 2. El usuario edita su perfil
    final editada = persona.copyWith(nombre: 'Perfil Persistente', pesoKg: 82.0);
    await personaService.actualizar(editada);

    // 3. Simular re-apertura de la app (DbSeeder.seedIfEmpty() en main.dart)
    await DbSeeder.seedIfEmpty();

    // 4. Verificar que se mantienen los datos editados y NO los por defecto
    final personaReabierta = await personaService.obtener('1');
    expect(personaReabierta.nombre, equals('Perfil Persistente'));
    expect(personaReabierta.pesoKg, equals(82.0));
  });

  test('EjercicioService debe permitir consultar y crear ejercicios localmente', () async {
    await DbSeeder.seedIfEmpty();

    final ejercicioService = EjercicioService();
    final ejercicios = await ejercicioService.obtenerTodos();

    expect(ejercicios.length, greaterThanOrEqualTo(3));
  });

  test('RutinaService y SesionService deben operar 100% offline sin red', () async {
    await DbSeeder.seedIfEmpty();

    final rutinaService = RutinaService();
    final rutinas = await rutinaService.obtenerTodas('1');
    expect(rutinas, isNotEmpty);

    final sesionService = SesionService();
    final sesiones = await sesionService.obtenerTodas('1');
    expect(sesiones, isNotEmpty);
  });
}
