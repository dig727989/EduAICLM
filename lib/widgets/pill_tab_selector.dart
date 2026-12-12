import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Selector de dos pestañas píldora (BorderRadius 24):
/// - Activa: degradado azul-cian + línea inferior verde neón (#3EE08F).
/// - Inactiva: fondo negro hundido (#0D0F12).
class PillTabSelector extends StatelessWidget {
  final int selectedIndex;
  final String firstLabel;
  final String secondLabel;
  final int? firstCount;
  final int? secondCount;
  final ValueChanged<int> onTabChanged;

  const PillTabSelector({
    super.key,
    required this.selectedIndex,
    required this.firstLabel,
    required this.secondLabel,
    this.firstCount,
    this.secondCount,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _PillTabButton(
            label: firstCount != null ? '$firstLabel ($firstCount)' : firstLabel,
            isSelected: selectedIndex == 0,
            onTap: () => onTabChanged(0),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _PillTabButton(
            label:
                secondCount != null ? '$secondLabel ($secondCount)' : secondLabel,
            isSelected: selectedIndex == 1,
            onTap: () => onTabChanged(1),
          ),
        ),
      ],
    );
  }
}

class _PillTabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _PillTabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 40,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              gradient: isSelected ? AppColors.primaryGradient : null,
              color: isSelected ? null : AppColors.sunkenSurface,
              borderRadius: BorderRadius.circular(AppColors.pillRadius),
              border: isSelected
                  ? null
                  : Border.all(
                      color: AppColors.cardBorder.withValues(alpha: 0.7),
                      width: 1,
                    ),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isSelected
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 5),
          // Línea inferior verde neón (#3EE08F) en la pestaña activa
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 2.5,
            width: isSelected ? 46 : 0,
            decoration: BoxDecoration(
              color: AppColors.neonMint,
              borderRadius: BorderRadius.circular(2),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.neonMint.withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ]
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
