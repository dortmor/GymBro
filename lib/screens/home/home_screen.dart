import '../../services/global_data_event.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/persona.dart';
import '../../models/rutina.dart';
import '../../models/sesion_entrenamiento.dart';
import '../../services/persona_service.dart';
import '../../services/rutina_service.dart';
import '../../services/sesion_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/calculadora_entrenamiento.dart';
import '../../widgets/ejercicio_image_widget.dart';
import '../../widgets/routine_card.dart';
import '../entrenamiento/ejecutar_entrenamiento_screen.dart';
import '../rutinas/crear_rutina_screen.dart';
import '../rutinas/rutina_detail_screen.dart';

/// Pantalla 1 del wireframe: saludo, "Crear rutina personalizada",
/// mis rutinas y sección con las 3 últimas rutinas realizadas con opciones de info e inicio.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _personaService = PersonaService();
  final _rutinaService = RutinaService();
  final _sesionService = SesionService();

  Persona? _persona;
  List<Rutina> _rutinas = [];
  List<DateTime> _fechasEntrenamiento = [];
  List<SesionEntrenamiento> _sesionesRecientes = [];
  bool _isLoading = true;

  @override
  
  void _onGlobalDataChanged() {
    if (mounted) cargarDatos(silent: true);
  }

  @override
  void initState() {
    super.initState();
    GlobalDataEvent.instance.addListener(_onGlobalDataChanged);
    cargarDatos();
  }

  Future<void> cargarDatos({bool silent = false}) async {
    if (!silent && _persona == null) {
      setState(() => _isLoading = true);
    }
    try {
      final p = await _personaService.obtener('1');
      final r = await _rutinaService.obtenerTodas(p.id);
      final fechas = await _sesionService.obtenerFechasEntrenamiento(p.id);
      final sRecientes = await _sesionService.obtenerRecientes(p.id, 20); // Suficiente para última semana y top 5

      if (mounted) {
        setState(() {
          _persona = p;
          _rutinas = r;
          _fechasEntrenamiento = fechas;
          _sesionesRecientes = sRecientes;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  DateTime _obtenerInicioSemana(DateTime date) {
    final dateOnly = DateTime(date.year, date.month, date.day);
    final weekday = dateOnly.weekday; // 1 = Lunes, 7 = Domingo
    return dateOnly.subtract(Duration(days: weekday - 1));
  }

  int get _rachaSemanas {
    if (_fechasEntrenamiento.isEmpty) return 0;
    final ahora = DateTime.now();
    final lunesEstaSemana = _obtenerInicioSemana(ahora);

    final semanasConEntreno = <DateTime>{};
    for (final fecha in _fechasEntrenamiento) {
      semanasConEntreno.add(_obtenerInicioSemana(fecha));
    }

    int racha = 0;
    DateTime semanaCheck = lunesEstaSemana;

    if (!semanasConEntreno.contains(semanaCheck)) {
      final lunesSemanaAnterior = semanaCheck.subtract(const Duration(days: 7));
      if (!semanasConEntreno.contains(lunesSemanaAnterior)) {
        return 0;
      }
      semanaCheck = lunesSemanaAnterior;
    }

    while (semanasConEntreno.contains(semanaCheck)) {
      racha++;
      semanaCheck = semanaCheck.subtract(const Duration(days: 7));
    }

    return racha;
  }

  int get _entrenosEstaSemana {
    if (_fechasEntrenamiento.isEmpty) return 0;
    final ahora = DateTime.now();
    final lunesEstaSemana = _obtenerInicioSemana(ahora);
    final domingoEstaSemana = lunesEstaSemana.add(const Duration(days: 7));

    return _fechasEntrenamiento.where((fecha) =>
      fecha.isAfter(lunesEstaSemana.subtract(const Duration(seconds: 1))) &&
      fecha.isBefore(domingoEstaSemana)
    ).length;
  }

  Map<String, dynamic> get _estadisticasMusculoTop {
    if (_sesionesRecientes.isEmpty) {
      return {'musculo': 'Sin entrenos', 'series': 0};
    }

    final ahora = DateTime.now();
    final lunesEstaSemana = _obtenerInicioSemana(ahora);
    final domingoEstaSemana = lunesEstaSemana.add(const Duration(days: 7));

    final sesionesEstaSemana = _sesionesRecientes.where((s) =>
      s.fecha.isAfter(lunesEstaSemana.subtract(const Duration(seconds: 1))) &&
      s.fecha.isBefore(domingoEstaSemana)
    ).toList();

    if (sesionesEstaSemana.isEmpty) {
      return {'musculo': 'Sin entrenos', 'series': 0};
    }

    final Map<String, int> conteo = {};
    for (final sesion in sesionesEstaSemana) {
      for (final ejSesion in sesion.ejercicios) {
        final numSeries = ejSesion.series.length;
        for (final m in ejSesion.ejercicio.musculosImplicados) {
          conteo[m] = (conteo[m] ?? 0) + numSeries;
        }
      }
    }

    if (conteo.isEmpty) {
      return {'musculo': 'Sin entrenos', 'series': 0};
    }

    String topM = conteo.keys.first;
    int maxS = conteo.values.first;

    conteo.forEach((m, s) {
      if (s > maxS) {
        maxS = s;
        topM = m;
      }
    });

    return {'musculo': topM, 'series': maxS};
  }

  Future<void> _abrirCrearRutina() async {
    final creado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CrearRutinaScreen(personaId: _persona?.id ?? '1'),
      ),
    );
    if (creado == true) {
      await cargarDatos();
    }
  }

  Future<void> _abrirDetalleRutina(Rutina rutina) async {
    final modificado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RutinaDetailScreen(rutina: rutina),
      ),
    );
    if (modificado == true) {
      await cargarDatos();
    }
  }

  void _iniciarEntrenamientoDeSesion(SesionEntrenamiento sesion) {
    // Buscar la rutina existente o crear un objeto Rutina a partir de la sesión
    Rutina? rutinaAIniciar;
    if (sesion.rutinaId != null) {
      rutinaAIniciar = _rutinas.where((r) => r.id == sesion.rutinaId).firstOrNull;
    }
    rutinaAIniciar ??= Rutina(
      id: sesion.rutinaId ?? 'r_custom',
      personaId: _persona?.id ?? '1',
      nombre: sesion.nombre ?? 'Entrenamiento',
      ejercicios: sesion.ejercicios.map((e) => e.ejercicio).toList(),
    );

    Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EjecutarEntrenamientoScreen(rutina: rutinaAIniciar!),
      ),
    ).then((_) => cargarDatos());
  }

  void _mostrarInfoSesion(SesionEntrenamiento sesion) {
    final cal = CalculadoraEntrenamiento.caloriasEstimadas(sesion);
    final ton = CalculadoraEntrenamiento.tonelaje(sesion);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final bottomPadding = MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom;
        return Container(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomPadding),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (sesion.nombre ?? 'Entrenamiento').toUpperCase(),
                          style: AppTextStyles.titulo.copyWith(fontSize: 18),
                        ),
                        Text(
                          DateFormat('dd/MM/yyyy, HH:mm').format(sesion.fecha),
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: AppColors.texto),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              Divider(color: AppColors.tarjeta, height: 24),

              Row(
                children: [
                  _MetricBadge(
                    icon: Icons.timer_outlined,
                    label: 'DURACIÓN',
                    val: '${sesion.duracionTotal?.inMinutes ?? 0} min',
                  ),
                  _MetricBadge(
                    icon: Icons.fitness_center,
                    label: 'TONELAJE',
                    val: '${ton.toStringAsFixed(0)} kg',
                  ),
                  _MetricBadge(
                    icon: Icons.local_fire_department,
                    label: 'CALORÍAS',
                    val: '~ ${cal.toStringAsFixed(0)} kcal',
                  ),
                ],
              ),
              SizedBox(height: 16),
              Text('EJERCICIOS REALIZADOS', style: AppTextStyles.subtitulo),
              const SizedBox(height: 10),

              Expanded(
                child: ListView.separated(
                  itemCount: sesion.ejercicios.length,
                  separatorBuilder: (_, __) => SizedBox(height: 12),
                  itemBuilder: (ctx, i) {
                    final ejSesion = sesion.ejercicios[i];
                    return Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.fondo,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              EjercicioImageWidget(
                                ejercicio: ejSesion.ejercicio,
                                width: 36,
                                height: 36,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  ejSesion.ejercicio.nombre,
                                  style: TextStyle(
                                    color: AppColors.texto,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ...List.generate(ejSesion.series.length, (sIdx) {
                            final s = ejSesion.series[sIdx];
                            return Padding(
                              padding: EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Serie ${sIdx + 1}: ${s.pesoKg} kg × ${s.repeticiones} reps',
                                    style: TextStyle(
                                      color: AppColors.textoSecundario,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (s.rir != null)
                                    Text(
                                      'RIR ${s.rir}',
                                      style: TextStyle(
                                        color: AppColors.acento,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  },
                ),
              ),
              SizedBox(height: 16),

              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.tarjeta,
                  foregroundColor: AppColors.negroTexto,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  minimumSize: const Size(double.infinity, 48),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _iniciarEntrenamientoDeSesion(sesion);
                },
                icon: const Icon(Icons.play_arrow, size: 20),
                label: const Text(
                  'INICIAR ESTE ENTRENAMIENTO',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  double get _caloriasEstaSemana {
    final ahora = DateTime.now();
    final lunesEstaSemana = _obtenerInicioSemana(ahora);
    final domingoEstaSemana = lunesEstaSemana.add(const Duration(days: 7));

    double total = 0;
    for (final s in _sesionesRecientes) {
      if (s.fecha.isAfter(lunesEstaSemana.subtract(const Duration(seconds: 1))) &&
          s.fecha.isBefore(domingoEstaSemana)) {
        total += CalculadoraEntrenamiento.caloriasEstimadas(s);
      }
    }
    return total;
  }

  Map<String, dynamic>? get _rutinaRecomendadaInfo {
    if (_rutinas.isEmpty) return null;
    final ahora = DateTime.now();
    final hoyWeekday = ahora.weekday; // 1 = Lunes, 7 = Domingo

    final nombresDias = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
    final nombreDiaActual = nombresDias[hoyWeekday - 1];

    // Buscar sesión efectuada en el mismo día de la semana pasada (entre 5 y 9 días atrás)
    for (final sesion in _sesionesRecientes) {
      final diffDias = ahora.difference(sesion.fecha).inDays;
      if (diffDias >= 5 && diffDias <= 9 && sesion.fecha.weekday == hoyWeekday) {
        Rutina? match;
        if (sesion.rutinaId != null) {
          match = _rutinas.where((r) => r.id == sesion.rutinaId).firstOrNull;
        }
        match ??= _rutinas.where((r) => r.nombre.toLowerCase() == (sesion.nombre ?? '').toLowerCase()).firstOrNull;
        match ??= _rutinas.first;

        return {
          'rutina': match,
          'motivo': '💡 Aconsejada según tu entrenamiento del $nombreDiaActual pasado',
        };
      }
    }

    return {
      'rutina': _rutinas.first,
      'motivo': '💡 Rutina recomendada para tu plan de hoy',
    };
  }

  Set<int> get _diasEntrenadosEstaSemana {
    final ahora = DateTime.now();
    final lunesEstaSemana = _obtenerInicioSemana(ahora);
    final domingoEstaSemana = lunesEstaSemana.add(const Duration(days: 7));

    final result = <int>{};
    for (final fecha in _fechasEntrenamiento) {
      if (fecha.isAfter(lunesEstaSemana.subtract(const Duration(seconds: 1))) &&
          fecha.isBefore(domingoEstaSemana)) {
        result.add(fecha.weekday);
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_isLoading && _persona == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final nombrePersona = _persona?.nombre.split(' ').first.toUpperCase() ?? 'USUARIO';
    final targetDias = _persona?.diasObjetivoSemana ?? 4;
    final targetDiasSemana = _persona?.diasSemanaEntreno ?? [1, 3, 5];
    final entrenosRealizados = _entrenosEstaSemana;
    final porcentajeProgreso = ((entrenosRealizados / targetDias) * 100).clamp(0, 100).toInt();

    final recomendacion = _rutinaRecomendadaInfo;
    final rutinaHoy = recomendacion?['rutina'] as Rutina?;
    final motivoHoy = recomendacion?['motivo'] as String? ?? 'Plan de Hoy';

    final topMusculoInfo = _estadisticasMusculoTop;
    final caloriasTotales = _caloriasEstaSemana.toInt();
    final diasEntrenados = _diasEntrenadosEstaSemana;

    final nombresDiasAbrev = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

    return ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (context, _) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Saludo Animado
            Row(
              children: [
                Text(
                  'HOLA, $nombrePersona ',
                  style: AppTextStyles.titulo.copyWith(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.8, end: 1.0),
                  duration: const Duration(seconds: 1),
                  curve: Curves.elasticOut,
                  builder: (context, scale, child) {
                    return Transform.scale(
                      scale: scale,
                      child: child,
                    );
                  },
                  child: const Text('💪', style: TextStyle(fontSize: 24)),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Tarjeta Glassmorphic "Progreso Semanal" (Weekly Progress Card)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.superficie,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Progreso Semanal',
                            style: TextStyle(
                              color: AppColors.texto,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$entrenosRealizados de $targetDias Entrenamientos',
                            style: TextStyle(
                              color: AppColors.textoSecundario,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '$porcentajeProgreso%',
                        style: TextStyle(
                          color: AppColors.acento,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Barra de Progreso con Degradado
                  Stack(
                    children: [
                      Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.fondo,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.0, end: (porcentajeProgreso / 100).clamp(0.0, 1.0)),
                        duration: const Duration(milliseconds: 1200),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) {
                          return FractionallySizedBox(
                            widthFactor: value,
                            child: Container(
                              height: 10,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [AppColors.tarjeta, AppColors.acento],
                                ),
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.acento.withValues(alpha: 0.4),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Fila de Días de la Semana
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(7, (index) {
                      final diaNum = index + 1; // 1 = Lunes
                      final esEntrenado = diasEntrenados.contains(diaNum);
                      final esObjetivo = targetDiasSemana.contains(diaNum);

                      return Column(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: esEntrenado
                                  ? AppColors.tarjeta
                                  : (esObjetivo ? AppColors.superficie : AppColors.fondo),
                              border: Border.all(
                                color: esEntrenado
                                    ? AppColors.acento
                                    : (esObjetivo ? AppColors.textoSecundario.withValues(alpha: 0.5) : Colors.transparent),
                                width: esEntrenado ? 2 : 1,
                              ),
                              boxShadow: [
                                if (esEntrenado)
                                  BoxShadow(
                                    color: AppColors.tarjeta.withValues(alpha: 0.4),
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                  ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: esEntrenado
                                ? const Icon(Icons.check, size: 16, color: Colors.black)
                                : Text(
                                    nombresDiasAbrev[index],
                                    style: TextStyle(
                                      color: esObjetivo ? AppColors.texto : AppColors.textoSecundario.withValues(alpha: 0.5),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                          ),
                        ],
                      );
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Tarjeta "Plan de Hoy" / Entrenamiento Recomendado Inteligente
            if (rutinaHoy != null) ...[
              Text(
                'Plan de Hoy',
                style: TextStyle(
                  color: AppColors.texto,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.superficie,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.tarjeta.withValues(alpha: 0.2),
                            border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.5)),
                          ),
                          child: Icon(
                            Icons.fitness_center,
                            color: AppColors.tarjeta,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rutinaHoy.nombre,
                                style: TextStyle(
                                  color: AppColors.texto,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${rutinaHoy.ejerciciosConfigurados.length} ejercicios',
                                style: TextStyle(
                                  color: AppColors.textoSecundario,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      motivoHoy,
                      style: TextStyle(
                        color: AppColors.acento,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: () {
                        Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EjecutarEntrenamientoScreen(rutina: rutinaHoy),
                          ),
                        ).then((_) => cargarDatos());
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppColors.tarjeta, AppColors.tarjeta.withValues(alpha: 0.8)],
                          ),
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.tarjeta.withValues(alpha: 0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Text(
                              'INICIAR ENTRENAMIENTO',
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                letterSpacing: 0.5,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(Icons.play_arrow, color: Colors.black, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Seccion Health & Performance Overview (Fila de 3 Métricas Rápidas)
            Text(
              'Resumen de Rendimiento',
              style: TextStyle(
                color: AppColors.texto,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                // Tarjeta 1: Calorías
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.superficie,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.local_fire_department, color: Colors.deepOrange, size: 22),
                        const SizedBox(height: 8),
                        Text(
                          'Calorías',
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$caloriasTotales',
                          style: TextStyle(
                            color: AppColors.texto,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'kcal esta sem.',
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Tarjeta 2: Racha
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.superficie,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.bolt, color: Colors.amber, size: 22),
                        const SizedBox(height: 8),
                        Text(
                          'Racha',
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_rachaSemanas sem.',
                          style: TextStyle(
                            color: AppColors.texto,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'seguidas',
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Tarjeta 3: Músculo Top
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.superficie,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.fitness_center, color: AppColors.acento, size: 22),
                        const SizedBox(height: 8),
                        Text(
                          'Músculo Top',
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${topMusculoInfo['musculo']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.texto,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          topMusculoInfo['series'] > 0 ? '${topMusculoInfo['series']} series' : 'Sin series',
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Botón Crear Rutina Personalizada
            GestureDetector(
              onTap: _abrirCrearRutina,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.superficie,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.4)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.tarjeta.withValues(alpha: 0.4),
                            AppColors.tarjeta.withValues(alpha: 0.1),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.5)),
                      ),
                      child: Icon(Icons.add, color: AppColors.tarjeta, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Crear Rutina Personalizada',
                            style: TextStyle(
                              color: AppColors.texto,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            'Diseña tu entrenamiento a medida',
                            style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: AppColors.textoSecundario),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Sección Mis Rutinas
            Text(
              'Mis Rutinas',
              style: TextStyle(
                color: AppColors.texto,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (_rutinas.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No tienes rutinas creadas todavía.',
                  style: TextStyle(color: AppColors.textoSecundario),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _rutinas.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final rutina = _rutinas[index];
                  return RoutineCard(
                    rutina: rutina,
                    onTap: () => _abrirDetalleRutina(rutina),
                    onStart: () {
                      Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EjecutarEntrenamientoScreen(rutina: rutina),
                        ),
                      ).then((_) => cargarDatos());
                    },
                  );
                },
              ),
            const SizedBox(height: 24),


            // Sección Historial / Últimos Entrenamientos
            Text('Últimos Entrenamientos', style: AppTextStyles.subtitulo),
            const SizedBox(height: 12),

            if (_sesionesRecientes.isEmpty)
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.superficie,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.2)),
                ),
                child: Text(
                  'No has realizado entrenamientos recientemente',
                  style: TextStyle(color: AppColors.textoSecundario),
                ),
              )
            else
              Column(
                children: _sesionesRecientes.take(5).map((sesion) {
                  final cal = CalculadoraEntrenamiento.caloriasEstimadas(sesion);
                  final ton = CalculadoraEntrenamiento.tonelaje(sesion);

                  return InkWell(
                    onTap: () => _mostrarInfoSesion(sesion),
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      margin: EdgeInsets.only(bottom: 12),
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.superficie,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  (sesion.nombre ?? 'Entrenamiento').toUpperCase(),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: AppColors.texto,
                                  ),
                                ),
                              ),
                              Text(
                                DateFormat('dd/MM/yy').format(sesion.fecha),
                                style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                              ),
                            ],
                          ),
                          SizedBox(height: 6),
                          Text(
                            '${sesion.ejercicios.length} ejercicios • Tonelaje: ${ton.toStringAsFixed(0)} kg • ~${cal.toStringAsFixed(0)} kcal',
                            style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
      },
    );
  }
}

class _MetricBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final String val;

  _MetricBadge({required this.icon, required this.label, required this.val});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        margin: EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: AppColors.fondo,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: AppColors.tarjeta),
            SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(color: AppColors.textoSecundario, fontSize: 9, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 2),
            Text(
              val,
              style: TextStyle(color: AppColors.texto, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
