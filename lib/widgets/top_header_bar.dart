import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Cabecera superior con avatar circular azul-cian, buscador píldora #0D0F12
/// e indicador de sesión activa con punto verde neón (#3EE08F).
class TopHeaderBar extends StatefulWidget {
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback? onAvatarTap;

  const TopHeaderBar({
    super.key,
    required this.searchQuery,
    required this.onSearchChanged,
    this.onAvatarTap,
  });

  @override
  State<TopHeaderBar> createState() => _TopHeaderBarState();
}

class _TopHeaderBarState extends State<TopHeaderBar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.searchQuery);
  }

  @override
  void didUpdateWidget(covariant TopHeaderBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.searchQuery,
        selection: TextSelection.collapsed(offset: widget.searchQuery.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          // Avatar circular con degradado azul-cian
          GestureDetector(
            onTap: widget.onAvatarTap,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.primaryGradient,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryCyan.withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Center(
                child: Icon(
                  Icons.person_rounded,
                  color: AppColors.sunkenSurface,
                  size: 24,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Barra de búsqueda tipo píldora en #0D0F12
          Expanded(
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.sunkenSurface,
                borderRadius: BorderRadius.circular(AppColors.pillRadius),
                border: Border.all(
                  color: AppColors.cardBorder.withValues(alpha: 0.75),
                  width: 1,
                ),
              ),
              child: TextField(
                controller: _controller,
                onChanged: widget.onSearchChanged,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13.5,
                ),
                decoration: InputDecoration(
                  hintText: 'Buscar asignatura, tarea o apunte...',
                  hintStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.textSecondary,
                    size: 19,
                  ),
                  suffixIcon: widget.searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _controller.clear();
                            widget.onSearchChanged('');
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textSecondary,
                            size: 17,
                          ),
                          splashRadius: 16,
                        )
                      : null,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Indicador de estado de sesión con punto verde neón (#3EE08F)
          Tooltip(
            message: 'Sesión EducamosCLM activa',
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: BorderRadius.circular(AppColors.pillRadius),
                border: Border.all(color: AppColors.cardBorder, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: AppColors.neonMint,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.neonMint.withValues(alpha: 0.65),
                          blurRadius: 7,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'CLM',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
