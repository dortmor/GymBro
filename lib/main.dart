import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'data/db_seeder.dart';
import 'screens/ejercicios/ejercicio_selection_screen.dart';
import 'screens/entrenamiento/ejecutar_entrenamiento_screen.dart';
import 'screens/historial/historial_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/perfil/perfil_screen.dart';
import 'services/entrenamiento_manager.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_ES', null);
  await ThemeManager.instance.cargarTemaPersistido();

  try {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    } else if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  } catch (e) {
    debugPrint('Nota: usando databaseFactory de respaldo para la plataforma actual: $e');
  }

  await DbSeeder.seedIfEmpty();
  runApp(const GymBroApp());
}

class GymBroApp extends StatelessWidget {
  const GymBroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'GymBro',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: const RootNavigation(),
        );
      },
    );
  }
}

/// Contenedor de las 4 pestañas del wireframe: Inicio, Ejercicios,
/// Historial y Perfil.
class RootNavigation extends StatefulWidget {
  const RootNavigation({super.key});

  @override
  State<RootNavigation> createState() => _RootNavigationState();
}

class _RootNavigationState extends State<RootNavigation> {
  int _index = 0;

  final GlobalKey<HomeScreenState> _homeKey = GlobalKey<HomeScreenState>();
  final GlobalKey<HistorialScreenState> _historialKey = GlobalKey<HistorialScreenState>();
  final GlobalKey<PerfilScreenState> _perfilKey = GlobalKey<PerfilScreenState>();

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    EntrenamientoManager.instance.cargarEstadoPersistido();
    _screens = [
      HomeScreen(key: _homeKey),
      const EjercicioSelectionScreen(),
      HistorialScreen(key: _historialKey),
      PerfilScreen(key: _perfilKey),
    ];
  }

  void _onTabTapped(int index) {
    if (_index == index) return;
    setState(() {
      _index = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (context, _) {
        return Scaffold(
          body: IndexedStack(index: _index, children: _screens),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Barra de Entrenamiento en Segundo Plano
              ListenableBuilder(
                listenable: EntrenamientoManager.instance,
                builder: (context, _) {
                  final mgr = EntrenamientoManager.instance;
                  if (!mgr.estaEnEjecucion || !mgr.estaEnSegundoPlano || mgr.rutinaActiva == null) {
                    return const SizedBox.shrink();
                  }
                  return InkWell(
                    onTap: () {
                      mgr.restaurar();
                      Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EjecutarEntrenamientoScreen(rutina: mgr.rutinaActiva!),
                        ),
                      ).then((_) {
                        if (mounted) setState(() {});
                      });
                    },
                    child: Container(
                      margin: EdgeInsets.fromLTRB(12, 4, 12, 8),
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.tarjeta,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: Offset(0, -2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.negroTexto,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.play_arrow,
                              color: AppColors.tarjeta,
                              size: 18,
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'ENTRENAMIENTO EN CURSO',
                                  style: TextStyle(
                                    color: AppColors.negroTexto,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 10,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                Text(
                                  mgr.rutinaActiva!.nombre,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.negroTexto,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.negroTexto,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.timer_outlined, size: 14, color: AppColors.tarjeta),
                                const SizedBox(width: 4),
                                Text(
                                  mgr.formatearTiempo(mgr.segundosTranscurridos),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            Icons.open_in_full,
                            color: AppColors.negroTexto,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              // Navegación Inferior Principal
              Container(
                decoration: BoxDecoration(
                  color: AppColors.superficie,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: BottomNavigationBar(
                  currentIndex: _index,
                  onTap: _onTabTapped,
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  selectedItemColor: AppColors.acento,
                  unselectedItemColor: AppColors.textoSecundario.withValues(alpha: 0.6),
                  selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                  unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 11),
                  type: BottomNavigationBarType.fixed,
                  showUnselectedLabels: true,
                  items: [
                    BottomNavigationBarItem(
                      icon: _buildNavItemIcon(Icons.home, 0),
                      label: 'Inicio',
                    ),
                    BottomNavigationBarItem(
                      icon: _buildNavItemIcon(Icons.fitness_center, 1),
                      label: 'Ejercicios',
                    ),
                    BottomNavigationBarItem(
                      icon: _buildNavItemIcon(Icons.calendar_today, 2),
                      label: 'Historial',
                    ),
                    BottomNavigationBarItem(
                      icon: _buildNavItemIcon(Icons.person, 3),
                      label: 'Perfil',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNavItemIcon(IconData iconData, int index) {
    final isSelected = _index == index;
    return Icon(
      iconData,
      color: isSelected ? AppColors.acento : AppColors.textoSecundario.withValues(alpha: 0.6),
      size: isSelected ? 24 : 22,
    );
  }
}
