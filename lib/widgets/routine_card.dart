import 'package:flutter/material.dart';
import '../models/rutina.dart';
import '../theme/app_theme.dart';

/// Tarjeta de rutina prediseñada o personalizada, usada en Home ("DÍA PIERNA", "FULL BODY"...).
class RoutineCard extends StatelessWidget {
  final Rutina rutina;
  final VoidCallback? onTap;
  final VoidCallback? onStart;

  const RoutineCard({
    super.key,
    required this.rutina,
    this.onTap,
    this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Icono circular con gradiente sutil
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.tarjeta.withValues(alpha: 0.25),
                    AppColors.tarjeta.withValues(alpha: 0.08),
                  ],
                ),
                border: Border.all(color: AppColors.tarjeta.withValues(alpha: 0.4)),
              ),
              child: Icon(
                Icons.fitness_center,
                color: AppColors.tarjeta,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rutina.nombre,
                    style: TextStyle(
                      color: AppColors.texto,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${rutina.ejerciciosConfigurados.length} ejercicios',
                    style: TextStyle(
                      color: AppColors.textoSecundario,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (onStart != null)
              // Botón play con efecto glow
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.tarjeta.withValues(alpha: 0.4),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: IconButton(
                  icon: Icon(Icons.play_circle_fill, color: AppColors.tarjeta, size: 34),
                  onPressed: onStart,
                ),
              )
            else
              Icon(Icons.chevron_right, color: AppColors.textoSecundario),
          ],
        ),
      ),
    );
  }
}
