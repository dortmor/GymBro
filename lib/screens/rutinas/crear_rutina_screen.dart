import '../../services/global_data_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/ejercicio.dart';
import '../../models/rutina.dart';
import '../../services/ejercicio_service.dart';
import '../../services/rutina_service.dart';
import '../../services/sesion_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ejercicio_image_widget.dart';
import '../ejercicios/crear_ejercicio_dialog.dart';

/// Pantalla para crear o editar la plantilla de una rutina de entrenamiento.
/// Permite definir el nombre de la rutina y seleccionar ejercicios directamente mediante
/// el botón [+] o consultar su información técnica completa con el botón [(i)].
class CrearRutinaScreen extends StatefulWidget {
  final String personaId;
  final Rutina? rutinaAEditar;

  const CrearRutinaScreen({
    super.key,
    this.personaId = '1',
    this.rutinaAEditar,
  });

  @override
  State<CrearRutinaScreen> createState() => _CrearRutinaScreenState();
}

class _CrearRutinaScreenState extends State<CrearRutinaScreen> {
  final _rutinaService = RutinaService();
  final _ejercicioService = EjercicioService();
  final _sesionService = SesionService();

  final _nombreController = TextEditingController();
  List<Ejercicio> _todosLosEjercicios = [];
  Map<String, int> _conteoEjercicios = {};
  List<EjercicioEnRutina> _ejerciciosConfigurados = [];
  bool _isLoading = true;
  bool _isSaving = false;

  String _busqueda = '';
  String _filtroMusculo = 'Todos';
  String _filtroEquipamiento = 'Todos';
  String _filtroTipoMovimiento = 'Todos';

  static const List<String> _gruposMusculares = [
    'Todos', 'Pecho', 'Espalda', 'Cuadriceps', 'Femoral', 'Gemelos', 'Aductores', 'Gluteos', 'Biceps', 'Triceps', 'Hombros', 'Antebrazos', 'Abdomen'
  ];

  static const List<String> _opcionesEquipamiento = [
    'Todos', 'Máquina', 'Polea', 'Mancuerna', 'Barra', 'Corporal'
  ];

  static const List<String> _opcionesTipo = [
    'Todos', 'Unilateral', 'Bilateral'
  ];

  bool get _esEdicion => widget.rutinaAEditar != null;

  void _onGlobalDataChanged() {
    if (mounted) _cargarEjercicios();
  }

  @override
  void initState() {
    super.initState();
    GlobalDataEvent.instance.addListener(_onGlobalDataChanged);
    if (widget.rutinaAEditar != null) {
      _nombreController.text = widget.rutinaAEditar!.nombre;
      _ejerciciosConfigurados = widget.rutinaAEditar!.ejerciciosConfigurados
          .map((e) => EjercicioEnRutina(
                ejercicio: e.ejercicio,
                series: e.series,
              ))
          .toList();
    }
    _cargarEjercicios();
  }

