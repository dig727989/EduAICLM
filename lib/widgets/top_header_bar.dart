import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Cabecera superior con avatar circular azul-cian, buscador píldora #0D0F12
/// e indicador dinámico de sesión ("Conectado" con punto verde neón #3EE08F
/// cuando SessionService ha capturado MoodleSession + sesskey).
class TopHeaderBar extends StatefulWidget {
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final bool isSessionConnected;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onSessionTap;

  const TopHeaderBar({
    super.key,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.isSessionConnected,
    this.onAvatarTap,
    this.onSessionTap,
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
    final conectado = widget.isSessionConnected;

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
          const SizedBox(width: 10),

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
                  hintText: 'Buscar asignatura, tarea...',
                  hintStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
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
          const SizedBox(width: 8),

          // Indicador de estado de sesión con punto verde neón (#3EE08F) cuando está conectado
          Tooltip(
            message: conectado
                ? 'Sesión EducamosCLM conectada'
                : 'Pulsa para iniciar sesión en Aula Web',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onSessionTap,
                borderRadius: BorderRadius.circular(AppColors.pillRadius),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(AppColors.pillRadius),
                    border: Border.all(
                      color: conectado
                          ? AppColors.neonMint.withValues(alpha: 0.55)
                          : AppColors.cardBorder,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8.5,
                        height: 8.5,
                        decoration: BoxDecoration(
                          color: conectado
                              ? AppColors.neonMint
                              : AppColors.textSecondary,
                          shape: BoxShape.circle,
                          boxShadow: conectado
                              ? [
                                  BoxShadow(
                                    color: AppColors.neonMint.withValues(
                                      alpha: 0.7,
                                    ),
                                    blurRadius: 7,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        conectado ? 'Conectado' : 'Sin sesión',
                        style: TextStyle(
                          color: conectado
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
