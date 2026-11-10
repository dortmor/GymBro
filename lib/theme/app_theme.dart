import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeMode {
  verde,   // Verde GymBro (Predeterminado)
  azul,    // Azul Neón
  naranja, // Naranja Fuego
  purpura, // Púrpura Cyber
  rojo,    // Rojo Sangre
  dorado,  // Dorado Élite
  cyan,    // Cyan Hielo
}

class ThemeManager extends ChangeNotifier {
  static final ThemeManager instance = ThemeManager._();
  ThemeManager._();

  AppThemeMode _currentTheme = AppThemeMode.verde;

  AppThemeMode get currentTheme => _currentTheme;

  Color get fondo {
    switch (_currentTheme) {
      case AppThemeMode.verde:
        return const Color(0xFF2B2E2C);
      case AppThemeMode.azul:
        return const Color(0xFF151D24);
      case AppThemeMode.naranja:
        return const Color(0xFF261D1A);
      case AppThemeMode.purpura:
        return const Color(0xFF201B26);
      case AppThemeMode.rojo:
        return const Color(0xFF1F1517);
      case AppThemeMode.dorado:
        return const Color(0xFF1C1A15);
      case AppThemeMode.cyan:
        return const Color(0xFF131D20);
    }
  }

  Color get superficie {
    switch (_currentTheme) {
      case AppThemeMode.verde:
        return const Color(0xFF3A3F3B);
      case AppThemeMode.azul:
        return const Color(0xFF1E2936);
      case AppThemeMode.naranja:
        return const Color(0xFF362824);
      case AppThemeMode.purpura:
        return const Color(0xFF2E2637);
      case AppThemeMode.rojo:
        return const Color(0xFF2D1E22);
      case AppThemeMode.dorado:
        return const Color(0xFF2A2720);
      case AppThemeMode.cyan:
        return const Color(0xFF1B2A2E);
    }
  }

  Color get tarjeta {
    switch (_currentTheme) {
      case AppThemeMode.verde:
        return const Color(0xFFA9B5A0);
      case AppThemeMode.azul:
        return const Color(0xFF42A5F5);
      case AppThemeMode.naranja:
        return const Color(0xFFFF9800);
      case AppThemeMode.purpura:
        return const Color(0xFFAB47BC);
      case AppThemeMode.rojo:
        return const Color(0xFFE53935);
      case AppThemeMode.dorado:
        return const Color(0xFFFFD54F);
      case AppThemeMode.cyan:
        return const Color(0xFF26C6DA);
    }
  }

  Color get tarjetaOscura {
    switch (_currentTheme) {
      case AppThemeMode.verde:
        return const Color(0xFF6E7A66);
      case AppThemeMode.azul:
        return const Color(0xFF1976D2);
      case AppThemeMode.naranja:
        return const Color(0xFFE65100);
      case AppThemeMode.purpura:
        return const Color(0xFF7B1FA2);
      case AppThemeMode.rojo:
        return const Color(0xFFB71C1C);
      case AppThemeMode.dorado:
        return const Color(0xFFF9A825);
      case AppThemeMode.cyan:
        return const Color(0xFF00838F);
    }
  }

  Color get acento {
    switch (_currentTheme) {
      case AppThemeMode.verde:
        return const Color(0xFFD7E0CE);
      case AppThemeMode.azul:
        return const Color(0xFF90CAF9);
      case AppThemeMode.naranja:
        return const Color(0xFFFFCC80);
      case AppThemeMode.purpura:
        return const Color(0xFFE1BEE7);
      case AppThemeMode.rojo:
        return const Color(0xFFEF9A9A);
      case AppThemeMode.dorado:
        return const Color(0xFFFFF9C4);
      case AppThemeMode.cyan:
        return const Color(0xFFB2EBF2);
    }
  }

  Color get texto => const Color(0xFFEFF2EA);
  Color get textoSecundario => const Color(0xFFB9C2B2);
  Color get negroTexto => const Color(0xFF1E211F);

  Future<void> cargarTemaPersistido() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final idx = prefs.getInt('app_theme_mode') ?? 0;
      if (idx >= 0 && idx < AppThemeMode.values.length) {
        _currentTheme = AppThemeMode.values[idx];
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error al cargar tema: $e');
    }
  }

  Future<void> cambiarTema(AppThemeMode modo) async {
    _currentTheme = modo;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('app_theme_mode', modo.index);
    } catch (e) {
      debugPrint('Error al guardar tema: $e');
    }
  }
}

/// Paleta inspirada en el boceto con soporte dinámico de temas.
class AppColors {
  static Color get fondo => ThemeManager.instance.fondo;
  static Color get superficie => ThemeManager.instance.superficie;
  static Color get tarjeta => ThemeManager.instance.tarjeta;
  static Color get tarjetaOscura => ThemeManager.instance.tarjetaOscura;
  static Color get acento => ThemeManager.instance.acento;
  static Color get texto => ThemeManager.instance.texto;
  static Color get textoSecundario => ThemeManager.instance.textoSecundario;
  static Color get negroTexto => ThemeManager.instance.negroTexto;
}

ThemeData buildAppTheme() {
  final base = ThemeData.dark();
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.fondo,
    primaryColor: AppColors.tarjeta,
    colorScheme: base.colorScheme.copyWith(
      primary: AppColors.tarjeta,
      surface: AppColors.superficie,
      onPrimary: AppColors.negroTexto,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.texto,
      displayColor: AppColors.texto,
      fontFamily: 'Roboto',
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.fondo,
      elevation: 0,
      foregroundColor: AppColors.texto,
      titleTextStyle: TextStyle(
        color: AppColors.texto,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.5,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.tarjeta,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      margin: EdgeInsets.zero,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.tarjeta,
        foregroundColor: AppColors.negroTexto,
        padding: const EdgeInsets.symmetric(vertical: 16),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 4,
        shadowColor: AppColors.tarjeta.withValues(alpha: 0.4),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.tarjeta,
        side: BorderSide(color: AppColors.tarjeta.withValues(alpha: 0.6), width: 1.5),
        padding: const EdgeInsets.symmetric(vertical: 16),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.tarjeta,
        foregroundColor: AppColors.negroTexto,
        padding: const EdgeInsets.symmetric(vertical: 16),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.superficie,
      selectedItemColor: AppColors.tarjeta,
      unselectedItemColor: AppColors.textoSecundario,
      type: BottomNavigationBarType.fixed,
      showUnselectedLabels: true,
      selectedIconTheme: IconThemeData(size: 26, color: AppColors.acento),
      unselectedIconTheme: IconThemeData(size: 22, color: AppColors.textoSecundario),
      selectedLabelStyle: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: AppColors.acento),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 11),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.superficie,
      hintStyle: TextStyle(color: AppColors.textoSecundario),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    dividerTheme: DividerThemeData(
      color: AppColors.tarjeta.withValues(alpha: 0.15),
      thickness: 1,
    ),
  );
}

class AppTextStyles {
  static TextStyle get titulo => TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w900,
    color: AppColors.texto,
    letterSpacing: 0.3,
  );
  static TextStyle get subtitulo => TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textoSecundario,
    letterSpacing: 0.2,
  );
  static TextStyle get tarjetaTitulo => TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w800,
    color: AppColors.negroTexto,
  );
}
