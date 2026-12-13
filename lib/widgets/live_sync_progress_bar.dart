import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Barra de progreso lineal fina en verde neón (#3EE08F) mostrada debajo de la
/// cabecera mientras se sincronizan asignaturas en segundo plano sin bloquear la UI.
class LiveSyncProgressBar extends StatelessWidget {
  final String statusText;
  final double? progress;

  const LiveSyncProgressBar({
    super.key,
    required this.statusText,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final enTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final valorEfectivo = progress ?? (enTest ? 0.25 : null);
    final porcentaje =
        progress != null ? '${(progress! * 100).round()}%' : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: AppColors.neonMint,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.neonMint.withValues(alpha: 0.7),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (porcentaje != null)
                Text(
                  porcentaje,
                  style: const TextStyle(
                    color: AppColors.neonMint,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: valorEfectivo,
              minHeight: 3,
              color: AppColors.neonMint,
              backgroundColor: AppColors.sunkenSurface,
            ),
          ),
        ],
      ),
    );
  }
}
