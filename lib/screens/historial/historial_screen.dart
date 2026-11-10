import '../../services/global_data_event.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/mock_data.dart';
import '../../models/rutina.dart';
import '../../models/sesion_entrenamiento.dart';
import '../../services/rutina_service.dart';
import '../../services/sesion_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/calculadora_entrenamiento.dart';
import '../../widgets/ejercicio_image_widget.dart';
import '../entrenamiento/ejecutar_entrenamiento_screen.dart';

const List<String> _nombresMeses = [
  'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO',
  'JULIO', 'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE'
];

const List<String> _nombresDiasSemana = [
  'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'
];

String _formatearMesAnio(DateTime date) {
  return '${_nombresMeses[date.month - 1]} ${date.year}';
}

String _formatearFechaLarga(DateTime date) {
  final diaSemana = _nombresDiasSemana[date.weekday - 1];
  final mes = _nombresMeses[date.month - 1].toLowerCase();
  final hora = date.hour.toString().padLeft(2, '0');
  final min = date.minute.toString().padLeft(2, '0');
  return '$diaSemana ${date.day} de $mes de ${date.year}, $hora:$min';
}

/// Pantalla de Historial con Calendario desplegable/compacto desde 2025,
/// filtro por día y visor detallado de rutinas con calorías.
class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => HistorialScreenState();
}

