import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/mock_data.dart';
import '../../models/ejercicio.dart';
import '../../services/ejercicio_service.dart';
import '../../services/global_data_event.dart';
import '../../theme/app_theme.dart';

/// Modal para crear un ejercicio propio con lo esencial (Nombre y Músculos con check)
/// y generar el fragmento de código Dart limpio para 'mock_data.dart'.
class CrearEjercicioModal extends StatefulWidget {
  const CrearEjercicioModal({super.key});

  /// Muestra el modal inferior y retorna el [Ejercicio] creado o null si se canceló.
  static Future<Ejercicio?> mostrar(BuildContext context) async {
    return showModalBottomSheet<Ejercicio>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const CrearEjercicioModal(),
    );
  }

  @override
  State<CrearEjercicioModal> createState() => _CrearEjercicioModalState();
}

class _CrearEjercicioModalState extends State<CrearEjercicioModal> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _ejercicioService = EjercicioService();

  final Set<String> _musculosSeleccionados = {};
  Equipamiento _equipamiento = Equipamiento.maquina;
  TipoMovimiento _tipoMovimiento = TipoMovimiento.bilateral;
  bool _esPesoDoble = false;
  bool _guardando = false;

  static const List<String> _gruposMusculares = [
    'Pecho',
    'Espalda',
    'Cuadriceps',
    'Femoral',
    'Gemelos',
    'Gluteos',
    'Biceps',
    'Triceps',
    'Hombros',
    'Antebrazos',
    'Abdomen',
    'Aductores',
  ];

  static const List<Equipamiento> _opcionesEquipamiento = [
    Equipamiento.maquina,
    Equipamiento.polea,
    Equipamiento.mancuerna,
    Equipamiento.barra,
    Equipamiento.corporal,
  ];

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
  }

  Future<void> _guardarYGenerarCodigo() async {
    if (!_formKey.currentState!.validate()) return;

    if (_musculosSeleccionados.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, marca al menos un músculo implicado.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    setState(() => _guardando = true);

    try {
      // 1. Calcular el siguiente ID secuencial basado en los existentes (e1, e2, ... e50 -> e51)
      final todos = await _ejercicioService.obtenerTodos();
      int maxNum = 0;
      for (final e in todos) {
        if (e.id.startsWith('e')) {
          final n = int.tryParse(e.id.substring(1));
          if (n != null && n > maxNum) {
            maxNum = n;
          }
        }
      }
      for (final e in MockData.ejercicios) {
        if (e.id.startsWith('e')) {
          final n = int.tryParse(e.id.substring(1));
          if (n != null && n > maxNum) {
            maxNum = n;
          }
        }
      }
      final nuevoId = 'e${maxNum + 1}';

      // 2. Crear instancia del ejercicio con lo esencial y campos técnicos por defecto
      final nuevoEjercicio = Ejercicio(
        id: nuevoId,
        nombre: _nombreController.text.trim(),
        descripcion: '',
        romCm: 0,
        tipoMovimiento: _tipoMovimiento,
        equipamiento: _equipamiento,
        musculosImplicados: _musculosSeleccionados.toList(),
        esPesoDoble: _esPesoDoble,
      );

      // 3. Registrar en base de datos SQLite y memoria
      await _ejercicioService.crear(nuevoEjercicio);
      if (!MockData.ejercicios.any((e) => e.id == nuevoEjercicio.id)) {
        MockData.ejercicios.add(nuevoEjercicio);
      }
      GlobalDataEvent.instance.notifyDataChanged();

      // 4. Formatear el fragmento Dart limpio para 'mock_data.dart'
      final musculosDart = nuevoEjercicio.musculosImplicados
          .map((m) => "'$m'")
          .join(', ');

      final codigoDart = '''    Ejercicio(
      id: '${nuevoEjercicio.id}',
      equipamiento: Equipamiento.${nuevoEjercicio.equipamiento.valorApi},
      nombre: '${nuevoEjercicio.nombre.replaceAll("'", "\\'")}',
      descripcion: '',
      romCm: 0,
      tipoMovimiento: TipoMovimiento.${nuevoEjercicio.tipoMovimiento.valorApi},
      musculosImplicados: [$musculosDart],${nuevoEjercicio.esPesoDoble ? "\n      es_peso_doble: true," : ""}
    ),''';

      if (!mounted) return;
      Navigator.pop(context, nuevoEjercicio);

      // 5. Mostrar modal emergente con el código Dart listo para copiar/compartir
      _mostrarModalCodigoGenerado(context, nuevoEjercicio, codigoDart);
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al guardar el ejercicio: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  static void _mostrarModalCodigoGenerado(
    BuildContext context,
    Ejercicio ejercicio,
    String codigoDart,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.superficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.greenAccent, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '¡Ejercicio Registrado!',
                style: TextStyle(
                  color: AppColors.texto,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'El ejercicio "${ejercicio.nombre}" ya está activo en tu app para entrenar y registrar series.',
                style: TextStyle(color: AppColors.texto, fontSize: 13),
              ),
              const SizedBox(height: 12),
              Text(
                'Para incluirlo en el código fuente (lib/data/mock_data.dart) y completar la foto o descripción más adelante, usa este código:',
                style: TextStyle(color: AppColors.textoSecundario, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.fondo,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.3)),
                ),
                child: SelectableText(
                  codigoDart,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: Colors.greenAccent,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            icon: Icon(Icons.share, size: 18, color: AppColors.tarjeta),
            label: Text('COMPARTIR', style: TextStyle(color: AppColors.tarjeta)),
            onPressed: () {
              Share.share(
                codigoDart,
                subject: 'GymBro - Ejercicio ${ejercicio.nombre}',
              );
            },
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.tarjeta,
              foregroundColor: AppColors.negroTexto,
            ),
            icon: Icon(Icons.copy, size: 18, color: AppColors.negroTexto),
            label: const Text('COPIAR CÓDIGO', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: codigoDart));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Código Dart copiado al portapapeles'),
                  backgroundColor: AppColors.superficie,
                  duration: const Duration(seconds: 2),
                ),
              );
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInsets = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInsets),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Encabezado
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.tarjeta.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.fitness_center, color: AppColors.tarjeta, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'CREAR EJERCICIO PROPIO',
                      style: AppTextStyles.titulo.copyWith(fontSize: 16),
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.close, color: AppColors.textoSecundario),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Divider(color: AppColors.tarjeta, height: 20),

            // Formulario scrolleable
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Campo Nombre
                    Text(
                      'NOMBRE DEL EJERCICIO *',
                      style: TextStyle(
                        color: AppColors.textoSecundario,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _nombreController,
                      style: TextStyle(color: AppColors.texto),
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Ej: Press declinado con mancuernas',
                        hintStyle: TextStyle(color: AppColors.textoSecundario),
                        filled: true,
                        fillColor: AppColors.fondo,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Introduce un nombre para el ejercicio';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),

                    // Músculos implicados con CHECKS
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'MÚSCULOS IMPLICADOS (MARCA CON CHECK) *',
                          style: TextStyle(
                            color: AppColors.textoSecundario,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (_musculosSeleccionados.isNotEmpty)
                          Text(
                            '${_musculosSeleccionados.length} seleccionados',
                            style: TextStyle(
                              color: AppColors.acento,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _gruposMusculares.map((musculo) {
                        final seleccionado = _musculosSeleccionados.contains(musculo);
                        return InkWell(
                          onTap: () {
                            setState(() {
                              if (seleccionado) {
                                _musculosSeleccionados.remove(musculo);
                              } else {
                                _musculosSeleccionados.add(musculo);
                              }
                            });
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: seleccionado ? AppColors.tarjeta : AppColors.fondo,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: seleccionado
                                    ? AppColors.tarjeta
                                    : AppColors.tarjeta.withValues(alpha: 0.25),
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  seleccionado ? Icons.check_circle : Icons.circle_outlined,
                                  size: 16,
                                  color: seleccionado
                                      ? AppColors.negroTexto
                                      : AppColors.textoSecundario,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  musculo,
                                  style: TextStyle(
                                    color: seleccionado ? AppColors.negroTexto : AppColors.texto,
                                    fontWeight: seleccionado ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),

                    // Equipamiento
                    Text(
                      'EQUIPAMIENTO',
                      style: TextStyle(
                        color: AppColors.textoSecundario,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _opcionesEquipamiento.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, i) {
                          final eq = _opcionesEquipamiento[i];
                          final sel = _equipamiento == eq;
                          return ChoiceChip(
                            label: Text(eq.etiqueta, style: const TextStyle(fontSize: 11)),
                            selected: sel,
                            onSelected: (_) {
                              setState(() {
                                _equipamiento = eq;
                                if (eq == Equipamiento.mancuerna) {
                                  _esPesoDoble = true;
                                }
                              });
                            },
                            selectedColor: AppColors.tarjeta,
                            backgroundColor: AppColors.fondo,
                            labelStyle: TextStyle(
                              color: sel ? AppColors.negroTexto : AppColors.texto,
                              fontWeight: FontWeight.bold,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Tipo de Movimiento
                    Text(
                      'TIPO DE MOVIMIENTO',
                      style: TextStyle(
                        color: AppColors.textoSecundario,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Bilateral (ambos lados a la vez)', style: TextStyle(fontSize: 11)),
                          selected: _tipoMovimiento == TipoMovimiento.bilateral,
                          onSelected: (_) => setState(() => _tipoMovimiento = TipoMovimiento.bilateral),
                          selectedColor: AppColors.tarjeta,
                          backgroundColor: AppColors.fondo,
                          labelStyle: TextStyle(
                            color: _tipoMovimiento == TipoMovimiento.bilateral
                                ? AppColors.negroTexto
                                : AppColors.texto,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Unilateral', style: TextStyle(fontSize: 11)),
                          selected: _tipoMovimiento == TipoMovimiento.unilateral,
                          onSelected: (_) => setState(() {
                            _tipoMovimiento = TipoMovimiento.unilateral;
                            _esPesoDoble = true;
                          }),
                          selectedColor: AppColors.tarjeta,
                          backgroundColor: AppColors.fondo,
                          labelStyle: TextStyle(
                            color: _tipoMovimiento == TipoMovimiento.unilateral
                                ? AppColors.negroTexto
                                : AppColors.texto,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Checkbox Peso Doble
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _esPesoDoble,
                      onChanged: (val) => setState(() => _esPesoDoble = val ?? false),
                      title: Text(
                        'Peso por extremidad (duplica para tonelaje)',
                        style: TextStyle(color: AppColors.texto, fontSize: 12),
                      ),
                      subtitle: Text(
                        'Actívalo si el peso introducido es por mano/pierna (ej. mancuernas)',
                        style: TextStyle(color: AppColors.textoSecundario, fontSize: 11),
                      ),
                      activeColor: AppColors.tarjeta,
                      checkColor: AppColors.negroTexto,
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Botón de Guardado
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.tarjeta,
                  foregroundColor: AppColors.negroTexto,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: _guardando
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.negroTexto,
                        ),
                      )
                    : Icon(Icons.save_rounded, color: AppColors.negroTexto),
                label: Text(
                  _guardando ? 'GUARDANDO...' : 'GUARDAR Y GENERAR CÓDIGO',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                ),
                onPressed: _guardando ? null : _guardarYGenerarCodigo,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

