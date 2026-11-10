import '../../services/global_data_event.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../../models/ejercicio.dart';
import '../../models/ejercicio_en_sesion.dart';
import '../../models/rutina.dart';
import '../../models/serie_realizada.dart';
import '../../models/sesion_entrenamiento.dart';
import '../../services/ejercicio_service.dart';
import '../../services/entrenamiento_manager.dart';
import '../../services/sesion_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/calculadora_entrenamiento.dart';
import '../../utils/comparador_calorias.dart';
import '../../widgets/confetti_widget.dart';
import '../../widgets/ejercicio_image_widget.dart';
import '../ejercicios/crear_ejercicio_dialog.dart';
import '../ejercicios/ejercicio_detail_screen.dart';

/// Pantalla para ejecutar un entrenamiento activo con cronómetro en tiempo real.
/// Permite editar series, repeticiones, peso y descansos por ejercicio durante la sesión,
/// marcar series como completadas, añadir/eliminar series, finalizar para guardar o cancelar sin guardar.
class EjecutarEntrenamientoScreen extends StatefulWidget {
  final Rutina rutina;

  const EjecutarEntrenamientoScreen({
    super.key,
    required this.rutina,
  });

  @override
  State<EjecutarEntrenamientoScreen> createState() => _EjecutarEntrenamientoScreenState();
}

class _EjecutarEntrenamientoScreenState extends State<EjecutarEntrenamientoScreen> with WidgetsBindingObserver {
  Timer? _debouncedSaveTimer;

  void _guardarBorradorDebounced() {
    _debouncedSaveTimer?.cancel();
    _debouncedSaveTimer = Timer(const Duration(milliseconds: 300), () {
      _guardarBorrador();
    });
  }