class HistorialScreenState extends State<HistorialScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _sesionService = SesionService();
  final _rutinaService = RutinaService();
  List<DateTime> _fechasTotales = [];
  List<SesionEntrenamiento> _sesiones = [];
  bool _isLoading = true;

  Future<void> _iniciarEntrenamientoDeSesion(SesionEntrenamiento sesion) async {
    Rutina? rutinaAIniciar;
    if (sesion.rutinaId != null) {
      final rutinas = await _rutinaService.obtenerTodas('1');
      rutinaAIniciar = rutinas.where((r) => r.id == sesion.rutinaId).firstOrNull;
    }
    rutinaAIniciar ??= Rutina(
      id: sesion.rutinaId ?? 'r_custom',
      personaId: '1',
      nombre: sesion.nombre ?? 'Entrenamiento',
      ejercicios: sesion.ejercicios.map((e) => e.ejercicio).toList(),
    );

    if (!mounted) return;
    Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EjecutarEntrenamientoScreen(rutina: rutinaAIniciar!),
      ),
    ).then((_) => cargarSesiones(silent: true));
  }

  DateTime _mesSeleccionado = DateTime.now();
  DateTime? _diaSeleccionado;
  bool _calendarioExpandido = false;

  @override
  
  void _onGlobalDataChanged() {
    if (mounted) cargarSesiones(silent: true);
  }

  @override
  void initState() {
    super.initState();
    GlobalDataEvent.instance.addListener(_onGlobalDataChanged);
    final now = DateTime.now();
    _mesSeleccionado = DateTime(now.year, now.month, 1);
    cargarSesiones();
  }

  Future<void> cargarSesiones({bool silent = false}) async {
    if (!silent && _sesiones.isEmpty) {
      setState(() => _isLoading = true);
    }
    try {
      final fechas = await _sesionService.obtenerFechasEntrenamiento('1');
      final list = await _sesionService.obtenerParaMes('1', _mesSeleccionado.year, _mesSeleccionado.month);
      if (mounted) {
        setState(() {
          _fechasTotales = fechas;
          _sesiones = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<SesionEntrenamiento> get _sesionesFiltradas {
    return _sesiones.where((s) {
      if (_diaSeleccionado != null) {
        return s.fecha.year == _diaSeleccionado!.year &&
            s.fecha.month == _diaSeleccionado!.month &&
            s.fecha.day == _diaSeleccionado!.day;
      }
      return s.fecha.year == _mesSeleccionado.year &&
          s.fecha.month == _mesSeleccionado.month;
    }).toList();
  }

  Future<void> _confirmarEliminarSesion(SesionEntrenamiento sesion, {bool desdeModal = false}) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.superficie,
        title: Text(
          '¿Eliminar entrenamiento?',
          style: TextStyle(color: AppColors.texto, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Se eliminará "${sesion.nombre ?? 'Entrenamiento'}" y todas sus series registradas. Esta acción no se puede deshacer.',
          style: TextStyle(color: AppColors.textoSecundario),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('CANCELAR', style: TextStyle(color: AppColors.textoSecundario)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ELIMINAR', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmar == true && mounted) {
      if (desdeModal) {
        Navigator.pop(context);
      }
      try {
        await _sesionService.eliminar(sesion.id);
        MockData.sesiones.removeWhere((s) => s.id == sesion.id);
        GlobalDataEvent.instance.notifyDataChanged();
        await cargarSesiones(silent: true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Entrenamiento eliminado'),
              backgroundColor: AppColors.superficie,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al eliminar entrenamiento: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    }
  }

  void _mostrarDetalleSesionModal(SesionEntrenamiento sesion) {
    final cal = CalculadoraEntrenamiento.caloriasEstimadas(sesion);
    final tonelaje = CalculadoraEntrenamiento.tonelaje(sesion);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final bottomPadding = MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom;
        return Container(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomPadding),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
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
                          _formatearFechaLarga(sesion.fecha),
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    tooltip: 'Eliminar entrenamiento',
                    onPressed: () => _confirmarEliminarSesion(sesion, desdeModal: true),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: AppColors.texto),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Divider(color: AppColors.tarjeta, height: 24),

              Row(
                children: [
                  _MetricItem(
                    icon: Icons.timer_outlined,
                    label: 'DURACIÓN',
                    val: '${sesion.duracionTotal?.inMinutes ?? 0} min',
                  ),
                  _MetricItem(
                    icon: Icons.fitness_center,
                    label: 'TONELAJE',
                    val: '${tonelaje.toStringAsFixed(0)} kg',
                  ),
                  _MetricItem(
                    icon: Icons.local_fire_department,
                    label: 'CALORÍAS',
                    val: '${cal.round()} kcal',
                  ),
                ],
              ),
              SizedBox(height: 20),
              Text('EJERCICIOS REALIZADOS', style: AppTextStyles.subtitulo),
              const SizedBox(height: 10),

              Expanded(
                child: ListView.separated(
                  itemCount: sesion.ejercicios.length,
                  separatorBuilder: (_, __) => SizedBox(height: 10),
                  itemBuilder: (context, i) {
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
                          const SizedBox(height: 8),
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
                  minimumSize: Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: Icon(Icons.play_arrow_rounded, size: 24, color: AppColors.negroTexto),
                label: const Text(
                  'INICIAR ENTRENAMIENTO',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  _iniciarEntrenamientoDeSesion(sesion);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final list = _sesionesFiltradas;

    return ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (context, _) {
        return SafeArea(
          child: RefreshIndicator(
            onRefresh: cargarSesiones,
        child: ListView(
          padding: EdgeInsets.all(20),
          children: [
            Text('HISTORIAL / HISTORY', style: AppTextStyles.titulo),
            SizedBox(height: 16),

            // Card del Calendario Desplegable
            Container(
              decoration: BoxDecoration(
                color: AppColors.superficie,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: [
                  // Cabecera clickeable para Desplegar / Plegar
                  InkWell(
                    onTap: () {
                      setState(() {
                        _calendarioExpandido = !_calendarioExpandido;
                        if (!_calendarioExpandido) {
                          _diaSeleccionado = null;
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.calendar_month, color: AppColors.acento, size: 20),
                              SizedBox(width: 10),
                              Text(
                                _calendarioExpandido
                                    ? 'CALENDARIO (${_formatearMesAnio(_mesSeleccionado)})'
                                    : 'CALENDARIO ',
                                style: TextStyle(
                                  color: AppColors.texto,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              if (!_calendarioExpandido)
                                Text(
                                  _formatearMesAnio(_mesSeleccionado),
                                  style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                                ),
                              SizedBox(width: 6),
                              Icon(
                                _calendarioExpandido ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                                color: AppColors.texto,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Si está replegado: vista compacta de 7 días
                  if (!_calendarioExpandido)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: _MiniCalendarioResumen(
                        sesiones: _sesiones,
                        mes: _mesSeleccionado,
                        onExpand: () => setState(() => _calendarioExpandido = true),
                      ),
                    ),

                  // Si está expandido: calendario completo mes por mes desde 2025
                  if (_calendarioExpandido)
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        children: [
                          Divider(color: AppColors.tarjeta, height: 1),
                          SizedBox(height: 10),

                          // Control de Navegación de Meses
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: Icon(Icons.chevron_left, color: AppColors.texto),
                                onPressed: _mesSeleccionado.year <= 2025 && _mesSeleccionado.month <= 1
                                    ? null
                                    : () {
                                        setState(() {
                                          _mesSeleccionado = DateTime(
                                            _mesSeleccionado.year,
                                            _mesSeleccionado.month - 1,
                                            1,
                                          );
                                          _diaSeleccionado = null;
                                        });
                                        cargarSesiones(silent: true);
                                      },
                              ),
                              Text(
                                _formatearMesAnio(_mesSeleccionado),
                                style: TextStyle(
                                  color: AppColors.texto,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.chevron_right, color: AppColors.texto),
                                onPressed: () {
                                  setState(() {
                                    _mesSeleccionado = DateTime(
                                      _mesSeleccionado.year,
                                      _mesSeleccionado.month + 1,
                                      1,
                                    );
                                    _diaSeleccionado = null;
                                  });
                                  cargarSesiones(silent: true);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Días de la semana
                          Row(
                            children: ['L', 'M', 'X', 'J', 'V', 'S', 'D']
                                .map((d) => Expanded(
                                      child: Center(
                                        child: Text(
                                          d,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: AppColors.textoSecundario,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ))
                                .toList(),
                          ),
                          const SizedBox(height: 8),

                          // Rejilla de días compacta y ajustada
                          _CalendarMonthGrid(
                            mes: _mesSeleccionado,
                            diaSeleccionado: _diaSeleccionado,
                            fechasConSesion: _fechasTotales,
                            onDiaSelected: (dia) {
                              setState(() {
                                if (_diaSeleccionado != null &&
                                    _diaSeleccionado!.year == dia.year &&
                                    _diaSeleccionado!.month == dia.month &&
                                    _diaSeleccionado!.day == dia.day) {
                                  _diaSeleccionado = null;
                                } else {
                                  _diaSeleccionado = dia;
                                }
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _diaSeleccionado != null
                      ? 'Rutinas del ${DateFormat('d/MM/yyyy').format(_diaSeleccionado!)}'
                      : 'Historial de Rutinas (${_formatearMesAnio(_mesSeleccionado)})',
                  style: AppTextStyles.subtitulo,
                ),
                if (_diaSeleccionado != null)
                  TextButton(
                    onPressed: () => setState(() => _diaSeleccionado = null),
                    child: const Text('Ver todas'),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            if (_isLoading)
              Center(child: CircularProgressIndicator())
            else if (list.isEmpty)
              Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No hay entrenamientos registrados en esta fecha',
                    style: TextStyle(color: AppColors.textoSecundario),
                  ),
                ),
              )
            else
              ...list.map((s) {
                final cal = CalculadoraEntrenamiento.caloriasEstimadas(s);
                final tonelaje = CalculadoraEntrenamiento.tonelaje(s);

                return Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () => _mostrarDetalleSesionModal(s),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.superficie,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.1)),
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
                            width: 5,
                            height: 100, // Ajustable según el contenido
                            decoration: BoxDecoration(
                              color: AppColors.tarjeta,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(16),
                                bottomLeft: Radius.circular(16),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                (s.nombre ?? 'Entrenamiento').toUpperCase(),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.texto,
                                ),
                              ),
                              Row(
                                children: [
                                  if (s.duracionTotal != null)
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.fondo,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${s.duracionTotal!.inMinutes} min',
                                        style: TextStyle(
                                          color: AppColors.tarjeta,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  SizedBox(width: 6),
                                  Icon(Icons.chevron_right, color: AppColors.textoSecundario, size: 20),
                                ],
                              ),
                            ],
                          ),
                          SizedBox(height: 4),
                          Text(
                            DateFormat('dd.MM.yyyy, HH:mm').format(s.fecha),
                            style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                          ),
                          SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                '🏋️ ${tonelaje.toStringAsFixed(0)} kg',
                                style: TextStyle(color: AppColors.texto, fontSize: 12),
                              ),
                              SizedBox(width: 14),
                              Text(
                                '🔥 ~${cal.toStringAsFixed(0)} kcal',
                                style: TextStyle(color: AppColors.acento, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                             ],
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
        }),
          ],
        ),
      ),
    );
      },
    );
  }
}

class _MetricItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String val;

  _MetricItem({required this.icon, required this.label, required this.val});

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

/// Mini resumen de calendario (replegado)
class _MiniCalendarioResumen extends StatelessWidget {
  final List<SesionEntrenamiento> sesiones;
  final DateTime mes;
  final VoidCallback onExpand;

  const _MiniCalendarioResumen({
    required this.sesiones,
    required this.mes,
    required this.onExpand,
  });

  @override
  Widget build(BuildContext context) {
    const dias = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final diasConEntrenamiento = sesiones
        .where((s) => s.fecha.year == mes.year && s.fecha.month == mes.month)
        .map((s) => s.fecha.day)
        .toSet();

    final primerDiaMes = DateTime(mes.year, mes.month, 1);
    final ultimoDiaMes = DateTime(mes.year, mes.month + 1, 0).day;
    final offset = primerDiaMes.weekday - 1; // 1 = Lunes -> offset 0
    final totalCasillas = offset + ultimoDiaMes;

    return Column(
      children: [
        Row(
          children: dias
              .map((d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          color: AppColors.textoSecundario,
                        ),
                      ),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: totalCasillas,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 1.0,
          ),
          itemBuilder: (context, index) {
            if (index < offset) {
              return const SizedBox.shrink();
            }
            final diaNum = index - offset + 1;
            final tieneEntrenamiento = diasConEntrenamiento.contains(diaNum);

            return Center(
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tieneEntrenamiento ? AppColors.negroTexto : Colors.transparent,
                  border: tieneEntrenamiento
                      ? Border.all(color: AppColors.acento, width: 1.2)
                      : null,
                ),
                child: Center(
                  child: Text(
                    '$diaNum',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: tieneEntrenamiento ? AppColors.acento : AppColors.texto,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Rejilla completa de calendario (expandido)
class _CalendarMonthGrid extends StatelessWidget {
  final DateTime mes;
  final DateTime? diaSeleccionado;
  final List<DateTime> fechasConSesion;
  final ValueChanged<DateTime> onDiaSelected;

  const _CalendarMonthGrid({
    required this.mes,
    required this.diaSeleccionado,
    required this.fechasConSesion,
    required this.onDiaSelected,
  });

  @override
  Widget build(BuildContext context) {
    final primerDiaMes = DateTime(mes.year, mes.month, 1);
    final ultimoDiaMes = DateTime(mes.year, mes.month + 1, 0);

    // Ajustar primer día a lunes (1 = Lunes, 7 = Domingo)
    int offset = primerDiaMes.weekday - 1;

    final diasSesion = <int, int>{};
    for (final fecha in fechasConSesion) {
      if (fecha.year == mes.year && fecha.month == mes.month) {
        diasSesion[fecha.day] = (diasSesion[fecha.day] ?? 0) + 1;
      }
    }

    final totalCasillas = offset + ultimoDiaMes.day;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCasillas,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: 1.15,
      ),
      itemBuilder: (context, index) {
        if (index < offset) {
          return const SizedBox.shrink();
        }
        final diaNum = index - offset + 1;
        final fechaActual = DateTime(mes.year, mes.month, diaNum);
        final tieneSesion = diasSesion.containsKey(diaNum);

        final isSelected = diaSeleccionado != null &&
            diaSeleccionado!.year == mes.year &&
            diaSeleccionado!.month == mes.month &&
            diaSeleccionado!.day == diaNum;

        return GestureDetector(
          onTap: () => onDiaSelected(fechaActual),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.tarjeta
                  : (tieneSesion ? AppColors.negroTexto : AppColors.fondo),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected
                    ? AppColors.tarjeta
                    : (tieneSesion ? AppColors.acento : Colors.transparent),
                width: 1.2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$diaNum',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? AppColors.negroTexto
                        : (tieneSesion ? AppColors.acento : AppColors.texto),
                  ),
                ),
                if (tieneSesion)
                  Container(
                    margin: EdgeInsets.only(top: 2),
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.acento,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
