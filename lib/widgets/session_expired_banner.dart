import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Banner discreto mostrado debajo de la cabecera cuando la sesión ha caducado:
/// fondo #1E222B, borde ámbar (#F59E0B) y botón píldora verde neón (#3EE08F)
/// llamado "Reconectar" que lleva directo a la pestaña "Aula Web".
class SessionExpiredBanner extends StatelessWidget {
  final VoidCallback onReconectar;

  const SessionExpiredBanner({
    super.key,
    required this.onReconectar,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          border: Border.all(
            color: AppColors.amberWarning.withValues(alpha: 0.85),
            width: 1.1,
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.amberWarning,
              size: 20,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Tu sesión en el Aula Virtual ha caducado.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 32,
              child: ElevatedButton(
                onPressed: onReconectar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.neonMint,
                  foregroundColor: AppColors.onNeonMint,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppColors.pillRadius),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Reconectar',
                  style: TextStyle(
                    color: AppColors.onNeonMint,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
