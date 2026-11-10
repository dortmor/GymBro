import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Tarjeta pequeña de estadística, usada en Perfil
/// ("PESO ACTUAL", "ALTURA", "Entrenamientos totales"...).
class StatCard extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final Widget? grafico;

  const StatCard({super.key, required this.etiqueta, required this.valor, this.grafico});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.tarjeta,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.tarjeta.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Barra lateral decorativa
          Container(
            width: 3,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.tarjetaOscura,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etiqueta.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.negroTexto.withValues(alpha: 0.7),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  valor,
                  style: AppTextStyles.tarjetaTitulo.copyWith(fontSize: 17),
                ),
                if (grafico != null) ...[
                  const SizedBox(height: 8),
                  SizedBox(height: 28, child: grafico),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
