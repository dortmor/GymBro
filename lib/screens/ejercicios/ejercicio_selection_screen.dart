import 'package:flutter/material.dart';
import '../../services/global_data_event.dart';
import '../../models/ejercicio.dart';
import '../../services/ejercicio_service.dart';
import '../../services/sesion_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ejercicio_image_widget.dart';
import 'crear_ejercicio_dialog.dart';
import 'ejercicio_detail_screen.dart';

/// Catálogo de ejercicios con filtros por Músculo, Equipamiento (Máquina, Polea, Mancuerna, etc.) y Tipo de Movimiento.
class EjercicioSelectionScreen extends StatefulWidget {
  const EjercicioSelectionScreen({super.key});

  @override
  State<EjercicioSelectionScreen> createState() => _EjercicioSelectionScreenState();
}

class _EjercicioSelectionScreenState extends State<EjercicioSelectionScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final _ejercicioService = EjercicioService();
  final _sesionService = SesionService();
  List<Ejercicio> _todosLosEjercicios = [];
  Map<String, int> _conteoEjercicios = {};
  bool _isLoading = true;

  final Set<String> _filtrosSeleccionados = {'Todos'};
  String _filtroEquipamiento = 'Todos';
  String _filtroTipoMovimiento = 'Todos';
  String _busqueda = '';
  final TextEditingController _searchController = TextEditingController();

  static const List<String> _grupos = [
    'Todos',
    'Pecho',
    'Espalda',
    'Cuadriceps',
    'Femoral',
    'Gemelos',
    'Aductores',
    'Gluteos',
    'Biceps',
    'Triceps',
    'Hombros',
    'Antebrazos',
    'Abdomen',
  ];

  static const List<String> _opcionesEquipamiento = [
    'Todos',
    'Máquina',
    'Polea',
    'Mancuerna',
    'Barra',
    'Corporal',
  ];

  static const List<String> _opcionesTipo = [
    'Todos',
    'Unilateral',
    'Bilateral',
  ];

  void _onGlobalDataChanged() {
    if (mounted) _cargarEjercicios();
  }

  @override
  void initState() {
    super.initState();
    GlobalDataEvent.instance.addListener(_onGlobalDataChanged);
    _cargarEjercicios();
  }

  @override
  void dispose() {
    GlobalDataEvent.instance.removeListener(_onGlobalDataChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _cargarEjercicios() async {
    try {
      final list = await _ejercicioService.obtenerTodos();
      final conteo = await _sesionService.obtenerConteoUsoEjercicios();
      if (mounted) {
        setState(() {
          _todosLosEjercicios = list;
          _conteoEjercicios = conteo;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _toggleFiltro(String grupo) {
    setState(() {
      if (grupo == 'Todos') {
        _filtrosSeleccionados.clear();
        _filtrosSeleccionados.add('Todos');
      } else {
        _filtrosSeleccionados.remove('Todos');
        if (_filtrosSeleccionados.contains(grupo)) {
          _filtrosSeleccionados.remove(grupo);
        } else {
          _filtrosSeleccionados.add(grupo);
        }

        if (_filtrosSeleccionados.isEmpty) {
          _filtrosSeleccionados.add('Todos');
        }
      }
    });
  }

  List<Ejercicio> get _ejerciciosFiltrados {
    return _todosLosEjercicios.where((e) {
      final coincideGrupo = _filtrosSeleccionados.contains('Todos') ||
          e.musculosImplicados.any((m) {
            return _filtrosSeleccionados.any(
              (f) => m.toLowerCase().contains(f.toLowerCase()),
            );
          });

      final coincideEquipamiento = _filtroEquipamiento == 'Todos' ||
          e.equipamiento.etiqueta.toLowerCase() == _filtroEquipamiento.toLowerCase();

      final coincideTipo = _filtroTipoMovimiento == 'Todos' ||
          e.tipoMovimiento.name.toLowerCase() == _filtroTipoMovimiento.toLowerCase();

      final coincideBusqueda = e.nombre.toLowerCase().contains(_busqueda.toLowerCase());

      return coincideGrupo && coincideEquipamiento && coincideTipo && coincideBusqueda;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (context, _) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('CATÁLOGO DE EJERCICIOS', style: AppTextStyles.titulo),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.tarjeta,
                        foregroundColor: AppColors.negroTexto,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: Icon(Icons.add, size: 16, color: AppColors.negroTexto),
                      label: const Text(
                        'CREAR',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
                      ),
                      onPressed: () => CrearEjercicioModal.mostrar(context),
                    ),
                  ],
                ),
                SizedBox(height: 14),

                // Buscador por nombre
                TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _busqueda = v),
                  style: TextStyle(color: AppColors.texto),
                  decoration: InputDecoration(
                    hintText: 'Buscar ejercicio...',
                    prefixIcon: Icon(Icons.search, color: AppColors.textoSecundario),
                    suffixIcon: _busqueda.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear, color: AppColors.textoSecundario),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _busqueda = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.superficie,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                SizedBox(height: 12),

                // Filtro por Músculo
                Row(
                  children: [
                    Icon(Icons.fitness_center, color: AppColors.tarjeta, size: 16),
                    SizedBox(width: 6),
                    Text(
                      _filtrosSeleccionados.contains('Todos')
                          ? 'Músculos (Todos)'
                          : 'Músculos (${_filtrosSeleccionados.length})',
                      style: TextStyle(color: AppColors.textoSecundario, fontWeight: FontWeight.bold, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _grupos.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final grupo = _grupos[i];
                      final seleccionado = _filtrosSeleccionados.contains(grupo);
                      final imgPath = Ejercicio.getGrupoMuscularAssetPath(grupo);
                      return FilterChip(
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
                        label: Text(grupo, style: TextStyle(fontSize: 12)),
                        selected: seleccionado,
                        onSelected: (_) => _toggleFiltro(grupo),
                        selectedColor: AppColors.tarjeta,
                        backgroundColor: AppColors.superficie,
                        checkmarkColor: AppColors.negroTexto,
                        labelStyle: TextStyle(
                          color: seleccionado ? AppColors.negroTexto : AppColors.texto,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(height: 10),

                // Filtro por Equipamiento (Máquina, Polea, Mancuerna, etc.)
                Row(
                  children: [
                    Icon(Icons.build_circle_outlined, color: AppColors.tarjeta, size: 16),
                    SizedBox(width: 6),
                    Text(
                      'Equipamiento:',
                      style: TextStyle(color: AppColors.textoSecundario, fontWeight: FontWeight.bold, fontSize: 11),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _opcionesEquipamiento.length,
                          separatorBuilder: (_, __) => SizedBox(width: 6),
                          itemBuilder: (context, i) {
                            final eq = _opcionesEquipamiento[i];
                            final seleccionado = _filtroEquipamiento == eq;
                            return ChoiceChip(
                              label: Text(eq, style: TextStyle(fontSize: 11)),
                              selected: seleccionado,
                              onSelected: (_) => setState(() => _filtroEquipamiento = eq),
                              selectedColor: AppColors.tarjeta,
                              backgroundColor: AppColors.superficie,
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

                // Filtro por Tipo de Movimiento (Unilateral / Bilateral)
                Row(
                  children: [
                    Icon(Icons.swap_horiz, color: AppColors.tarjeta, size: 16),
                    SizedBox(width: 6),
                    Text(
                      'Tipo:',
                      style: TextStyle(color: AppColors.textoSecundario, fontWeight: FontWeight.bold, fontSize: 11),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _opcionesTipo.length,
                          separatorBuilder: (_, __) => SizedBox(width: 6),
                          itemBuilder: (context, i) {
                            final t = _opcionesTipo[i];
                            final seleccionado = _filtroTipoMovimiento == t;
                            return ChoiceChip(
                              label: Text(t, style: TextStyle(fontSize: 11)),
                              selected: seleccionado,
                              onSelected: (_) => setState(() => _filtroTipoMovimiento = t),
                              selectedColor: AppColors.tarjeta,
                              backgroundColor: AppColors.superficie,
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
                const SizedBox(height: 12),

                // Lista de ejercicios
                Expanded(
                  child: _isLoading
                      ? Center(child: CircularProgressIndicator())
                      : _ejerciciosFiltrados.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'No se encontraron ejercicios con los filtros seleccionados',
                                    style: TextStyle(color: AppColors.textoSecundario),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  TextButton.icon(
                                    icon: Icon(Icons.add_circle_outline, color: AppColors.tarjeta, size: 18),
                                    label: Text(
                                      'Crear nuevo ejercicio',
                                      style: TextStyle(color: AppColors.tarjeta, fontWeight: FontWeight.bold),
                                    ),
                                    onPressed: () => CrearEjercicioModal.mostrar(context),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              itemCount: _ejerciciosFiltrados.length,
                              separatorBuilder: (_, __) => SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final ejercicio = _ejerciciosFiltrados[i];
                                return Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.superficie,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.2)),
                                  ),
                                  child: ListTile(
                                    leading: EjercicioImageWidget(
                                      ejercicio: ejercicio,
                                      width: 44,
                                      height: 44,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    title: Text(
                                      ejercicio.nombre,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.texto,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${ejercicio.equipamiento.etiqueta} • ${ejercicio.tipoMovimiento.etiqueta} • Músculos: ${ejercicio.musculosImplicados.join(', ')}',
                                      style: TextStyle(color: AppColors.textoSecundario, fontSize: 11),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppColors.tarjeta.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.3)),
                                          ),
                                          child: Text(
                                            '${_conteoEjercicios[ejercicio.id] ?? 0}',
                                            style: TextStyle(
                                              color: AppColors.tarjeta,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Icon(Icons.arrow_forward_ios, color: AppColors.textoSecundario, size: 16),
                                      ],
                                    ),
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => EjercicioDetailScreen(ejercicio: ejercicio),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              },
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
