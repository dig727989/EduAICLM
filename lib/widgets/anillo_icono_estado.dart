import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Icono circular rodeado de un anillo verde neón (#3EE08F) para elementos
/// pendientes/activos o gris (#555D6E) para tareas ya entregadas.
class AnilloIconoEstado extends StatelessWidget {
  final IconData icono;
  final bool activoOPendiente;
  final double size;

  const AnilloIconoEstado({
    super.key,
    required this.icono,
    required this.activoOPendiente,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final ringColor =
        activoOPendiente ? AppColors.neonMint : AppColors.deliveredRing;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.sunkenSurface,
              border: Border.all(
                color: ringColor,
                width: 2.0,
              ),
              boxShadow: activoOPendiente
                  ? [
                      BoxShadow(
                        color: AppColors.neonMint.withValues(alpha: 0.22),
                        blurRadius: 8,
                        spreadRadius: 0.5,
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: Icon(
                icono,
                size: size * 0.45,
                color: activoOPendiente
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ),
          if (activoOPendiente)
            Positioned(
              top: 1,
              right: 1,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: AppColors.neonMint,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.scaffoldBackground,
                    width: 1.5,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
