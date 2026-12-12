import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Banner superior con degradado azul-cian mostrando resumen de entregas
/// pendientes y botón de acción principal "Sincronizar" en verde neón (#3EE08F).
class ResumenEntregasBanner extends StatelessWidget {
  final int entregasPendientes;
  final String subtitulo;
  final String ultimaSincronizacion;
  final bool sincronizando;
  final VoidCallback onSincronizar;

  const ResumenEntregasBanner({
    super.key,
    required this.entregasPendientes,
    required this.subtitulo,
    required this.ultimaSincronizacion,
    required this.sincronizando,
    required this.onSincronizar,
  });

  @override
  Widget build(BuildContext context) {
    final tituloTexto = entregasPendientes == 0
        ? '¡Todo al día! Sin entregas pendientes'
        : '$entregasPendientes ${entregasPendientes == 1 ? 'entrega pendiente' : 'entregas pendientes'}';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryIndigo.withValues(alpha: 0.32),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.sunkenSurface.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(AppColors.pillRadius),
                  ),
                  child: Text(
                    'EDUCAMOSCLM · $ultimaSincronizacion'.toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tituloTexto,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitulo,
                  style: TextStyle(
                    color: AppColors.textPrimary.withValues(alpha: 0.85),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            onPressed: sincronizando ? null : onSincronizar,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.neonMint,
              foregroundColor: AppColors.onNeonMint,
              disabledBackgroundColor: AppColors.neonMint.withValues(alpha: 0.75),
              disabledForegroundColor: AppColors.onNeonMint,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppColors.pillRadius),
              ),
              elevation: 0,
            ),
            icon: sincronizando
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.onNeonMint,
                    ),
                  )
                : const Icon(Icons.sync_rounded, size: 17),
            label: Text(
              sincronizando ? 'Sync...' : 'Sincronizar',
              style: const TextStyle(
                color: AppColors.onNeonMint,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
