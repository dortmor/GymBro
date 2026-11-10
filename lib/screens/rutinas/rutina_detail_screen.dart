import 'package:flutter/material.dart';
import '../../models/rutina.dart';
import '../../models/serie_realizada.dart';
import '../../services/rutina_service.dart';
import '../../services/sesion_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ejercicio_image_widget.dart';
import '../entrenamiento/ejecutar_entrenamiento_screen.dart';
import 'crear_rutina_screen.dart';

/// Pantalla para ver el detalle de una rutina existente con el desglose de series, repeticiones y descanso por ejercicio.
class RutinaDetailScreen extends StatefulWidget {
  final Rutina rutina;

  const RutinaDetailScreen({
    super.key,
    required this.rutina,
  });

  @override
  State<RutinaDetailScreen> createState() => _RutinaDetailScreenState();
}

class _RutinaDetailScreenState extends State<RutinaDetailScreen> {
  final _rutinaService = RutinaService();
  final _sesionService = SesionService();
  late Rutina _rutinaActual;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _rutinaActual = widget.rutina;
  }

  Future<List<SerieRealizada>?> _obtenerUltimasSeriesEjercicio(String ejercicioId) async {
    final personaIdVal = _rutinaActual.personaId.isNotEmpty ? _rutinaActual.personaId : '1';
    final ultimaSesion = await _sesionService.obtenerUltimaSesionDeRutina(_rutinaActual.id, personaId: personaIdVal);
    if (ultimaSesion != null) {
      final ejUltimo = ultimaSesion.ejercicios.where((e) => e.ejercicio.id == ejercicioId).firstOrNull;
      if (ejUltimo != null && ejUltimo.series.isNotEmpty) {
        return ejUltimo.series;
      }
    }
    final ultimoReg = await _sesionService.obtenerUltimoRegistroDeEjercicio(ejercicioId, personaId: personaIdVal);
    if (ultimoReg != null && ultimoReg.series.isNotEmpty) {
      return ultimoReg.series;
    }
    return null;
  }

  Future<void> _recargarRutina() async {
    try {
      final actualizada = await _rutinaService.obtenerPorId(_rutinaActual.id);
      if (mounted) {
        setState(() {
          _rutinaActual = actualizada;
        });
      }
    } catch (_) {}
  }

  Future<void> _abrirEditarRutina() async {
    final editado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CrearRutinaScreen(
          personaId: _rutinaActual.personaId,
          rutinaAEditar: _rutinaActual,
        ),
      ),
    );

    if (editado == true) {
      await _recargarRutina();
    }
  }

  Future<void> _eliminarRutina() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.superficie,
        title: Text('¿Eliminar Rutina?', style: TextStyle(color: AppColors.texto)),
        content: Text(
          '¿Estás seguro de que quieres eliminar la rutina "${_rutinaActual.nombre}"?',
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
      setState(() => _isDeleting = true);
      try {
        await _rutinaService.eliminar(_rutinaActual.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Rutina "${_rutinaActual.nombre}" eliminada')),
          );
          Navigator.pop(context, true);
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isDeleting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error al eliminar rutina: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) async {},
      child: Scaffold(
        backgroundColor: AppColors.fondo,
        appBar: AppBar(
          backgroundColor: AppColors.fondo,
          elevation: 0,
          title: Text(_rutinaActual.nombre.toUpperCase(), style: AppTextStyles.titulo),
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios, color: AppColors.texto),
            onPressed: () => Navigator.pop(context, true),
          ),
          actions: [
            IconButton(
              icon: Icon(Icons.edit_note, color: AppColors.tarjeta),
              tooltip: 'Editar Rutina',
              onPressed: _abrirEditarRutina,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: 'Eliminar Rutina',
              onPressed: _isDeleting ? null : _eliminarRutina,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.superficie,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.3)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _rutinaActual.nombre,
                              style: TextStyle(
                                color: AppColors.texto,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                              softWrap: true,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${_rutinaActual.ejerciciosConfigurados.length} ejercicios planificados',
                              style: TextStyle(color: AppColors.textoSecundario, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.tarjeta,
                          side: BorderSide(color: AppColors.tarjeta, width: 1.5),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _abrirEditarRutina,
                        icon: const Icon(Icons.edit, size: 16),
                        label: const Text('EDITAR', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('EJERCICIOS Y SERIES CONFIGURADAS', style: AppTextStyles.subtitulo),
                ),
              ),
              SizedBox(height: 12),

              Expanded(
                child: _rutinaActual.ejerciciosConfigurados.isEmpty
                    ? Center(
                        child: Text(
                          'Esta rutina no tiene ejercicios asignados',
                          style: TextStyle(color: AppColors.textoSecundario),
                        ),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.symmetric(horizontal: 20),
                        itemCount: _rutinaActual.ejerciciosConfigurados.length,
                        separatorBuilder: (_, __) => SizedBox(height: 14),
                        itemBuilder: (context, i) {
                          final item = _rutinaActual.ejerciciosConfigurados[i];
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
                                  children: [
                                    Stack(
                                      children: [
                                        EjercicioImageWidget(
                                          ejercicio: item.ejercicio,
                                          width: 44,
                                          height: 44,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        Positioned(
                                          left: 0,
                                          top: 0,
                                          child: Container(
                                            padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.tarjeta,
                                              borderRadius: BorderRadius.only(
                                                topLeft: Radius.circular(10),
                                                bottomRight: Radius.circular(8),
                                              ),
                                            ),
                                            child: Text(
                                              '#${i + 1}',
                                              style: TextStyle(
                                                color: AppColors.negroTexto,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        item.ejercicio.nombre,
                                        style: TextStyle(
                                          color: AppColors.texto,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${item.series.length} series',
                                      style: TextStyle(
                                        color: AppColors.tarjeta,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Músculos: ${item.ejercicio.musculosImplicados.join(', ')}',
                                  style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                                ),
                                Divider(color: AppColors.fondo, height: 16),

                                // Desglose de series (Última vez realizada vs plantilla)
                                FutureBuilder<List<SerieRealizada>?>(
                                  future: _obtenerUltimasSeriesEjercicio(item.ejercicio.id),
                                  builder: (context, snapshot) {
                                    final ultimasSeries = snapshot.data;
                                    final esUltimaVez = ultimasSeries != null && ultimasSeries.isNotEmpty;
                                    final seriesAMostrar = esUltimaVez ? ultimasSeries : item.series;

                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              esUltimaVez ? Icons.history : Icons.bookmark_border,
                                              size: 13,
                                              color: esUltimaVez ? AppColors.tarjeta : AppColors.textoSecundario,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              esUltimaVez ? 'ÚLTIMA VEZ REALIZADA' : 'PLANTILLA POR DEFECTO',
                                              style: TextStyle(
                                                color: esUltimaVez ? AppColors.tarjeta : AppColors.textoSecundario,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                letterSpacing: 0.8,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Column(
                                          children: seriesAMostrar.map((s) {
                                    return Padding(
                                      padding: EdgeInsets.symmetric(vertical: 3),
                                      child: Row(
                                        children: [
                                          Text(
                                            'Serie ${s.numeroSerie}:',
                                            style: TextStyle(
                                              color: AppColors.textoSecundario,
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            '${s.repeticiones} reps ${s.pesoKg > 0 ? "@ ${s.pesoKg}kg" : ""}',
                                            style: TextStyle(
                                              color: AppColors.texto,
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Spacer(),
                                          Icon(Icons.timer_outlined, size: 14, color: AppColors.tarjeta),
                                          SizedBox(width: 4),
                                          Text(
                                            '${s.descansoSegundos}s descanso',
                                            style: TextStyle(
                                              color: AppColors.textoSecundario,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                          }).toList(),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final finalizado = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => EjecutarEntrenamientoScreen(rutina: _rutinaActual),
                            ),
                          );
                          if (finalizado == true && context.mounted) {
                            Navigator.pop(context, true);
                          }
                        },
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Text('INICIAR ENTRENAMIENTO', textAlign: TextAlign.center),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
