import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Barra de navegación rápida bajo la cabecera con 4 botones cuadrados
/// (BorderRadius 14): activo con degradado azul-cian e inactivos en #1E222B.
class QuickNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const QuickNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  static const List<_QuickNavItemData> _items = [
    _QuickNavItemData(
      label: 'Asistente IA',
      icon: Icons.chat_bubble_outline_rounded,
    ),
    _QuickNavItemData(
      label: 'Mis Asignaturas',
      icon: Icons.grid_view_rounded,
    ),
    _QuickNavItemData(
      label: 'Tareas y Apuntes',
      icon: Icons.notifications_none_rounded,
    ),
    _QuickNavItemData(
      label: 'Aula Web',
      icon: Icons.link_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: List.generate(_items.length, (index) {
          final item = _items[index];
          final isSelected = index == selectedIndex;

          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                left: index == 0 ? 0 : 5,
                right: index == _items.length - 1 ? 0 : 5,
              ),
              child: _QuickNavSquareButton(
                label: item.label,
                icon: item.icon,
                isSelected: isSelected,
                onTap: () => onDestinationSelected(index),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _QuickNavItemData {
  final String label;
  final IconData icon;

  const _QuickNavItemData({
    required this.label,
    required this.icon,
  });
}

class _QuickNavSquareButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _QuickNavSquareButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppColors.navButtonRadius),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: 68,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              gradient: isSelected ? AppColors.primaryGradient : null,
              color: isSelected ? null : AppColors.cardSurface,
              borderRadius: BorderRadius.circular(AppColors.navButtonRadius),
              border: Border.all(
                color: isSelected
                    ? AppColors.primaryCyan.withValues(alpha: 0.55)
                    : AppColors.cardBorder,
                width: 1,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.primaryIndigo.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: AppColors.textPrimary,
                  size: 23,
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isSelected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