  void _mostrarModalReordenarEjercicios() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final bottomPadding = MediaQuery.of(modalCtx).padding.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.textoSecundario.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Reordenar Ejercicios',
                        style: AppTextStyles.titulo,
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text('Listo', style: TextStyle(color: AppColors.tarjeta, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(modalCtx).size.height * 0.5,
                    ),
                    child: ReorderableListView.builder(
                      shrinkWrap: true,
                      itemCount: _ejerciciosEnSesion.length,
                      proxyDecorator: (Widget child, int index, Animation<double> animation) {
                        return AnimatedBuilder(
                          animation: animation,
                          builder: (BuildContext context, Widget? child) {
                            return Material(
                              color: AppColors.superficie,
                              elevation: 4,
                              borderRadius: BorderRadius.circular(10),
                              child: child,
                            );
                          },
                          child: child,
                        );
                      },
                      onReorder: (oldIndex, newIndex) {
                        setModalState(() {
                          if (oldIndex < newIndex) {
                            newIndex -= 1;
                          }
                          final item = _ejerciciosEnSesion.removeAt(oldIndex);
                          _ejerciciosEnSesion.insert(newIndex, item);
                        });
                        setState(() {});
                        _guardarBorradorDebounced();
                      },
                      itemBuilder: (context, index) {
                        final ej = _ejerciciosEnSesion[index];
                        return Card(
                          key: ValueKey(ej.ejercicio.id),
                          color: AppColors.fondo,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            leading: EjercicioImageWidget(
                              ejercicio: ej.ejercicio,
                              width: 36,
                              height: 36,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            title: Text(
                              '#${index + 1}  ${ej.ejercicio.nombre}',
                              style: TextStyle(color: AppColors.texto, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            trailing: Icon(Icons.drag_handle, color: AppColors.textoSecundario),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  final _sesionService = SesionService();
  final _ejercicioService = EjercicioService();

  /// Cache de SharedPreferences para evitar reinicializaciones costosas.
  SharedPreferences? _prefsCache;
  Future<SharedPreferences> get _prefs async {
    _prefsCache ??= await SharedPreferences.getInstance();
    return _prefsCache!;
  }

  late Timer _timer;
  int _segundosTranscurridos = 0;
  DateTime _inicioEntrenamientoTimestamp = DateTime.now();
  bool _isSaving = false;

  // Temporizador de descanso de alta precisión
  Timer? _timerDescanso;
  int? _segundosDescansoRestantes;
  DateTime? _finDescansoTimestamp;

  List<EjercicioEnSesion> _ejerciciosEnSesion = [];
  bool _cargandoUltimaSesion = true;
  final Map<String, bool> _seriesCompletadas = {};

  /// Calcula un checksum simple para detectar corrupción del borrador.
  int _calcularChecksum(Map<String, dynamic> data) {
    final rutinaId = data['rutinaId'] as String? ?? '';
    final ts = data['inicioTimestampMs'] as int? ?? 0;
    final ejercicios = (data['ejercicios'] as List?)?.length ?? 0;
    return rutinaId.length ^ ts ^ ejercicios;
  }

  /// Valida que los datos de sesión sean coherentes antes de guardar definitivamente.
  bool _validarDatosSesion(List<EjercicioEnSesion> ejercicios) {
    if (ejercicios.isEmpty) return false;
    for (final ej in ejercicios) {
      if (ej.ejercicio.id.isEmpty) return false;
      for (final serie in ej.series) {
        if (serie.repeticiones < 0 || serie.pesoKg < 0) return false;
        if (serie.descansoSegundos < 0 || serie.descansoSegundos > 3600) return false;
      }
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    final mgr = EntrenamientoManager.instance;
    if (!mgr.estaEnEjecucion || mgr.rutinaActiva?.id != widget.rutina.id) {
      mgr.iniciarEntrenamiento(widget.rutina, _inicioEntrenamientoTimestamp);
    } else if (mgr.inicioTimestamp != null) {
      _inicioEntrenamientoTimestamp = mgr.inicioTimestamp!;
    }

    _iniciarCronometro();
    _prepararEjercicios();
  }

  void _minimizarEntrenamiento() {
    _guardarBorrador();
    EntrenamientoManager.instance.minimizar();
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer.cancel();
    _timerDescanso?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final elapsed = DateTime.now().difference(_inicioEntrenamientoTimestamp).inSeconds;
      setState(() {
        _segundosTranscurridos = elapsed > 0 ? elapsed : 0;
      });
      EntrenamientoManager.instance.actualizarTiempo(_segundosTranscurridos, _inicioEntrenamientoTimestamp);
      _actualizarDescanso();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.detached) {
      _guardarBorrador();
    }
  }

  Future<void> _guardarBorrador() async {
    if (_isSaving || _ejerciciosEnSesion.isEmpty) return;
    try {
      final prefs = await _prefs; // usa instancia cacheada — sin reinicializaciones
      final data = <String, dynamic>{
        'rutinaId': widget.rutina.id,
        'rutinaNombre': widget.rutina.nombre,
        'personaId': widget.rutina.personaId,
        'inicioTimestampMs': _inicioEntrenamientoTimestamp.millisecondsSinceEpoch,
        'finDescansoTimestampMs': _finDescansoTimestamp?.millisecondsSinceEpoch,
        'segundosTranscurridos': _segundosTranscurridos,
        'seriesCompletadas': _seriesCompletadas,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'ejercicios': _ejerciciosEnSesion.map((e) => {
          'ejercicioId': e.ejercicio.id,
          'ejercicioNombre': e.ejercicio.nombre,
          'descripcion': e.ejercicio.descripcion,
          'romCm': e.ejercicio.romCm,
          'tipoMovimiento': e.ejercicio.tipoMovimiento.valorApi,
          'musculos': e.ejercicio.musculosImplicados,
          'imagenUrl': e.ejercicio.imagenUrl,
          'es_peso_doble': e.ejercicio.esPesoDoble,
          'series': e.series.map((s) => {
            'id': s.id,
            'ejercicioId': s.ejercicioId,
            'numeroSerie': s.numeroSerie,
            'repeticiones': s.repeticiones.clamp(0, 9999),
            'pesoKg': s.pesoKg.clamp(0.0, 99999.0),
            'descansoSegundos': s.descansoSegundos.clamp(0, 3600),
          }).toList(),
        }).toList(),
      };
      // Añadir checksum de integridad para detectar corrupción
      data['checksum'] = _calcularChecksum(data);
      final json = jsonEncode(data);
      // Escribir de forma atómica: primero copia de respaldo, luego principal
      await prefs.setString('gymbro_draft_${widget.rutina.id}_bak', json);
      await prefs.setString('gymbro_draft_${widget.rutina.id}', json);
      await prefs.setString('gymbro_active_draft_id', widget.rutina.id);
    } catch (e) {
      debugPrint('Error guardando borrador de entrenamiento: $e');
    }
  }

  Future<void> _limpiarBorrador() async {
    try {
      final prefs = await _prefs;
      await prefs.remove('gymbro_draft_${widget.rutina.id}');
      await prefs.remove('gymbro_draft_${widget.rutina.id}_bak');
      await prefs.remove('gymbro_active_draft_id');
    } catch (e) {
      debugPrint('Error limpiando borrador: $e');
    }
  }

  void _actualizarDescanso() {
    if (_finDescansoTimestamp == null) return;
    final diff = _finDescansoTimestamp!.difference(DateTime.now()).inSeconds;
    if (mounted) {
      setState(() {
        if (diff <= 0) {
          _segundosDescansoRestantes = null;
          _finDescansoTimestamp = null;
          _timerDescanso?.cancel();
        } else {
          _segundosDescansoRestantes = diff;
        }
      });
    }
  }

  void _iniciarTimerDescanso(int segundos) {
    _timerDescanso?.cancel();
    _finDescansoTimestamp = DateTime.now().add(Duration(seconds: segundos));
    _actualizarDescanso();
    _timerDescanso = Timer.periodic(const Duration(seconds: 1), (timer) {
      _actualizarDescanso();
    });
  }

  void _iniciarCronometro() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        final elapsed = DateTime.now().difference(_inicioEntrenamientoTimestamp).inSeconds;
        setState(() {
          _segundosTranscurridos = elapsed > 0 ? elapsed : 0;
        });
        _actualizarDescanso();
      }
    });
  }

  List<SerieRealizada> _deduplicarSeries(List<SerieRealizada> seriesFuente, String ejId) {
    final Map<int, SerieRealizada> mapa = {};
    for (final s in seriesFuente) {
      if (!mapa.containsKey(s.numeroSerie)) {
        mapa[s.numeroSerie] = s;
      }
    }
    final unicas = mapa.values.toList();
    unicas.sort((a, b) => a.numeroSerie.compareTo(b.numeroSerie));

    final List<SerieRealizada> res = [];
    for (int i = 0; i < unicas.length; i++) {
      final s = unicas[i];
      res.add(SerieRealizada(
        id: 'sr_${ejId}_${i + 1}_${DateTime.now().millisecondsSinceEpoch}_$i',
        ejercicioId: ejId,
        numeroSerie: i + 1,
        repeticiones: s.repeticiones,
        pesoKg: s.pesoKg,
        rir: s.rir,
        descansoSegundos: s.descansoSegundos,
      ));
    }
    return res;
  }

  Future<void> _prepararEjercicios() async {
    // 0. Intentar cargar borrador previo en segundo plano si existe
    try {
      final prefs = await _prefs;
      String? draftString = prefs.getString('gymbro_draft_${widget.rutina.id}');

      // Validar integridad mediante checksum; recuperar desde backup si está corrupto
      if (draftString != null && draftString.isNotEmpty) {
        try {
          final decoded = jsonDecode(draftString) as Map<String, dynamic>;
          final storedChecksum = decoded['checksum'] as int?;
          if (storedChecksum != null) {
            final decodedSinChecksum = Map<String, dynamic>.from(decoded)..remove('checksum');
            final calculado = _calcularChecksum(decodedSinChecksum);
            if (calculado != storedChecksum) {
              debugPrint('⚠️ GymBro: checksum inválido en borrador, intentando recuperar backup...');
              draftString = prefs.getString('gymbro_draft_${widget.rutina.id}_bak');
            }
          }
        } catch (_) {
          // JSON malformado → intentar backup
          draftString = prefs.getString('gymbro_draft_${widget.rutina.id}_bak');
        }
      }

      if (draftString != null && draftString.isNotEmpty) {
        final draft = jsonDecode(draftString) as Map<String, dynamic>;
        final inicioMs = draft['inicioTimestampMs'] as int?;
        if (inicioMs != null) {
          _inicioEntrenamientoTimestamp = DateTime.fromMillisecondsSinceEpoch(inicioMs);
        } else {
          _inicioEntrenamientoTimestamp = DateTime.now().subtract(Duration(seconds: draft['segundosTranscurridos'] as int? ?? 0));
        }
        EntrenamientoManager.instance.inicioTimestamp = _inicioEntrenamientoTimestamp;

        final finDescansoMs = draft['finDescansoTimestampMs'] as int?;
        if (finDescansoMs != null) {
          _finDescansoTimestamp = DateTime.fromMillisecondsSinceEpoch(finDescansoMs);
          _actualizarDescanso();
        }

        final savedSecs = DateTime.now().difference(_inicioEntrenamientoTimestamp).inSeconds;
        final savedSeriesComp = Map<String, bool>.from(draft['seriesCompletadas'] as Map? ?? {});

        final rawEjercicios = draft['ejercicios'] as List<dynamic>? ?? [];
        final List<EjercicioEnSesion> ejerciciosCargados = [];

        for (final rawEj in rawEjercicios) {
          final ejMap = rawEj as Map<String, dynamic>;
          final ejIdStr = ejMap['ejercicioId'].toString();
          if (ejerciciosCargados.any((e) => e.ejercicio.id == ejIdStr)) continue;

          Ejercicio? ejDelCatalogo;
          try {
            ejDelCatalogo = await _ejercicioService.obtenerPorId(ejIdStr);
          } catch (_) {}

          final bool esDobleVal = (ejMap['es_peso_doble'] == true || ejMap['es_peso_doble'] == 1) || (ejDelCatalogo?.esPesoDoble ?? false);

          final ejObj = Ejercicio(
            id: ejIdStr,
            nombre: ejMap['ejercicioNombre'] ?? ejDelCatalogo?.nombre ?? '',
            descripcion: ejMap['descripcion'] ?? ejDelCatalogo?.descripcion ?? '',
            romCm: (ejMap['romCm'] as num? ?? ejDelCatalogo?.romCm ?? 25.0).toDouble(),
            tipoMovimiento: TipoMovimientoApi.desdeApi(ejMap['tipoMovimiento']),
            musculosImplicados: List<String>.from(ejMap['musculos'] ?? ejDelCatalogo?.musculosImplicados ?? []),
            imagenUrl: ejMap['imagenUrl'] ?? ejDelCatalogo?.imagenUrl,
            esPesoDoble: esDobleVal,
          );

          final rawSeries = ejMap['series'] as List<dynamic>? ?? [];
          final List<SerieRealizada> seriesPrevias = rawSeries.map((s) => SerieRealizada(
            id: s['id'].toString(),
            ejercicioId: s['ejercicioId'].toString(),
            numeroSerie: s['numeroSerie'] as int? ?? 1,
            repeticiones: s['repeticiones'] as int? ?? 10,
            pesoKg: (s['pesoKg'] as num? ?? 0).toDouble(),
            descansoSegundos: s['descansoSegundos'] as int? ?? 90,
          )).toList();

          final seriesDeduplicadas = _deduplicarSeries(seriesPrevias, ejIdStr);

          ejerciciosCargados.add(EjercicioEnSesion(
            id: 'es_${ejObj.id}_${DateTime.now().millisecondsSinceEpoch}',
            ejercicio: ejObj,
            series: seriesDeduplicadas,
          ));
        }

        if (ejerciciosCargados.isNotEmpty) {
          if (mounted) {
            setState(() {
              _segundosTranscurridos = savedSecs > 0 ? savedSecs : 0;
              _seriesCompletadas.addAll(savedSeriesComp);
              _ejerciciosEnSesion = ejerciciosCargados;
              _cargandoUltimaSesion = false;
            });
          }
          return;
        }
      }
    } catch (e) {
      debugPrint('Error cargando borrador: $e');
    }

    final personaIdVal = widget.rutina.personaId.isNotEmpty ? widget.rutina.personaId : '1';
    final ultimaSesion = await _sesionService.obtenerUltimaSesionDeRutina(widget.rutina.id, personaId: personaIdVal);

    final List<EjercicioEnSesion> listaPreparada = [];

    for (final item in widget.rutina.ejerciciosConfigurados) {
      if (listaPreparada.any((e) => e.ejercicio.id == item.ejercicio.id)) continue;

      Ejercicio? ejDelCatalogo;
      try {
        ejDelCatalogo = await _ejercicioService.obtenerPorId(item.ejercicio.id);
      } catch (_) {}

      final ejFinal = ejDelCatalogo ?? item.ejercicio;

      List<SerieRealizada> seriesFuente = [];

      // 1. Intentar cargar de la última sesión realizada de esta misma rutina
      if (ultimaSesion != null) {
        final ejUltimo = ultimaSesion.ejercicios
            .where((e) => e.ejercicio.id == ejFinal.id)
            .firstOrNull;

        if (ejUltimo != null && ejUltimo.series.isNotEmpty) {
          seriesFuente = ejUltimo.series;
        }
      }

      // 2. Si es un ejercicio nuevo en esta rutina, buscar la última vez que se realizó en CUALQUIER rutina
      if (seriesFuente.isEmpty) {
        final ultimoRegistro = await _sesionService.obtenerUltimoRegistroDeEjercicio(ejFinal.id, personaId: personaIdVal);
        if (ultimoRegistro != null && ultimoRegistro.series.isNotEmpty) {
          seriesFuente = ultimoRegistro.series;
        }
      }

      // 3. Si no hay historial previo del ejercicio, usar la plantilla de la rutina
      if (seriesFuente.isEmpty) {
        seriesFuente = item.series;
      }

      final seriesCopiadas = _deduplicarSeries(seriesFuente, ejFinal.id);

      // 4. Si aún así no hay series, asegurar al menos 1 serie por defecto
      if (seriesCopiadas.isEmpty) {
        seriesCopiadas.add(
          SerieRealizada(
            id: 'sr_${ejFinal.id}_1_${DateTime.now().millisecondsSinceEpoch}',
            ejercicioId: ejFinal.id,
            numeroSerie: 1,
            repeticiones: 10,
            pesoKg: 0,
            descansoSegundos: 90,
          ),
        );
      }

      listaPreparada.add(
        EjercicioEnSesion(
          id: 'es_${ejFinal.id}_${DateTime.now().millisecondsSinceEpoch}',
          ejercicio: ejFinal,
          series: seriesCopiadas,
        ),
      );
    }

    if (mounted) {
      setState(() {
        _ejerciciosEnSesion = listaPreparada;
        _cargandoUltimaSesion = false;
      });
    }
  }

  String _formatearTiempo(int segundosTotales) {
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

  void _anadirSerie(EjercicioEnSesion ejSesion) {
    setState(() {
      final proximoNumero = ejSesion.series.length + 1;
      final ultimaSerie = ejSesion.series.isNotEmpty ? ejSesion.series.last : null;
      final newId = 'sr_${ejSesion.ejercicio.id}_${proximoNumero}_${DateTime.now().millisecondsSinceEpoch}';

      ejSesion.series.add(
        SerieRealizada(
          id: newId,
          ejercicioId: ejSesion.ejercicio.id,
          numeroSerie: proximoNumero,
          repeticiones: ultimaSerie?.repeticiones ?? 10,
          pesoKg: ultimaSerie?.pesoKg ?? 0,
          descansoSegundos: ultimaSerie?.descansoSegundos ?? 90,
        ),
      );
    });
    _guardarBorrador();
  }

  Future<void> _mostrarDialogoAgregarEjercicio() async {
    final ejerciciosDisponibles = await _ejercicioService.obtenerTodos();
    final conteoEjercicios = await _sesionService.obtenerConteoUsoEjercicios();
    if (!mounted) return;

    String busqueda = '';
    String filtroMusculo = 'Todos';
    String filtroEquipamiento = 'Todos';
    String filtroTipo = 'Todos';
    const List<String> gruposMusculares = [
      'Todos', 'Pecho', 'Espalda', 'Cuadriceps', 'Femoral', 'Gemelos', 'Aductores', 'Gluteos', 'Biceps', 'Triceps', 'Hombros', 'Antebrazos', 'Abdomen'
    ];
    List<String> opcionesEquipamiento = ['Todos', 'Máquina', 'Polea', 'Mancuerna', 'Barra', 'Corporal'];
    List<String> opcionesTipo = ['Todos', 'Unilateral', 'Bilateral'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctxState, setModalState) {
            final filtrados = ejerciciosDisponibles.where((e) {
              final term = busqueda.toLowerCase();
              final coincideBusqueda = e.nombre.toLowerCase().contains(term) ||
                  e.grupoPrincipal.toLowerCase().contains(term);
              final coincideMusculo = filtroMusculo == 'Todos' ||
                  e.musculosImplicados.any((m) => m.toLowerCase().contains(filtroMusculo.toLowerCase())) ||
                  e.grupoPrincipal.toLowerCase().contains(filtroMusculo.toLowerCase());
              final coincideEquipamiento = filtroEquipamiento == 'Todos' ||
                  e.equipamiento.etiqueta.toLowerCase() == filtroEquipamiento.toLowerCase();
              final coincideTipo = filtroTipo == 'Todos' ||
                  e.tipoMovimiento.name.toLowerCase() == filtroTipo.toLowerCase();
              return coincideBusqueda && coincideMusculo && coincideEquipamiento && coincideTipo;
            }).toList();

            final viewPaddingBottom = MediaQuery.of(ctx).viewPadding.bottom;
            final viewInsetsBottom = MediaQuery.of(ctx).viewInsets.bottom;
            final bottomPadding = viewInsetsBottom > 0 ? viewInsetsBottom + 16 : (viewPaddingBottom > 0 ? viewPaddingBottom + 20 : 32.0);

            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.textoSecundario.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Añadir Ejercicio a Sesión',
                        style: TextStyle(
                          color: AppColors.texto,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: Icon(Icons.add_circle_outline, color: AppColors.tarjeta),
                            tooltip: 'Crear nuevo ejercicio',
                            onPressed: () async {
                              final nuevo = await CrearEjercicioModal.mostrar(context);
                              if (nuevo != null && mounted) {
                                Navigator.pop(ctx);
                                _mostrarInformacionYAnadirEjercicioDialog(nuevo);
                              }
                            },
                          ),
                          IconButton(
                            icon: Icon(Icons.close, color: AppColors.textoSecundario),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                  TextField(
                    style: TextStyle(color: AppColors.texto),
                    decoration: InputDecoration(
                      hintText: 'Buscar ejercicio por nombre...',
                      hintStyle: TextStyle(color: AppColors.textoSecundario),
                      prefixIcon: Icon(Icons.search, color: AppColors.tarjeta),
                      fillColor: AppColors.fondo,
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      setModalState(() {
                        busqueda = val;
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: gruposMusculares.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final musculo = gruposMusculares[index];
                        final seleccionado = filtroMusculo == musculo;
                        final imgPath = Ejercicio.getGrupoMuscularAssetPath(musculo);
                        return ChoiceChip(
                          avatar: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              imgPath,
                              width: 18,
                              height: 18,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.fitness_center,
                                size: 14,
                                color: seleccionado ? AppColors.negroTexto : AppColors.tarjeta,
                              ),
                            ),
                          ),
                          label: Text(musculo, style: TextStyle(fontSize: 11)),
                          selected: seleccionado,
                          onSelected: (_) => setModalState(() => filtroMusculo = musculo),
                          selectedColor: AppColors.tarjeta,
                          backgroundColor: AppColors.fondo,
                          labelStyle: TextStyle(
                            color: seleccionado ? AppColors.negroTexto : AppColors.texto,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      },
                    ),
                  ),
                  SizedBox(height: 6),
                  Row(
                    children: [
                      Text('Equipamiento:', style: TextStyle(color: AppColors.textoSecundario, fontSize: 11, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SizedBox(
                          height: 30,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: opcionesEquipamiento.length,
                            separatorBuilder: (_, __) => SizedBox(width: 6),
                            itemBuilder: (context, i) {
                              final eq = opcionesEquipamiento[i];
                              final seleccionado = filtroEquipamiento == eq;
                              return ChoiceChip(
                                label: Text(eq, style: TextStyle(fontSize: 10)),
                                selected: seleccionado,
                                onSelected: (_) => setModalState(() => filtroEquipamiento = eq),
                                selectedColor: AppColors.tarjeta,
                                backgroundColor: AppColors.fondo,
                                labelStyle: TextStyle(
                                  color: seleccionado ? AppColors.negroTexto : AppColors.texto,
                                  fontWeight: FontWeight.bold,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Row(
                    children: [
                      Text('Tipo:', style: TextStyle(color: AppColors.textoSecundario, fontSize: 11, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SizedBox(
                          height: 30,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: opcionesTipo.length,
                            separatorBuilder: (_, __) => SizedBox(width: 6),
                            itemBuilder: (context, i) {
                              final t = opcionesTipo[i];
                              final seleccionado = filtroTipo == t;
                              return ChoiceChip(
                                label: Text(t, style: TextStyle(fontSize: 10)),
                                selected: seleccionado,
                                onSelected: (_) => setModalState(() => filtroTipo = t),
                                selectedColor: AppColors.tarjeta,
                                backgroundColor: AppColors.fondo,
                                labelStyle: TextStyle(
                                  color: seleccionado ? AppColors.negroTexto : AppColors.texto,
                                  fontWeight: FontWeight.bold,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Expanded(
                    child: filtrados.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'No se encontraron ejercicios',
                                  style: TextStyle(color: AppColors.textoSecundario),
                                ),
                                const SizedBox(height: 12),
                                TextButton.icon(
                                  icon: Icon(Icons.add_circle_outline, color: AppColors.tarjeta),
                                  label: Text(
                                    'Crear ejercicio propio',
                                    style: TextStyle(color: AppColors.tarjeta, fontWeight: FontWeight.bold),
                                  ),
                                  onPressed: () async {
                                    final nuevo = await CrearEjercicioModal.mostrar(context);
                                    if (nuevo != null && mounted) {
                                      Navigator.pop(ctx);
                                      _mostrarInformacionYAnadirEjercicioDialog(nuevo);
                                    }
                                  },
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            itemCount: filtrados.length,
                            itemBuilder: (context, idx) {
                              final ej = filtrados[idx];
                              final yaAnadido = _ejerciciosEnSesion.any((e) => e.ejercicio.id == ej.id);
                              return ListTile(
                                leading: EjercicioImageWidget(
                                  ejercicio: ej,
                                  width: 44,
                                  height: 44,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                title: Text(
                                  ej.nombre,
                                  style: TextStyle(
                                    color: yaAnadido ? AppColors.textoSecundario : AppColors.texto,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  '${ej.grupoPrincipal} • ${ej.musculosImplicados.join(', ')}',
                                  style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (yaAnadido) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.acento.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'Añadido',
                                          style: TextStyle(
                                            color: AppColors.acento,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.tarjeta.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.3)),
                                      ),
                                      child: Text(
                                        '${conteoEjercicios[ej.id] ?? 0}',
                                        style: TextStyle(
                                          color: AppColors.tarjeta,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.info_outline, color: AppColors.tarjeta),
                                  ],
                                ),
                                onTap: () {
                                  if (yaAnadido) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('El ejercicio "${ej.nombre}" ya está en este entrenamiento.'),
                                        backgroundColor: Colors.orangeAccent,
                                      ),
                                    );
                                    return;
                                  }
                                  Navigator.pop(ctx);
                                  _mostrarInformacionYAnadirEjercicioDialog(ej);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _mostrarInformacionYAnadirEjercicioDialog(Ejercicio ej) async {
    final yaAnadido = _ejerciciosEnSesion.any((e) => e.ejercicio.id == ej.id);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        bool mostrarFotoMusculo = false;

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final viewPaddingBottom = MediaQuery.of(ctx).viewPadding.bottom;
            final viewInsetsBottom = MediaQuery.of(ctx).viewInsets.bottom;
            final bottomPadding = viewInsetsBottom > 0 ? viewInsetsBottom + 16 : (viewPaddingBottom > 0 ? viewPaddingBottom + 20 : 24.0);
            final musculoPrincipal = ej.musculosImplicados.isNotEmpty
                ? ej.musculosImplicados.first
                : ej.grupoPrincipal;
            final musculoImgPath = Ejercicio.getGrupoMuscularAssetPath(musculoPrincipal);

            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              padding: EdgeInsets.fromLTRB(20, 16, 20, bottomPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.textoSecundario.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  label: Text('Foto Ejercicio'),
                                  selected: !mostrarFotoMusculo,
                                  onSelected: (_) => setModalState(() => mostrarFotoMusculo = false),
                                  selectedColor: AppColors.tarjeta,
                                  backgroundColor: AppColors.fondo,
                                  labelStyle: TextStyle(
                                    color: !mostrarFotoMusculo ? AppColors.negroTexto : AppColors.texto,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: ChoiceChip(
                                  label: Text('Músculo (' + musculoPrincipal + ')'),
                                  selected: mostrarFotoMusculo,
                                  onSelected: (_) => setModalState(() => mostrarFotoMusculo = true),
                                  selectedColor: AppColors.tarjeta,
                                  backgroundColor: AppColors.fondo,
                                  labelStyle: TextStyle(
                                    color: mostrarFotoMusculo ? AppColors.negroTexto : AppColors.texto,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          GestureDetector(
                            onTap: () => setModalState(() => mostrarFotoMusculo = !mostrarFotoMusculo),
                            child: SizedBox(
                              height: 180,
                              width: double.infinity,
                              child: mostrarFotoMusculo
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Container(
                                        color: AppColors.fondo,
                                        child: Image.asset(
                                          musculoImgPath,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.fitness_center, size: 48, color: AppColors.tarjeta),
                                              SizedBox(height: 8),
                                              Text(
                                                'Imagen de músculo no disponible',
                                                style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    )
                                  : EjercicioImageWidget(
                                      ejercicio: ej,
                                      height: 180,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ej.nombre,
                                      style: TextStyle(
                                        color: AppColors.texto,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    SizedBox(height: 6),
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.tarjeta.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        ej.grupoPrincipal.toUpperCase(),
                                        style: TextStyle(
                                          color: AppColors.tarjeta,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.open_in_new, color: AppColors.acento),
                                tooltip: 'Ver historial completo',
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => EjercicioDetailScreen(ejercicio: ej),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          SizedBox(height: 14),
                          Text(
                            'MÚSCULOS IMPLICADOS',
                            style: TextStyle(color: AppColors.textoSecundario, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: ej.musculosImplicados.map((m) {
                              return Chip(
                                backgroundColor: AppColors.fondo,
                                side: BorderSide.none,
                                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                label: Text(m, style: TextStyle(color: AppColors.texto, fontSize: 12)),
                              );
                            }).toList(),
                          ),
                          SizedBox(height: 14),
                          Text(
                            'DESCRIPCIÓN Y TÉCNICA',
                            style: TextStyle(color: AppColors.textoSecundario, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 6),
                          Text(
                            ej.descripcion.isNotEmpty ? ej.descripcion : 'Sin descripción registrada para este ejercicio.',
                            style: TextStyle(color: AppColors.texto, fontSize: 13, height: 1.4),
                          ),
                          SizedBox(height: 14),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: yaAnadido ? AppColors.fondo : AppColors.tarjeta,
                      foregroundColor: yaAnadido ? AppColors.textoSecundario : AppColors.negroTexto,
                      minimumSize: Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: Icon(yaAnadido ? Icons.check_circle : Icons.add_circle, color: yaAnadido ? AppColors.textoSecundario : AppColors.negroTexto),
                    label: Text(
                      yaAnadido ? 'EJERCICIO YA AÑADIDO' : 'AÑADIR A ESTE ENTRENAMIENTO',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                    ),
                    onPressed: yaAnadido ? null : () {
                      Navigator.pop(ctx);
                      _anadirEjercicioEnSesion(ej);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }


  Future<void> _anadirEjercicioEnSesion(Ejercicio ej) async {
    if (_ejerciciosEnSesion.any((e) => e.ejercicio.id == ej.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('El ejercicio "${ej.nombre}" ya está en este entrenamiento.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    Ejercicio? ejFull;
    try {
      ejFull = await _ejercicioService.obtenerPorId(ej.id);
    } catch (_) {}
    final ejFinal = ejFull ?? ej;

    final personaIdVal = widget.rutina.personaId.isNotEmpty ? widget.rutina.personaId : '1';
    final ultimoRegistro = await _sesionService.obtenerUltimoRegistroDeEjercicio(ejFinal.id, personaId: personaIdVal);

    List<SerieRealizada> seriesNuevas = [];
    if (ultimoRegistro != null && ultimoRegistro.series.isNotEmpty) {
      seriesNuevas = _deduplicarSeries(ultimoRegistro.series, ejFinal.id);
    } else {
      for (int k = 1; k <= 3; k++) {
        seriesNuevas.add(SerieRealizada(
          id: 'sr_${ejFinal.id}_${k}_${DateTime.now().millisecondsSinceEpoch}_$k',
          ejercicioId: ejFinal.id,
          numeroSerie: k,
          repeticiones: 10,
          pesoKg: 20,
          descansoSegundos: 90,
        ));
      }
    }

    setState(() {
      _ejerciciosEnSesion.add(EjercicioEnSesion(
        id: 'es_${ejFinal.id}_${DateTime.now().millisecondsSinceEpoch}',
        ejercicio: ejFinal,
        series: seriesNuevas,
      ));
    });
    _guardarBorrador();
  }

  Future<void> _mostrarMenuEjercicio(int index) async {
    final ejSesion = _ejerciciosEnSesion[index];
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.superficie,
        title: Text('¿Eliminar Ejercicio?', style: TextStyle(color: AppColors.texto)),
        content: Text(
          '¿Estás seguro de que deseas eliminar "${ejSesion.ejercicio.nombre}" y todas sus series de este entrenamiento?',
          style: TextStyle(color: AppColors.textoSecundario),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('CANCELAR', style: TextStyle(color: AppColors.textoSecundario)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ELIMINAR', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      setState(() {
        _ejerciciosEnSesion.removeAt(index);
        for (final serie in ejSesion.series) {
          _seriesCompletadas.remove(serie.id);
        }
      });
      _guardarBorradorDebounced();
    }
  }

  Future<void> _eliminarSerie(EjercicioEnSesion ejSesion, int index) async {
    if (ejSesion.series.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cada ejercicio debe conservar al menos 1 serie'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    final serieTarget = ejSesion.series[index];
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.superficie,
        title: Text('¿Eliminar Serie?', style: TextStyle(color: AppColors.texto)),
        content: Text(
          '¿Estás seguro de que deseas eliminar la Serie #${serieTarget.numeroSerie} (${serieTarget.repeticiones} reps @ ${serieTarget.pesoKg}kg)?',
          style: TextStyle(color: AppColors.textoSecundario),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('CANCELAR', style: TextStyle(color: AppColors.textoSecundario)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ELIMINAR', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      setState(() {
        final eliminada = ejSesion.series.removeAt(index);
        _seriesCompletadas.remove(eliminada.id);
        for (int i = 0; i < ejSesion.series.length; i++) {
          ejSesion.series[i].numeroSerie = i + 1;
        }
      });
      _guardarBorrador();
    }
  }

  Future<void> _finalizarEntrenamiento() async {
    int totalSeries = 0;
    int seriesCompletadasCount = 0;

    for (final ej in _ejerciciosEnSesion) {
      for (final s in ej.series) {
        totalSeries++;
        if (_seriesCompletadas[s.id] == true) {
          seriesCompletadasCount++;
        }
      }
    }

    final int sinCompletarCount = totalSeries - seriesCompletadasCount;

    if (sinCompletarCount > 0) {
      final confirmarIncompletas = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.superficie,
          title: Text('Series sin completar', style: TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold)),
          content: Text(
            'Hay $sinCompletarCount series sin marcar como hechas.\n\n'
            'Si finalizas ahora, las series no completadas se ELIMINARÁN del registro de esta sesión.\n'
            '¿Deseas guardar únicamente las $seriesCompletadasCount series completadas y finalizar?',
            style: TextStyle(color: AppColors.textoSecundario),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('SEGUIR ENTRENANDO', style: TextStyle(color: AppColors.textoSecundario)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orangeAccent),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('GUARDAR Y DESCARTAR INCOMPLETAS', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (confirmarIncompletas != true) {
        return;
      }
    } else {
      final confirmarFinalizar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.superficie,
          title: Text('¿Finalizar Entrenamiento?', style: TextStyle(color: AppColors.texto)),
          content: Text(
            '¡Buen trabajo! Has completado ${_formatearTiempo(_segundosTranscurridos)} de entrenamiento.\n¿Deseas guardar el registro?',
            style: TextStyle(color: AppColors.textoSecundario),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('SEGUIR ENTRENANDO', style: TextStyle(color: AppColors.textoSecundario)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.tarjeta),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('GUARDAR Y FINALIZAR', style: TextStyle(color: AppColors.negroTexto, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (confirmarFinalizar != true) {
        return;
      }
    }

    // Filtrar únicamente las series completadas
    final List<EjercicioEnSesion> ejerciciosProcesados = [];
    for (final ej in _ejerciciosEnSesion) {
      final seriesCompletadas = ej.series.where((s) => _seriesCompletadas[s.id] == true).toList();
      if (seriesCompletadas.isNotEmpty) {
        for (int i = 0; i < seriesCompletadas.length; i++) {
          seriesCompletadas[i].numeroSerie = i + 1;
        }
        ejerciciosProcesados.add(
          EjercicioEnSesion(
            id: ej.id,
            ejercicio: ej.ejercicio,
            series: seriesCompletadas,
          ),
        );
      }
    }

    if (ejerciciosProcesados.isEmpty && seriesCompletadasCount > 0) {
      ejerciciosProcesados.addAll(_ejerciciosEnSesion);
    }

    setState(() => _isSaving = true);
    _timer.cancel();

    try {
      // Validar coherencia de los datos antes de escribir en la base de datos
      if (!_validarDatosSesion(ejerciciosProcesados)) {
        if (mounted) {
          setState(() => _isSaving = false);
          _iniciarCronometro();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Error: los datos del entrenamiento no son válidos. Verifica tus series.'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      final personaIdVal = widget.rutina.personaId.isNotEmpty ? widget.rutina.personaId : '1';
      final sesion = SesionEntrenamiento(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        personaId: personaIdVal,
        rutinaId: widget.rutina.id,
        nombre: widget.rutina.nombre,
        fecha: DateTime.now(),
        ejercicios: ejerciciosProcesados,
        duracionTotal: Duration(seconds: _segundosTranscurridos.clamp(0, 86400)),
      );

      await _sesionService.crear(sesion);
      GlobalDataEvent.instance.notifyDataChanged();
      await _limpiarBorrador();
      EntrenamientoManager.instance.finalizar();

      if (mounted) {
        await _mostrarResumenEntrenamientoDialog(sesion);
        if (mounted) {
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        _iniciarCronometro();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar el entrenamiento: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _mostrarResumenEntrenamientoDialog(SesionEntrenamiento sesion) async {
    final ton = CalculadoraEntrenamiento.tonelaje(sesion);
    final cal = CalculadoraEntrenamiento.caloriasEstimadas(sesion);
    final int totalSeries = sesion.ejercicios.fold(0, (sum, e) => sum + e.series.length);
    final comparacion = ComparadorTonelaje.obtenerComparacion(ton);

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return ConfettiWidget(
          child: AlertDialog(
            backgroundColor: AppColors.superficie,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Column(
              children: [
                Text('🏆', style: TextStyle(fontSize: 48)),
                SizedBox(height: 8),
                Text(
                  '¡ENTRENAMIENTO COMPLETADO!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.tarjeta,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    (sesion.nombre ?? 'Entrenamiento').toUpperCase(),
                    style: TextStyle(
                      color: AppColors.texto,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    DateFormat('dd/MM/yyyy • HH:mm').format(sesion.fecha),
                    style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                  ),
                  SizedBox(height: 16),
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.fondo,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      children: [
                        _ItemResumenEntrenamiento(
                          icon: Icons.timer_outlined,
                          titulo: 'Duración total',
                          valor: '${sesion.duracionTotal?.inMinutes ?? 0} min ${((sesion.duracionTotal?.inSeconds ?? 0) % 60)} s',
                        ),
                        Divider(color: AppColors.superficie, height: 16),
                        _ItemResumenEntrenamiento(
                          icon: Icons.fitness_center,
                          titulo: 'Tonelaje levantado',
                          valor: '${ton.toStringAsFixed(0)} kg',
                        ),
                        SizedBox(height: 8),
                        Container(
                          padding: EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.tarjeta.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              Text('💡', style: TextStyle(fontSize: 16)),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Equivale a levantar $comparacion',
                                  style: TextStyle(
                                    color: AppColors.texto,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(color: AppColors.superficie, height: 16),
                        _ItemResumenEntrenamiento(
                          icon: Icons.local_fire_department,
                          titulo: 'Calorías estimadas',
                          valor: '~ ${cal.toStringAsFixed(0)} kcal',
                        ),
                        SizedBox(height: 8),
                        Container(
                          padding: EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.acento.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.acento.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ComparadorCalorias.comparar(cal),
                                  style: TextStyle(
                                    color: AppColors.texto,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(color: AppColors.superficie, height: 16),
                        _ItemResumenEntrenamiento(
                          icon: Icons.format_list_bulleted,
                          titulo: 'Ejercicios realizados',
                          valor: '${sesion.ejercicios.length} ejercicios',
                        ),
                        Divider(color: AppColors.superficie, height: 16),
                        _ItemResumenEntrenamiento(
                          icon: Icons.check_circle_outline,
                          titulo: 'Series completadas',
                          valor: '$totalSeries series',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.tarjeta,
                  foregroundColor: AppColors.negroTexto,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('¡CONTINUAR!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _cancelarEntrenamiento() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.superficie,
        title: Text('¿Cancelar Entrenamiento?', style: TextStyle(color: Colors.redAccent)),
        content: Text(
          'Si cancelas ahora, no se guardarán los datos ni el tiempo transcurrido de esta sesión.',
          style: TextStyle(color: AppColors.textoSecundario),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('CONTINUAR ENTRENANDO', style: TextStyle(color: AppColors.textoSecundario)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('CANCELAR Y SALIR', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmar == true && mounted) {
      _timer.cancel();
      await _limpiarBorrador();
      EntrenamientoManager.instance.finalizar();
      if (!mounted) return;
      Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _minimizarEntrenamiento();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.fondo,
        appBar: AppBar(
          backgroundColor: AppColors.superficie,
          elevation: 2,
          automaticallyImplyLeading: false,
          title: Text(
            widget.rutina.nombre.toUpperCase(),
            style: TextStyle(color: AppColors.texto, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          actions: [
            IconButton(
              icon: Icon(Icons.picture_in_picture_alt, color: AppColors.tarjeta),
              tooltip: 'Poner en segundo plano',
              onPressed: _minimizarEntrenamiento,
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.tarjeta,
                foregroundColor: AppColors.negroTexto,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _mostrarModalReordenarEjercicios,
              icon: const Icon(Icons.reorder, size: 18),
              label: const Text('ORDENAR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              // Cronómetro vivo superior con descansos centrados y botón añadir ejercicio
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.superficie,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.tarjeta.withValues(alpha: 0.15),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: SizedBox(
                  height: 48,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // Cronómetros desplazados a la izquierda
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        padding: const EdgeInsets.only(left: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            // Cronómetro principal
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.timer, color: AppColors.tarjeta, size: 20),
                                const SizedBox(width: 4),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'TIEMPO',
                                      style: TextStyle(
                                        color: AppColors.textoSecundario,
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    Text(
                                      _formatearTiempo(_segundosTranscurridos),
                                      style: TextStyle(
                                        color: AppColors.tarjeta,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'monospace',
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),

                            // Contador de descanso activo (aparece al lado)
                            if (_segundosDescansoRestantes != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.orangeAccent),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.hourglass_top, color: Colors.orangeAccent, size: 14),
                                    const SizedBox(width: 3),
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text('DESCANSO', style: TextStyle(color: Colors.orangeAccent, fontSize: 7, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                                        Text(
                                          _formatearTiempo(_segundosDescansoRestantes!),
                                          style: const TextStyle(color: Colors.orangeAccent, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'monospace', letterSpacing: 0.2),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Botón añadir ejercicio fijado a la derecha
                      Positioned(
                        right: 0,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.tarjeta,
                            foregroundColor: AppColors.negroTexto,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: _mostrarDialogoAgregarEjercicio,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('EJERCICIO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Lista de ejercicios y series configurables
              Expanded(
                child: _cargandoUltimaSesion
                    ? Center(child: CircularProgressIndicator())
                    : _ejerciciosEnSesion.isEmpty
                        ? Center(
                            child: Text(
                              'No hay ejercicios en este entrenamiento',
                              style: TextStyle(color: AppColors.textoSecundario),
                            ),
                          )
                    : ListView.separated(
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: _ejerciciosEnSesion.length,
                        separatorBuilder: (_, __) => SizedBox(height: 16),
                        itemBuilder: (context, i) {
                          final ejSesion = _ejerciciosEnSesion[i];
                          return Container(
                            padding: EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.superficie,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.2)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Cabecera del ejercicio (click para ver detalles)
                                InkWell(
                                  onLongPress: () => _mostrarMenuEjercicio(i),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (ctx) => EjercicioDetailScreen(ejercicio: ejSesion.ejercicio),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: AppColors.tarjeta.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '#${i + 1}',
                                          style: TextStyle(
                                            color: AppColors.tarjeta,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      EjercicioImageWidget(
                                        ejercicio: ejSesion.ejercicio,
                                        width: 44,
                                        height: 44,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              ejSesion.ejercicio.nombre,
                                              style: TextStyle(
                                                color: AppColors.texto,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            Text(
                                              '${ejSesion.ejercicio.equipamiento.etiqueta} • ${ejSesion.ejercicio.musculosImplicados.join(", ")}',
                                              style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(Icons.info_outline, color: AppColors.tarjeta, size: 20),
                                    ],
                                  ),
                                ),
                                SizedBox(height: 12),

                                // Encabezado de la tabla de series
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Row(
                                    children: [
                                      SizedBox(width: 44, child: Text('Serie', style: TextStyle(color: AppColors.textoSecundario, fontWeight: FontWeight.bold, fontSize: 11))),
                                      Expanded(child: Text('Reps', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textoSecundario, fontWeight: FontWeight.bold, fontSize: 11))),
                                      Expanded(child: Text('Peso (kg)', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textoSecundario, fontWeight: FontWeight.bold, fontSize: 11))),
                                      Expanded(child: Text('Descanso (s)', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textoSecundario, fontWeight: FontWeight.bold, fontSize: 11))),
                                      SizedBox(width: 60, child: Text('Hecho', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textoSecundario, fontWeight: FontWeight.bold, fontSize: 11))),
                                    ],
                                  ),
                                ),
                                Divider(color: AppColors.fondo, height: 14),

                                // Filas editables de series
                                ListView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: ejSesion.series.length,
                                  itemBuilder: (ctx, sIndex) {
                                    final serie = ejSesion.series[sIndex];

                                    return StatefulBuilder(
                                      builder: (rowCtx, setRowState) {
                                        final completada = _seriesCompletadas[serie.id] ?? false;

                                        return GestureDetector(
                                          onLongPress: () => _eliminarSerie(ejSesion, sIndex),
                                          onDoubleTap: () => _eliminarSerie(ejSesion, sIndex),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 150),
                                            margin: const EdgeInsets.symmetric(vertical: 3),
                                            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                                            decoration: BoxDecoration(
                                              color: completada
                                                  ? Colors.green.withValues(alpha: 0.12)
                                                  : Colors.transparent,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 44,
                                                  child: Text(
                                                    '#${serie.numeroSerie}',
                                                    style: TextStyle(
                                                      color: completada ? Colors.green : AppColors.tarjeta,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                // Campo Repeticiones
                                                Expanded(
                                                  child: Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                                    child: _CampoEntradaSerie(
                                                      key: ValueKey('reps_${serie.id}'),
                                                      initialValue: serie.repeticiones.toString(),
                                                      keyboardType: TextInputType.number,
                                                      inputFormatters: [
                                                        FilteringTextInputFormatter.digitsOnly,
                                                        LengthLimitingTextInputFormatter(2),
                                                      ],
                                                      style: TextStyle(
                                                        color: completada ? Colors.green : AppColors.texto,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                      onChanged: (val) {
                                                        final n = int.tryParse(val);
                                                        if (n != null && n > 0) {
                                                          setState(() {
                                                            serie.repeticiones = n;
                                                          });
                                                          _guardarBorrador();
                                                        }
                                                      },
                                                    ),
                                                  ),
                                                ),
                                                // Campo Peso (kg)
                                                Expanded(
                                                  child: Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                                    child: _CampoEntradaSerie(
                                                      key: ValueKey('peso_${serie.id}'),
                                                      initialValue: serie.pesoKg == 0 ? '0' : (serie.pesoKg % 1 == 0 ? serie.pesoKg.toInt().toString() : serie.pesoKg.toString()),
                                                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                                                      inputFormatters: [
                                                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                                                        LengthLimitingTextInputFormatter(5),
                                                      ],
                                                      style: TextStyle(
                                                        color: completada ? Colors.green : AppColors.texto,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                      onChanged: (val) {
                                                        final p = double.tryParse(val.replaceAll(',', '.'));
                                                        if (p != null && p >= 0) {
                                                          setState(() {
                                                            serie.pesoKg = p;
                                                          });
                                                          _guardarBorrador();
                                                        }
                                                      },
                                                    ),
                                                  ),
                                                ),
                                                // Campo Descanso (s)
                                                Expanded(
                                                  child: Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                                    child: DropdownButtonFormField<int>(
                                                      initialValue: [30, 45, 60, 90, 120, 180, 240].contains(serie.descansoSegundos)
                                                          ? serie.descansoSegundos
                                                          : 90,
                                                      style: TextStyle(color: AppColors.texto, fontSize: 11),
                                                      dropdownColor: AppColors.superficie,
                                                      decoration: InputDecoration(
                                                        isDense: true,
                                                        contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                                                        fillColor: AppColors.fondo,
                                                        filled: true,
                                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
                                                      ),
                                                      items: const [
                                                        DropdownMenuItem(value: 30, child: Text('30s')),
                                                        DropdownMenuItem(value: 45, child: Text('45s')),
                                                        DropdownMenuItem(value: 60, child: Text('60s')),
                                                        DropdownMenuItem(value: 90, child: Text('90s')),
                                                        DropdownMenuItem(value: 120, child: Text('120s')),
                                                        DropdownMenuItem(value: 180, child: Text('180s')),
                                                        DropdownMenuItem(value: 240, child: Text('240s')),
                                                      ],
                                                      onChanged: (val) {
                                                        if (val != null) {
                                                          setState(() {
                                                            serie.descansoSegundos = val;
                                                          });
                                                          _guardarBorrador();
                                                        }
                                                      },
                                                    ),
                                                  ),
                                                ),
                                                // Checkbox Completado Instantaneo
                                                SizedBox(
                                                  width: 60,
                                                  child: Center(
                                                    child: InkWell(
                                                      borderRadius: BorderRadius.circular(20),
                                                      onTap: () {
                                                        final nuevaCompletada = !completada;
                                                        setRowState(() {
                                                          _seriesCompletadas[serie.id] = nuevaCompletada;
                                                        });
                                                        _guardarBorradorDebounced();
                                                        if (nuevaCompletada) {
                                                          _iniciarTimerDescanso(serie.descansoSegundos);
                                                        }
                                                      },
                                                      child: Padding(
                                                        padding: const EdgeInsets.all(6.0),
                                                        child: AnimatedScale(
                                                          duration: const Duration(milliseconds: 150),
                                                          scale: completada ? 1.12 : 1.0,
                                                          child: Icon(
                                                            completada ? Icons.check_circle : Icons.radio_button_unchecked,
                                                            color: completada ? Colors.green : AppColors.textoSecundario,
                                                            size: 24,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),

                                SizedBox(height: 10),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.tarjeta,
                                    side: BorderSide(color: AppColors.tarjeta),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  ),
                                  onPressed: () => _anadirSerie(ejSesion),
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('AÑADIR SERIE', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              // Botones Inferiores Finalizar (arriba) / Cancelar (abajo)
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.superficie,
                    boxShadow: [
                      BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, -2)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _isSaving ? null : _finalizarEntrenamiento,
                          child: _isSaving
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('FINALIZAR ENTRENAMIENTO', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _cancelarEntrenamiento,
                          child: const Text('CANCELAR ENTRENAMIENTO', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Campo de entrada especializado para series: selecciona todo el texto al pulsar (selectAll) y sincroniza su valor.
class _CampoEntradaSerie extends StatefulWidget {
  final String initialValue;
  final TextInputType keyboardType;
  final TextStyle style;
  final ValueChanged<String> onChanged;
  final List<TextInputFormatter>? inputFormatters;

  const _CampoEntradaSerie({
    super.key,
    required this.initialValue,
    required this.keyboardType,
    required this.style,
    required this.onChanged,
    this.inputFormatters,
  });

  @override
  State<_CampoEntradaSerie> createState() => _CampoEntradaSerieState();
}

class _CampoEntradaSerieState extends State<_CampoEntradaSerie> {
  late TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    }
  }

  @override
  void didUpdateWidget(covariant _CampoEntradaSerie oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && oldWidget.initialValue != widget.initialValue && _controller.text != widget.initialValue) {
      _controller.text = widget.initialValue;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      textAlign: TextAlign.center,
      style: widget.style,
      decoration: InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        fillColor: AppColors.fondo,
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
      ),
      onChanged: widget.onChanged,
    );
  }
}

class _ItemResumenEntrenamiento extends StatelessWidget {
  final IconData icon;
  final String titulo;
  final String valor;

  const _ItemResumenEntrenamiento({
    required this.icon,
    required this.titulo,
    required this.valor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.tarjeta, size: 20),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            titulo,
            style: TextStyle(color: AppColors.textoSecundario, fontSize: 13),
          ),
        ),
        Text(
          valor,
          style: TextStyle(color: AppColors.texto, fontWeight: FontWeight.bold, fontSize: 14),
        ),
      ],
    );
  }
}
