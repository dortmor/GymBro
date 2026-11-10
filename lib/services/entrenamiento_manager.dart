import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ejercicio_en_sesion.dart';
import '../models/rutina.dart';

/// Gestor global del estado de entrenamiento activo en la aplicación.
/// Extiende ChangeNotifier para notificar de forma inmediata a la interfaz (RootNavigation)
/// cuando la sesión se minimiza, restaura, actualiza o finaliza.
class EntrenamientoManager extends ChangeNotifier {
  static final EntrenamientoManager instance = EntrenamientoManager._internal();
  EntrenamientoManager._internal();

  Rutina? rutinaActiva;
  DateTime? inicioTimestamp;
  int segundosTranscurridos = 0;
  bool estaEnEjecucion = false;
  bool estaEnSegundoPlano = false;
  Timer? _timer;

  List<EjercicioEnSesion> ejerciciosEnSesion = [];
  Map<String, bool> seriesCompletadas = {};

  /// Carga el estado guardado en SharedPreferences si la app se cerró durante un entrenamiento.
  Future<void> cargarEstadoPersistido() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final activeId = prefs.getString('gymbro_active_draft_id');
      if (activeId != null && activeId.isNotEmpty) {
        final draftStr = prefs.getString('gymbro_draft_$activeId');
        if (draftStr != null && draftStr.isNotEmpty) {
          final draft = jsonDecode(draftStr) as Map<String, dynamic>;
          final inicioMs = draft['inicioTimestampMs'] as int?;
          if (inicioMs != null) {
            inicioTimestamp = DateTime.fromMillisecondsSinceEpoch(inicioMs);
          } else {
            inicioTimestamp = DateTime.now().subtract(Duration(seconds: draft['segundosTranscurridos'] as int? ?? 0));
          }
          final rutinaNombre = draft['rutinaNombre'] as String? ?? 'Entrenamiento';
          final personaId = draft['personaId'] as String? ?? '1';

          rutinaActiva = Rutina(
            id: activeId,
            personaId: personaId,
            nombre: rutinaNombre,
            ejercicios: [],
          );
          segundosTranscurridos = DateTime.now().difference(inicioTimestamp!).inSeconds;
          estaEnEjecucion = true;
          estaEnSegundoPlano = true;

          _iniciarTimerInterno();
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Error cargando estado persistido de entrenamiento: $e');
    }
  }

  void iniciarEntrenamiento(Rutina rutina, [DateTime? timestamp]) {
    rutinaActiva = rutina;
    inicioTimestamp = timestamp ?? DateTime.now();
    segundosTranscurridos = DateTime.now().difference(inicioTimestamp!).inSeconds;
    estaEnEjecucion = true;
    estaEnSegundoPlano = false;
    ejerciciosEnSesion.clear();
    seriesCompletadas.clear();

    _iniciarTimerInterno();
    notifyListeners();
  }

  void _iniciarTimerInterno() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (inicioTimestamp != null) {
        final nuevoCalculo = DateTime.now().difference(inicioTimestamp!).inSeconds;
        segundosTranscurridos = nuevoCalculo > 0 ? nuevoCalculo : 0;
      }
      notifyListeners();
    });
  }

  void actualizarTiempo(int segundos, [DateTime? timestamp]) {
    if (timestamp != null) {
      inicioTimestamp = timestamp;
    }
    segundosTranscurridos = segundos;
    notifyListeners();
  }

  void minimizar() {
    if (estaEnEjecucion) {
      estaEnSegundoPlano = true;
      notifyListeners();
    }
  }

  void restaurar() {
    estaEnSegundoPlano = false;
    notifyListeners();
  }

  Future<void> finalizar() async {
    _timer?.cancel();
    _timer = null;
    final idActual = rutinaActiva?.id;
    rutinaActiva = null;
    inicioTimestamp = null;
    segundosTranscurridos = 0;
    estaEnEjecucion = false;
    estaEnSegundoPlano = false;
    ejerciciosEnSesion.clear();
    seriesCompletadas.clear();
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('gymbro_active_draft_id');
      if (idActual != null) {
        await prefs.remove('gymbro_draft_$idActual');
      }
    } catch (e) {
      debugPrint('Error al limpiar borrador en EntrenamientoManager: $e');
    }
  }

  String formatearTiempo(int segundosTotales) {
    final horas = segundosTotales ~/ 3600;
    final minutos = (segundosTotales % 3600) ~/ 60;
    final segs = segundosTotales % 60;

    final minStr = minutos.toString().padLeft(2, '0');
    final segStr = segs.toString().padLeft(2, '0');

    if (horas > 0) {
      final horaStr = horas.toString().padLeft(2, '0');
      return '$horaStr:$minStr:$segStr';
    }
    return '$minStr:$segStr';
  }
}