  @override
  void dispose() {
    GlobalDataEvent.instance.removeListener(_onGlobalDataChanged);
    _nombreController.dispose();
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

  List<Ejercicio> get _ejerciciosFiltrados {
    return _todosLosEjercicios.where((ej) {
      final coincideBusqueda = ej.nombre.toLowerCase().contains(_busqueda.toLowerCase());

      final coincideMusculo = _filtroMusculo == 'Todos' ||
          ej.musculosImplicados.any((m) => m.toLowerCase().contains(_filtroMusculo.toLowerCase()));

      final coincideEquipamiento = _filtroEquipamiento == 'Todos' ||
          ej.equipamiento.etiqueta.toLowerCase() == _filtroEquipamiento.toLowerCase();

      final coincideTipo = _filtroTipoMovimiento == 'Todos' ||
          ej.tipoMovimiento.name.toLowerCase() == _filtroTipoMovimiento.toLowerCase();

      return coincideBusqueda && coincideMusculo && coincideEquipamiento && coincideTipo;
    }).toList();
  }

  bool _estaSeleccionado(Ejercicio ej) {
    return _ejerciciosConfigurados.any((e) => e.ejercicio.id == ej.id);
  }

  void _toggleSeleccion(Ejercicio ejercicio) {
    setState(() {
      if (_estaSeleccionado(ejercicio)) {
        _ejerciciosConfigurados.removeWhere((e) => e.ejercicio.id == ejercicio.id);
      } else {
        _ejerciciosConfigurados.add(EjercicioEnRutina(ejercicio: ejercicio));
      }
    });
  }

  void _mostrarDetalleEjercicioBottomSheet(Ejercicio ejercicio) {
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
          builder: (context, setSheetState) {
            final seleccionado = _estaSeleccionado(ejercicio);
            final viewPaddingBottom = MediaQuery.of(ctx).viewPadding.bottom;
            final viewInsetsBottom = MediaQuery.of(ctx).viewInsets.bottom;
            final bottomPadding = viewInsetsBottom > 0 ? viewInsetsBottom + 16 : (viewPaddingBottom > 0 ? viewPaddingBottom + 20 : 24.0);
            final musculoPrincipal = ejercicio.musculosImplicados.isNotEmpty
                ? ejercicio.musculosImplicados.first
                : ejercicio.grupoPrincipal;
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
                                  onSelected: (_) => setSheetState(() => mostrarFotoMusculo = false),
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
                                  onSelected: (_) => setSheetState(() => mostrarFotoMusculo = true),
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
                            onTap: () => setSheetState(() => mostrarFotoMusculo = !mostrarFotoMusculo),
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
                                      ejercicio: ejercicio,
                                      height: 180,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          Text(
                            ejercicio.nombre,
                            style: TextStyle(
                              color: AppColors.texto,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tipo: ' + ejercicio.tipoMovimiento.etiqueta + ' • ROM: ' + ejercicio.romCm.toString() + ' cm',
                            style: TextStyle(color: AppColors.textoSecundario, fontSize: 13),
                          ),
                          SizedBox(height: 16),
                          Text(
                            'Músculos Implicados:',
                            style: TextStyle(color: AppColors.texto, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: ejercicio.musculosImplicados.map((m) {
                              return Chip(
                                label: Text(m),
                                backgroundColor: AppColors.fondo,
                                labelStyle: TextStyle(color: AppColors.tarjeta, fontSize: 12),
                                side: BorderSide.none,
                              );
                            }).toList(),
                          ),
                          SizedBox(height: 14),
                          Text(
                            'Descripción del Ejercicio:',
                            style: TextStyle(color: AppColors.texto, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          SizedBox(height: 6),
                          Text(
                            ejercicio.descripcion.isNotEmpty ? ejercicio.descripcion : 'Sin descripción adicional.',
                            style: TextStyle(color: AppColors.textoSecundario, fontSize: 14, height: 1.4),
                          ),
                          SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 10),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: seleccionado ? Colors.redAccent : AppColors.tarjeta,
                      foregroundColor: seleccionado ? Colors.white : AppColors.negroTexto,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () {
                      _toggleSeleccion(ejercicio);
                      setSheetState(() {});
                      Navigator.pop(ctx);
                    },
                    child: Text(
                      seleccionado ? 'QUITAR DE LA RUTINA' : 'AÑADIR A LA RUTINA',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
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


  Future<void> _guardarRutina() async {
    final nombre = _nombreController.text.trim();
    if (nombre.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, introduce un nombre para la rutina'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_ejerciciosConfigurados.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona al menos un ejercicio para la rutina'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      if (_esEdicion) {
        final rutinaModificada = Rutina(
          id: widget.rutinaAEditar!.id,
          personaId: widget.rutinaAEditar!.personaId,
          nombre: nombre,
          ejerciciosConfigurados: _ejerciciosConfigurados,
          imagenUrl: widget.rutinaAEditar!.imagenUrl,
        );

        await _rutinaService.actualizar(rutinaModificada);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('¡Rutina "$nombre" actualizada con éxito!'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        final nuevaRutina = Rutina(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          personaId: widget.personaId,
          nombre: nombre,
          ejerciciosConfigurados: _ejerciciosConfigurados,
        );

        await _rutinaService.crear(nuevaRutina);
      GlobalDataEvent.instance.notifyDataChanged();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('¡Rutina "$nombre" creada con éxito!'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al guardar la rutina: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tituloPantalla = _esEdicion ? 'EDITAR RUTINA' : 'CREAR NUEVA RUTINA';

    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        backgroundColor: AppColors.fondo,
        elevation: 0,
        title: Text(tituloPantalla, style: AppTextStyles.titulo),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: AppColors.texto),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Campo Nombre de Rutina
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              child: TextField(
                controller: _nombreController,
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
                minLines: 1,
                maxLines: 2,
                style: TextStyle(color: AppColors.texto, fontWeight: FontWeight.bold, fontSize: 16),
                decoration: InputDecoration(
                  labelText: 'Nombre de la rutina',
                  labelStyle: TextStyle(color: AppColors.tarjeta, fontWeight: FontWeight.bold),
                  hintText: 'Ej: Rutina Pecho & Tríceps',
                  prefixIcon: Icon(Icons.edit_note, color: AppColors.tarjeta, size: 28),
                  filled: true,
                  fillColor: AppColors.superficie,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppColors.tarjeta.withValues(alpha: 0.3)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppColors.tarjeta, width: 2),
                  ),
                ),
              ),
            ),

            // Buscador y Filtros por Músculo
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    onChanged: (val) => setState(() => _busqueda = val),
                    style: TextStyle(color: AppColors.texto),
                    decoration: InputDecoration(
                      hintText: 'Buscar ejercicio por nombre...',
                      prefixIcon: Icon(Icons.search, color: AppColors.textoSecundario),
                      suffixIcon: _busqueda.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear, color: AppColors.textoSecundario),
                              onPressed: () => setState(() => _busqueda = ''),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Filtrar por Músculo:', style: AppTextStyles.subtitulo),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(Icons.add, size: 16, color: AppColors.tarjeta),
                        label: Text(
                          'Crear ejercicio',
                          style: TextStyle(color: AppColors.tarjeta, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        onPressed: () async {
                          final nuevo = await CrearEjercicioModal.mostrar(context);
                          if (nuevo != null && mounted) {
                            _toggleSeleccion(nuevo);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _gruposMusculares.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final musculo = _gruposMusculares[index];
                        final seleccionado = _filtroMusculo == musculo;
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
                          label: Text(musculo, style: TextStyle(fontSize: 12)),
                          selected: seleccionado,
                          onSelected: (_) => setState(() => _filtroMusculo = musculo),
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
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Text('Equipamiento:', style: TextStyle(color: AppColors.textoSecundario, fontSize: 11, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SizedBox(
                          height: 32,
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
                  SizedBox(height: 6),
                  Row(
                    children: [
                      Text('Tipo:', style: TextStyle(color: AppColors.textoSecundario, fontSize: 11, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SizedBox(
                          height: 32,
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
                  SizedBox(height: 10),
                ],
              ),
            ),

            Divider(color: AppColors.superficie, height: 1),

            // Lista de ejercicios con DOBLE OPCIÓN: [+] añadir directo e [(i)] ver info
            Expanded(
              child: _isLoading
                  ? Center(child: CircularProgressIndicator())
                  : _ejerciciosFiltrados.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'No se encontraron ejercicios con ese filtro',
                                style: TextStyle(color: AppColors.textoSecundario),
                              ),
                              const SizedBox(height: 12),
                              TextButton.icon(
                                icon: Icon(Icons.add_circle_outline, color: AppColors.tarjeta, size: 18),
                                label: Text(
                                  'Crear ejercicio propio',
                                  style: TextStyle(color: AppColors.tarjeta, fontWeight: FontWeight.bold),
                                ),
                                onPressed: () async {
                                  final nuevo = await CrearEjercicioModal.mostrar(context);
                                  if (nuevo != null && mounted) {
                                    _toggleSeleccion(nuevo);
                                  }
                                },
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          itemCount: _ejerciciosFiltrados.length,
                          separatorBuilder: (_, __) => SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final ejercicio = _ejerciciosFiltrados[i];
                            final seleccionado = _estaSeleccionado(ejercicio);

                            return Container(
                              decoration: BoxDecoration(
                                color: seleccionado
                                    ? AppColors.tarjeta.withValues(alpha: 0.15)
                                    : AppColors.superficie,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: seleccionado ? AppColors.tarjeta : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: ListTile(
                                leading: Stack(
                                  children: [
                                    EjercicioImageWidget(
                                      ejercicio: ejercicio,
                                      width: 44,
                                      height: 44,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    if (seleccionado)
                                      Positioned.fill(
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: AppColors.tarjeta.withValues(alpha: 0.7),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Icon(
                                            Icons.check,
                                            color: AppColors.negroTexto,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                title: Text(
                                  ejercicio.nombre,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: seleccionado ? AppColors.tarjeta : AppColors.texto,
                                  ),
                                ),
                                subtitle: Text(
                                  'Músculos: ${ejercicio.musculosImplicados.join(', ')}',
                                  style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                                ),
                                // Trailing con AMBAS OPCIONES: (i) información y (+) añadir/quitar directo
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
                                    SizedBox(width: 4),
                                    // Botón 1: Info (i) desplegable
                                    IconButton(
                                      icon: Icon(Icons.info_outline, color: AppColors.textoSecundario),
                                      tooltip: 'Ver información técnica',
                                      onPressed: () => _mostrarDetalleEjercicioBottomSheet(ejercicio),
                                    ),
                                    // Botón 2: Añadir / Quitar directo (+)
                                    IconButton(
                                      icon: Icon(
                                        seleccionado ? Icons.check_circle : Icons.add_circle_outline,
                                        color: seleccionado ? AppColors.tarjeta : AppColors.texto,
                                        size: 26,
                                      ),
                                      tooltip: seleccionado ? 'Quitar ejercicio' : 'Añadir ejercicio directamente',
                                      onPressed: () => _toggleSeleccion(ejercicio),
                                    ),
                                  ],
                                ),
                                onTap: () => _mostrarDetalleEjercicioBottomSheet(ejercicio),
                              ),
                            );
                          },
                        ),
            ),

            // Barra inferior resumen y botón de guardar
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              decoration: BoxDecoration(
                color: AppColors.superficie,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_ejerciciosConfigurados.length} ejercicios seleccionados',
                          style: TextStyle(
                            color: AppColors.texto,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        if (_ejerciciosConfigurados.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              _ejerciciosConfigurados.map((e) => e.ejercicio.nombre).join(', '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textoSecundario,
                                fontSize: 12,
                                height: 1.2,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isSaving ? null : _guardarRutina,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _esEdicion ? 'GUARDAR CAMBIOS' : 'GUARDAR RUTINA',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
