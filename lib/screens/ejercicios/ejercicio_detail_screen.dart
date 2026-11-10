import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/ejercicio.dart';
import '../../services/sesion_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ejercicio_image_widget.dart';

/// Detalle completo de un ejercicio:
/// - Información técnica (ROM, tipo, músculos)
/// - Estadísticas: Veces realizado y Récord Máximo de Peso (kg)
/// - Gráfica interactiva de evolución de carga por fechas asociada a la rutina
/// - Historial detallado por sesiones
class EjercicioDetailScreen extends StatefulWidget {
  final Ejercicio ejercicio;

  const EjercicioDetailScreen({
    super.key,
    required this.ejercicio,
  });

  @override
  State<EjercicioDetailScreen> createState() => _EjercicioDetailScreenState();
}

class _EjercicioDetailScreenState extends State<EjercicioDetailScreen> {
  final _sesionService = SesionService();
  List<RegistroEjercicioEvolucion> _historial = [];
  bool _isLoading = true;
  int _selectedChartIndex = 0; // 0 = 1RM, 1 = Carga Media
  bool _mostrarFotoMusculo = false;

  @override
  void initState() {
    super.initState();
    _cargarHistorial();
  }

  Future<void> _cargarHistorial() async {
    try {
      final list = await _sesionService.obtenerHistorialEjercicio(widget.ejercicio.id);
      if (mounted) {
        setState(() {
          _historial = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  double get _recordMaximo {
    if (_historial.isEmpty) return 0;
    return _historial.map((e) => e.pesoMaximo).reduce((a, b) => a > b ? a : b);
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yy');
    final musculoPrincipal = widget.ejercicio.musculosImplicados.isNotEmpty
        ? widget.ejercicio.musculosImplicados.first
        : widget.ejercicio.grupoPrincipal;
    final musculoImgPath = Ejercicio.getGrupoMuscularAssetPath(musculoPrincipal);

    return ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.fondo,
          appBar: AppBar(
            backgroundColor: AppColors.fondo,
            elevation: 0,
            title: Text(widget.ejercicio.nombre.toUpperCase(), style: AppTextStyles.titulo),
            leading: IconButton(
              icon: Icon(Icons.arrow_back_ios, color: AppColors.texto),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Encabezado técnico del Ejercicio con Imagen demostrativa
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.superficie,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Selector de Imagen: Ejercicio vs Músculo Principal
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: Text('Foto Ejercicio'),
                                selected: !_mostrarFotoMusculo,
                                onSelected: (_) => setState(() => _mostrarFotoMusculo = false),
                                selectedColor: AppColors.tarjeta,
                                backgroundColor: AppColors.fondo,
                                labelStyle: TextStyle(
                                  color: !_mostrarFotoMusculo ? AppColors.negroTexto : AppColors.texto,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: ChoiceChip(
                                label: Text('Músculo ($musculoPrincipal)'),
                                selected: _mostrarFotoMusculo,
                                onSelected: (_) => setState(() => _mostrarFotoMusculo = true),
                                selectedColor: AppColors.tarjeta,
                                backgroundColor: AppColors.fondo,
                                labelStyle: TextStyle(
                                  color: _mostrarFotoMusculo ? AppColors.negroTexto : AppColors.texto,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        GestureDetector(
                          onTap: () => setState(() => _mostrarFotoMusculo = !_mostrarFotoMusculo),
                          child: _mostrarFotoMusculo
                              ? AspectRatio(
                                  aspectRatio: 1.0,
                                  child: ClipRRect(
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
                                  ),
                                )
                              : EjercicioImageWidget(
                                  ejercicio: widget.ejercicio,
                                  aspectRatio: 1.0,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.ejercicio.nombre,
                                    style: TextStyle(
                                      color: AppColors.texto,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Tipo: ${widget.ejercicio.tipoMovimiento.etiqueta} • ROM: ${widget.ejercicio.romCm} cm',
                                    style: TextStyle(color: AppColors.textoSecundario, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 14),
                        Text(
                          widget.ejercicio.descripcion,
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 13, height: 1.4),
                        ),
                        SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: widget.ejercicio.musculosImplicados.map((m) {
                            return Chip(
                              label: Text(m),
                              backgroundColor: AppColors.fondo,
                              labelStyle: TextStyle(color: AppColors.tarjeta, fontSize: 12, fontWeight: FontWeight.bold),
                              side: BorderSide.none,
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 20),

                  // Tarjetas de Estadísticas Principales: Veces realizado & Máximo peso
                  Row(
                    children: [
                      Expanded(
                        child: Container(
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
                                children: [
                                  Icon(Icons.repeat, color: AppColors.tarjeta, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'REALIZADO',
                                    style: TextStyle(
                                      color: AppColors.textoSecundario,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 8),
                              Text(
                                '${_historial.length} ${_historial.length == 1 ? 'vez' : 'veces'}',
                                style: TextStyle(
                                  color: AppColors.texto,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Container(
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
                                children: [
                                  Icon(Icons.emoji_events, color: Colors.amber, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'RÉCORD MÁXIMO',
                                    style: TextStyle(
                                      color: AppColors.textoSecundario,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${_recordMaximo.toStringAsFixed(1)} kg',
                                style: const TextStyle(
                                  color: Colors.amber,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 24),

                  // Selector apilado verticalmente de Gráficas (una opción encima de la otra)
                  Text('SELECCIONAR GRÁFICA DE PROGRESO', style: AppTextStyles.subtitulo),
                  const SizedBox(height: 10),

                  Column(
                    children: [
                      // Opción 1 (Arriba): Carga Máxima (1RM)
                      GestureDetector(
                        onTap: () => setState(() => _selectedChartIndex = 0),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                          decoration: BoxDecoration(
                            color: _selectedChartIndex == 0
                                ? AppColors.tarjeta
                                : AppColors.superficie,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _selectedChartIndex == 0
                                  ? AppColors.tarjeta
                                  : AppColors.tarjeta.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.show_chart,
                                color: _selectedChartIndex == 0
                                    ? AppColors.negroTexto
                                    : AppColors.tarjeta,
                                size: 20,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'CARGA MÁXIMA (1RM)',
                                style: TextStyle(
                                  color: _selectedChartIndex == 0
                                      ? AppColors.negroTexto
                                      : AppColors.texto,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              Spacer(),
                              Icon(
                                _selectedChartIndex == 0
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: _selectedChartIndex == 0
                                    ? AppColors.negroTexto
                                    : AppColors.textoSecundario,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Opción 2 (Abajo): Carga Media por Serie (kg)
                      GestureDetector(
                        onTap: () => setState(() => _selectedChartIndex = 1),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                          decoration: BoxDecoration(
                            color: _selectedChartIndex == 1
                                ? AppColors.acento
                                : AppColors.superficie,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _selectedChartIndex == 1
                                  ? AppColors.acento
                                  : AppColors.acento.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.stacked_line_chart,
                                color: _selectedChartIndex == 1
                                    ? AppColors.negroTexto
                                    : AppColors.acento,
                                size: 20,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'CARGA MEDIA POR SERIE (KG)',
                                style: TextStyle(
                                  color: _selectedChartIndex == 1
                                      ? AppColors.negroTexto
                                      : AppColors.texto,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              Spacer(),
                              Icon(
                                _selectedChartIndex == 1
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: _selectedChartIndex == 1
                                    ? AppColors.negroTexto
                                    : AppColors.textoSecundario,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 16),

                  // Visualización de Gráfica Seleccionada
                  Container(
                    height: 230,
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(12, 20, 20, 10),
                    decoration: BoxDecoration(
                      color: AppColors.superficie,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: _selectedChartIndex == 0
                            ? AppColors.tarjeta.withValues(alpha: 0.3)
                            : AppColors.acento.withValues(alpha: 0.3),
                      ),
                    ),
                    child: _isLoading
                        ? Center(child: CircularProgressIndicator())
                        : _historial.isEmpty
                            ? Center(
                                child: Text(
                                  'Sin registros de entrenamiento todavía',
                                  style: TextStyle(color: AppColors.textoSecundario),
                                ),
                              )
                            : LineChart(
                                LineChartData(
                                  gridData: FlGridData(
                                    show: true,
                                    drawVerticalLine: false,
                                    getDrawingHorizontalLine: (val) => FlLine(
                                      color: AppColors.fondo,
                                      strokeWidth: 1,
                                    ),
                                  ),
                                  titlesData: FlTitlesData(
                                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                    leftTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 38,
                                        getTitlesWidget: (val, meta) {
                                          return Text(
                                            '${val.toStringAsFixed(0)}kg',
                                            style: TextStyle(color: AppColors.textoSecundario, fontSize: 10),
                                          );
                                        },
                                      ),
                                    ),
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        getTitlesWidget: (val, meta) {
                                          final index = val.toInt();
                                          if (index >= 0 && index < _historial.length) {
                                            final f = _historial[index].fecha;
                                            return Padding(
                                              padding: EdgeInsets.only(top: 6),
                                              child: Text(
                                                '${f.day}/${f.month}',
                                                style: TextStyle(color: AppColors.textoSecundario, fontSize: 10),
                                              ),
                                            );
                                          }
                                          return const Text('');
                                        },
                                      ),
                                    ),
                                  ),
                                  borderData: FlBorderData(show: false),
                                  lineTouchData: LineTouchData(
                                    touchTooltipData: LineTouchTooltipData(
                                      getTooltipItems: (touchedSpots) {
                                        return touchedSpots.map((spot) {
                                          final idx = spot.x.toInt();
                                          if (idx >= 0 && idx < _historial.length) {
                                            final item = _historial[idx];
                                            final fStr = dateFormat.format(item.fecha);
                                            final valStr = _selectedChartIndex == 0
                                                ? 'Máx: ${item.pesoMaximo} kg'
                                                : 'Medio: ${item.pesoMedio.toStringAsFixed(1)} kg';
                                            return LineTooltipItem(
                                              '$valStr\n$fStr\nRutina: ${item.nombreRutina}',
                                              TextStyle(
                                                color: AppColors.negroTexto,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            );
                                          }
                                          return null;
                                        }).toList();
                                      },
                                    ),
                                  ),
                                  lineBarsData: [
                                    LineChartBarData(
                                      spots: List.generate(_historial.length, (i) {
                                        final val = _selectedChartIndex == 0
                                            ? _historial[i].pesoMaximo
                                            : _historial[i].pesoMedio;
                                        return FlSpot(i.toDouble(), val);
                                      }),
                                      isCurved: false,
                                      color: _selectedChartIndex == 0
                                          ? AppColors.tarjeta
                                          : AppColors.acento,
                                      barWidth: 3,
                                      isStrokeCapRound: true,
                                      dotData: FlDotData(show: true),
                                      belowBarData: BarAreaData(
                                        show: true,
                                        color: _selectedChartIndex == 0
                                            ? AppColors.tarjeta.withValues(alpha: 0.15)
                                            : AppColors.acento.withValues(alpha: 0.15),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                  ),

                  SizedBox(height: 24),

                  // Historial Completo de Sesiones donde se realizó el Ejercicio
                  Text('HISTORIAL DE SESIONES', style: AppTextStyles.subtitulo),
                  const SizedBox(height: 12),

                  _isLoading
                      ? Center(child: CircularProgressIndicator())
                      : _historial.isEmpty
                          ? Center(
                              child: Padding(
                                padding: EdgeInsets.all(20),
                                child: Text(
                                  'Al completar tu primer entrenamiento este historial se actualizará.',
                                  style: TextStyle(color: AppColors.textoSecundario),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              physics: NeverScrollableScrollPhysics(),
                              itemCount: _historial.reversed.length,
                              separatorBuilder: (_, __) => SizedBox(height: 12),
                              itemBuilder: (context, i) {
                                final item = _historial.reversed.toList()[i];
                                return Container(
                                  padding: EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.superficie,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.2)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(Icons.event_note, color: AppColors.tarjeta, size: 18),
                                              SizedBox(width: 8),
                                              Text(
                                                dateFormat.format(item.fecha),
                                                style: TextStyle(
                                                  color: AppColors.texto,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                          Container(
                                            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: AppColors.fondo,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              item.nombreRutina,
                                              style: TextStyle(
                                                color: AppColors.tarjeta,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Divider(color: AppColors.fondo, height: 16),
                                      Text(
                                        '${item.totalSeries} series realizadas • Carga máxima: ${item.pesoMaximo} kg',
                                        style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                                      ),
                                      const SizedBox(height: 6),

                                      // Detalle de series
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: item.series.map((s) {
                                          return Container(
                                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: AppColors.fondo,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'S${s.numeroSerie}: ${s.repeticiones} reps @ ${s.pesoKg}kg',
                                              style: TextStyle(
                                                color: AppColors.texto,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
