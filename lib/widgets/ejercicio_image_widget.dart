import 'package:flutter/material.dart';
import '../models/ejercicio.dart';
import '../theme/app_theme.dart';

/// Widget responsivo y ajustado para visualizar la imagen de un ejercicio.
/// Previene cualquier distorsión o estiramiento desproporcionado usando BoxFit.cover.
class EjercicioImageWidget extends StatelessWidget {
  final Ejercicio ejercicio;
  final double? width;
  final double? height;
  final double aspectRatio;
  final BorderRadius borderRadius;
  final String? badgeText;

  const EjercicioImageWidget({
    super.key,
    required this.ejercicio,
    this.width,
    this.height,
    this.aspectRatio = 1.0,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.badgeText,
  });

  @override
  Widget build(BuildContext context) {
    final imagePath = ejercicio.assetPath;
    final isNetwork = imagePath.startsWith('http://') || imagePath.startsWith('https://');

    Widget imageContent;

    if (isNetwork) {
      imageContent = Image.network(
        imagePath,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    } else {
      imageContent = Image.asset(
        imagePath,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    }

    final mainWidget = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.fondo,
        borderRadius: borderRadius,
        border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.3)),
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: height != null
            ? imageContent
            : AspectRatio(
                aspectRatio: aspectRatio,
                child: imageContent,
              ),
      ),
    );

    if (badgeText == null) return mainWidget;

    return Stack(
      children: [
        mainWidget,
        Positioned(
          top: 4,
          left: 4,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.negroTexto.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              badgeText!,
              style: TextStyle(
                color: AppColors.acento,
                fontWeight: FontWeight.bold,
                fontSize: 10,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: AppColors.fondo,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.fitness_center,
              color: AppColors.tarjeta,
              size: 32,
            ),
            SizedBox(height: 6),
            Text(
              ejercicio.nombre,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textoSecundario,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
