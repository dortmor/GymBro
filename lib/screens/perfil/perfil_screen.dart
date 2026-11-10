import '../../services/global_data_event.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../models/persona.dart';
import '../../models/sesion_entrenamiento.dart';
import '../../services/persona_service.dart';
import '../../services/sesion_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/calculadora_entrenamiento.dart';
import '../../widgets/stat_card.dart';
import 'dart:io';
import 'package:share_plus/share_plus.dart';
import '../../services/local_database_service.dart';

/// Pantalla 4 del wireframe: avatar, peso/altura actuales,
/// botón "Actualizar mis medidas", gráfica de tonelaje e historial en SQLite local.
class PerfilScreen extends StatefulWidget {
  const PerfilScreen({super.key});

  @override
  State<PerfilScreen> createState() => PerfilScreenState();
}

class PerfilScreenState extends State<PerfilScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _personaService = PersonaService();
  final _sesionService = SesionService();

  Persona? _persona;
  List<SesionEntrenamiento> _sesiones = [];
  int _totalSesiones = 0;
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
      final personaLocal = await _personaService.obtener('1');
      final sesionesLocal = await _sesionService.obtenerTodas('1');
      if (mounted) {
        setState(() {
          _persona = personaLocal;
          _sesiones = sesionesLocal;
          _totalSesiones = sesionesLocal.length;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error al cargar datos de perfil desde la base de datos local: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _showEditNameDialog() async {
    if (_persona == null) return;
    final TextEditingController nameController =
        TextEditingController(text: _persona!.nombre);
    AppThemeMode temaSeleccionado = ThemeManager.instance.currentTheme;

    final newName = await showDialog<String>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.superficie,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text('Perfil y Ajustes', style: TextStyle(fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nombre de usuario', style: TextStyle(fontSize: 12, color: AppColors.textoSecundario, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: nameController,
                      inputFormatters: [LengthLimitingTextInputFormatter(30)],
                      decoration: InputDecoration(
                        hintText: 'Tu nombre',
                      ),
                      textCapitalization: TextCapitalization.words,
                    ),
                    SizedBox(height: 20),
                    Text('Tema de la aplicación', style: TextStyle(fontSize: 12, color: AppColors.textoSecundario, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildThemeOption(
                          context,
                          modo: AppThemeMode.verde,
                          nombre: 'Verde',
                          color: const Color(0xFFA9B5A0),
                          seleccionado: temaSeleccionado == AppThemeMode.verde,
                          onTap: () {
                            setDialogState(() => temaSeleccionado = AppThemeMode.verde);
                            ThemeManager.instance.cambiarTema(AppThemeMode.verde);
                          },
                        ),
                        _buildThemeOption(
                          context,
                          modo: AppThemeMode.azul,
                          nombre: 'Azul Neón',
                          color: const Color(0xFF42A5F5),
                          seleccionado: temaSeleccionado == AppThemeMode.azul,
                          onTap: () {
                            setDialogState(() => temaSeleccionado = AppThemeMode.azul);
                            ThemeManager.instance.cambiarTema(AppThemeMode.azul);
                          },
                        ),
                        _buildThemeOption(
                          context,
                          modo: AppThemeMode.naranja,
                          nombre: 'Fuego',
                          color: const Color(0xFFFF9800),
                          seleccionado: temaSeleccionado == AppThemeMode.naranja,
                          onTap: () {
                            setDialogState(() => temaSeleccionado = AppThemeMode.naranja);
                            ThemeManager.instance.cambiarTema(AppThemeMode.naranja);
                          },
                        ),
                        _buildThemeOption(
                          context,
                          modo: AppThemeMode.purpura,
                          nombre: 'Púrpura',
                          color: const Color(0xFFAB47BC),
                          seleccionado: temaSeleccionado == AppThemeMode.purpura,
                          onTap: () {
                            setDialogState(() => temaSeleccionado = AppThemeMode.purpura);
                            ThemeManager.instance.cambiarTema(AppThemeMode.purpura);
                          },
                        ),
                        _buildThemeOption(
                          context,
                          modo: AppThemeMode.rojo,
                          nombre: 'Sangre',
                          color: const Color(0xFFE53935),
                          seleccionado: temaSeleccionado == AppThemeMode.rojo,
                          onTap: () {
                            setDialogState(() => temaSeleccionado = AppThemeMode.rojo);
                            ThemeManager.instance.cambiarTema(AppThemeMode.rojo);
                          },
                        ),
                        _buildThemeOption(
                          context,
                          modo: AppThemeMode.dorado,
                          nombre: 'Dorado',
                          color: const Color(0xFFFFD54F),
                          seleccionado: temaSeleccionado == AppThemeMode.dorado,
                          onTap: () {
                            setDialogState(() => temaSeleccionado = AppThemeMode.dorado);
                            ThemeManager.instance.cambiarTema(AppThemeMode.dorado);
                          },
                        ),
                        _buildThemeOption(
                          context,
                          modo: AppThemeMode.cyan,
                          nombre: 'Hielo',
                          color: const Color(0xFF26C6DA),
                          seleccionado: temaSeleccionado == AppThemeMode.cyan,
                          onTap: () {
                            setDialogState(() => temaSeleccionado = AppThemeMode.cyan);
                            ThemeManager.instance.cambiarTema(AppThemeMode.cyan);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Cancelar', style: TextStyle(color: AppColors.textoSecundario)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  ),
                  onPressed: () => Navigator.of(context).pop(nameController.text),
                  child: const Text('Guardar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (newName != null && newName.isNotEmpty && newName != _persona!.nombre) {
      final updatedPersona = _persona!.copyWith(nombre: newName);

      setState(() {
        _persona = updatedPersona;
      });

      try {
        await _personaService.actualizar(updatedPersona);
      } catch (e) {
        debugPrint('Error al actualizar nombre en base de datos local: $e');
      }
    }
  }

  Widget _buildThemeOption(
    BuildContext context, {
    required AppThemeMode modo,
    required String nombre,
    required Color color,
    required bool seleccionado,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.fondo,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: seleccionado ? color : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: 6),
            Text(
              nombre,
              style: TextStyle(
                fontSize: 12,
                fontWeight: seleccionado ? FontWeight.bold : FontWeight.normal,
                color: AppColors.texto,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const List<String> _avataresDisponibles = [
    'assets/avatares/aguila.png',
    'assets/avatares/canguro.png',
    'assets/avatares/conejo.png',
    'assets/avatares/elefante.png',
    'assets/avatares/gorila.png',
    'assets/avatares/leon.png',
    'assets/avatares/lince.png',
    'assets/avatares/lobo.png',
    'assets/avatares/oso.png',
    'assets/avatares/rinoceronte.png',
    'assets/avatares/tigre.png',
    'assets/avatares/zorro.png',
  ];

  Future<void> _mostrarSelectorAvatarBottomSheet() async {
    if (_persona == null) return;

    await showModalBottomSheet(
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
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7,
          ),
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
              Text(
                'Elige tu Avatar de Perfil',
                style: AppTextStyles.titulo,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: _avataresDisponibles.length,
                  itemBuilder: (context, index) {
                    final avatarPath = _avataresDisponibles[index];
                    final esSeleccionado = _persona?.avatarUrl == avatarPath;

                    return GestureDetector(
                      onTap: () async {
                        final updatedPersona = _persona!.copyWith(avatarUrl: avatarPath);
                        setState(() {
                          _persona = updatedPersona;
                        });
                        Navigator.pop(ctx);

                        try {
                          await _personaService.actualizar(updatedPersona);
                        } catch (e) {
                          debugPrint('Error al guardar avatar seleccionado: $e');
                        }
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: esSeleccionado ? AppColors.tarjeta : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            avatarPath,
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.person,
                              size: 36,
                              color: AppColors.textoSecundario,
                            ),
                          ),
                        ),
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
  }

  Future<void> _showUpdateMeasuresBottomSheet() async {
    if (_persona == null) return;
    final persona = _persona!;
    final pesoController = TextEditingController(text: persona.pesoKg.toString());
    final alturaController = TextEditingController(text: persona.alturaCm.toString());
    final grasaController = TextEditingController(
        text: persona.porcentajeGrasa?.toString() ?? '');
    final musculoController = TextEditingController(
        text: persona.masaMuscularKg?.toString() ?? '');
    final edadController = TextEditingController(text: persona.edad.toString());

    Sexo sexoSeleccionado = persona.sexo;
    int diasObjetivoSeleccionado = persona.diasObjetivoSemana;
    List<int> diasSemanaSeleccionados = List<int>.from(persona.diasSemanaEntreno);

    final nombresDias = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final bottomPadding = MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom;

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bottomPadding),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Actualizar Medidas y Objetivos',
                      style: AppTextStyles.titulo,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    DropdownButtonFormField<Sexo>(
                      initialValue: sexoSeleccionado,
                      decoration: const InputDecoration(
                        labelText: 'Sexo',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: Sexo.hombre, child: Text('Hombre')),
                        DropdownMenuItem(value: Sexo.mujer, child: Text('Mujer')),
                      ],
                      onChanged: (Sexo? newValue) {
                        if (newValue != null) {
                          setModalState(() => sexoSeleccionado = newValue);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: edadController,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Edad (años)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: pesoController,
                      inputFormatters: [LengthLimitingTextInputFormatter(6)],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Peso (kg)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: alturaController,
                      inputFormatters: [LengthLimitingTextInputFormatter(6)],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Altura (cm)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: grasaController,
                      inputFormatters: [LengthLimitingTextInputFormatter(5)],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: '% Grasa Corporal (opcional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: musculoController,
                      inputFormatters: [LengthLimitingTextInputFormatter(5)],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Masa muscular (kg) - opcional',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Configuración de Objetivos de Entrenamiento
                    Text(
                      'Objetivo Semanal de Entrenamientos',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.texto,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          'Días a entrenar por semana:',
                          style: TextStyle(color: AppColors.textoSecundario, fontSize: 13),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(Icons.remove_circle_outline, color: AppColors.tarjeta),
                          onPressed: diasObjetivoSeleccionado > 1
                              ? () => setModalState(() {
                                    diasObjetivoSeleccionado--;
                                    while (diasSemanaSeleccionados.length > diasObjetivoSeleccionado) {
                                      diasSemanaSeleccionados.removeLast();
                                    }
                                  })
                              : null,
                        ),
                        Text(
                          '$diasObjetivoSeleccionado',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.texto,
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.add_circle_outline, color: AppColors.tarjeta),
                          onPressed: diasObjetivoSeleccionado < 7
                              ? () => setModalState(() => diasObjetivoSeleccionado++)
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Selecciona tus días de entrenamiento (${diasSemanaSeleccionados.length} de $diasObjetivoSeleccionado máximos):',
                      style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(7, (index) {
                        final diaNum = index + 1; // 1 = Lunes
                        final esSeleccionado = diasSemanaSeleccionados.contains(diaNum);
                        return GestureDetector(
                          onTap: () {
                            setModalState(() {
                              if (esSeleccionado) {
                                if (diasSemanaSeleccionados.length > 1) {
                                  diasSemanaSeleccionados.remove(diaNum);
                                }
                              } else {
                                if (diasSemanaSeleccionados.length < diasObjetivoSeleccionado) {
                                  diasSemanaSeleccionados.add(diaNum);
                                  diasSemanaSeleccionados.sort();
                                }
                              }
                            });
                          },
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: esSeleccionado ? AppColors.tarjeta : AppColors.fondo,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: esSeleccionado ? AppColors.acento : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              nombresDias[index],
                              style: TextStyle(
                                color: esSeleccionado ? AppColors.negroTexto : AppColors.texto,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),

                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () {
                        final newPeso = double.tryParse(pesoController.text);
                        final newAltura = double.tryParse(alturaController.text);
                        final newGrasa = double.tryParse(grasaController.text);
                        double? newMusculo = double.tryParse(musculoController.text);
                        final newEdad = int.tryParse(edadController.text);

                        if (newMusculo == null && newPeso != null && newGrasa != null) {
                          final ffm = newPeso * (1 - (newGrasa / 100));
                          newMusculo = ffm * 0.52;
                        }

                        if (newPeso != null && newAltura != null && newEdad != null) {
                          Navigator.of(context).pop({
                            'pesoKg': newPeso,
                            'alturaCm': newAltura,
                            'porcentajeGrasa': newGrasa,
                            'masaMuscularKg': newMusculo,
                            'sexo': sexoSeleccionado,
                            'edad': newEdad,
                            'diasObjetivoSemana': diasObjetivoSeleccionado,
                            'diasSemanaEntreno': diasSemanaSeleccionados,
                          });
                        }
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text('GUARDAR CAMBIOS'),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).then((result) async {
      if (result != null && result is Map<String, dynamic> && _persona != null) {
        final updatedPersona = _persona!.copyWith(
          pesoKg: result['pesoKg'],
          alturaCm: result['alturaCm'],
          porcentajeGrasa: result['porcentajeGrasa'],
          masaMuscularKg: result['masaMuscularKg'],
          sexo: result['sexo'],
          edad: result['edad'],
          diasObjetivoSemana: result['diasObjetivoSemana'],
          diasSemanaEntreno: result['diasSemanaEntreno'],
        );

        setState(() {
          _persona = updatedPersona;
        });

        try {
          await _personaService.actualizar(updatedPersona);
        } catch (e) {
          debugPrint('Error al actualizar medidas en base de datos local: $e');
        }
      }
    });
  }

  Future<void> _exportDatabase() async {
    final path = await LocalDatabaseService().obtenerPathBaseDatos();
    if (path == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No soportado en esta plataforma')),
        );
      }
      return;
    }
    
    final file = File(path);
    if (!await file.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Base de datos no encontrada')),
        );
      }
      return;
    }
    
    try {
      await Share.shareXFiles([XFile(path)], text: 'Copia de seguridad GymBro (gymbro_local.db)');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al exportar: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_isLoading && _persona == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final persona = _persona!;

    final String textSex = persona.sexo == Sexo.hombre 
      ? 'Hombre' 
      : (persona.sexo == Sexo.mujer ? 'Mujer' : 'Otro');

    return ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (context, _) {
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _mostrarSelectorAvatarBottomSheet,
                      child: Stack(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [AppColors.tarjeta, AppColors.acento],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.tarjeta.withValues(alpha: 0.3),
                                  blurRadius: 12,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Container(
                              width: 88,
                              height: 88,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.superficie,
                                border: Border.all(color: AppColors.fondo, width: 3),
                              ),
                              child: ClipOval(
                                child: persona.avatarUrl != null && persona.avatarUrl!.isNotEmpty
                                    ? Image.asset(
                                        persona.avatarUrl!,
                                        width: 88,
                                        height: 88,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Icon(
                                          Icons.person,
                                          size: 44,
                                          color: AppColors.texto,
                                        ),
                                      )
                                    : Icon(Icons.person, size: 44, color: AppColors.texto),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.tarjeta,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.camera_alt,
                                size: 16,
                                color: AppColors.negroTexto,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: _showEditNameDialog,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(persona.nombre, style: AppTextStyles.titulo),
                            const SizedBox(width: 8),
                            Icon(Icons.edit, size: 16, color: AppColors.acento),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: StatCard(etiqueta: 'Peso actual', valor: '${persona.pesoKg} kg'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(etiqueta: 'Altura', valor: '${persona.alturaCm} cm'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text('Métricas', style: AppTextStyles.subtitulo),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      etiqueta: '% grasa corporal',
                      valor: '${persona.porcentajeGrasa ?? '--'}%',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      etiqueta: 'Masa muscular',
                      valor: persona.masaMuscularKg != null 
                        ? '${persona.masaMuscularKg!.toStringAsFixed(1)} kg' 
                        : '-- kg',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      etiqueta: 'Sexo',
                      valor: textSex,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      etiqueta: 'Edad',
                      valor: '${persona.edad} años',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: StatCard(
                  etiqueta: 'Entrenamientos totales',
                  valor: '$_totalSesiones',
                ),
              ),
              const SizedBox(height: 24),

              // Gráfica de Historial de Tonelaje Total Levantado (kg por rutina)
              Text('HISTORIAL DE PESO LEVANTADO (TONELAJE)', style: AppTextStyles.subtitulo),
              const SizedBox(height: 12),

              Container(
                height: 230,
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 20, 20, 10),
                decoration: BoxDecoration(
                  color: AppColors.superficie,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.2)),
                ),
                child: _sesiones.isEmpty
                    ? Center(
                        child: Text(
                          'Sin registros de entrenamiento todavía',
                          style: TextStyle(color: AppColors.textoSecundario),
                        ),
                      )
                    : Builder(
                        builder: (context) {
                          final sesionesOrdenadas = List<SesionEntrenamiento>.from(_sesiones)
                            ..sort((a, b) => a.fecha.compareTo(b.fecha));

                          return LineChart(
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
                                    reservedSize: 42,
                                    getTitlesWidget: (val, meta) {
                                      return Text(
                                        '${val.toStringAsFixed(0)}kg',
                                        style: TextStyle(color: AppColors.textoSecundario, fontSize: 9),
                                      );
                                    },
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (val, meta) {
                                      final index = val.toInt();
                                      if (index >= 0 && index < sesionesOrdenadas.length) {
                                        final f = sesionesOrdenadas[index].fecha;
                                        return Padding(
                                          padding: const EdgeInsets.only(top: 6),
                                          child: Text(
                                            '${f.day}/${f.month}',
                                            style: TextStyle(color: AppColors.textoSecundario, fontSize: 9),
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
                                      if (idx >= 0 && idx < sesionesOrdenadas.length) {
                                        final s = sesionesOrdenadas[idx];
                                        final fStr = DateFormat('dd/MM/yyyy').format(s.fecha);
                                        final ton = CalculadoraEntrenamiento.tonelaje(s);
                                        return LineTooltipItem(
                                          'Total: ${ton.toStringAsFixed(0)} kg\n$fStr\n${s.nombre ?? "Rutina"}',
                                          TextStyle(
                                            color: AppColors.negroTexto,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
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
                                  spots: List.generate(sesionesOrdenadas.length, (i) {
                                    final ton = CalculadoraEntrenamiento.tonelaje(sesionesOrdenadas[i]);
                                    return FlSpot(i.toDouble(), ton);
                                  }),
                                  isCurved: false,
                                  color: AppColors.tarjeta,
                                  barWidth: 3,
                                  isStrokeCapRound: true,
                                  dotData: FlDotData(show: true),
                                  belowBarData: BarAreaData(
                                    show: true,
                                    color: AppColors.tarjeta.withValues(alpha: 0.15),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _showUpdateMeasuresBottomSheet,
                  child: const Text('ACTUALIZAR MIS MEDIDAS'),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: _exportDatabase,
                  icon: Icon(
                    Icons.save_alt, 
                    size: 16, 
                    color: AppColors.textoSecundario.withValues(alpha: 0.6)
                  ),
                  label: Text(
                    'Exportar copia de seguridad (DB)',
                    style: TextStyle(
                      color: AppColors.textoSecundario.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Marca de Creador / Footer Profesional
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.superficie.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.tarjeta.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.code_rounded,
                        size: 14,
                        color: AppColors.tarjeta,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'GymBro v1.0  •  Diseñado & Desarrollado por ',
                        style: TextStyle(
                          color: AppColors.textoSecundario,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        'Daniel',
                        style: TextStyle(
                          color: AppColors.tarjeta,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }
}
