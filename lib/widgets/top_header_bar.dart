import 'package:flutter/material.dart';
import '../services/session_service.dart';
import '../theme/app_colors.dart';

/// Cabecera superior con avatar circular azul-cian, buscador píldora #0D0F12
/// e indicador dinámico de estado de sesión:
/// - Conectado: punto verde neón (#3EE08F)
/// - Sesión caducada: punto y texto en ámbar (#F59E0B)
/// - Sin sesión: punto gris azulado (#8E95A5)
class TopHeaderBar extends StatefulWidget {
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final SessionStatus sessionStatus;
  final bool modoPresentacionActivo;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onSessionTap;

  const TopHeaderBar({
    super.key,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.sessionStatus,
    this.modoPresentacionActivo = false,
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
    final status = widget.sessionStatus;

    final Color dotColor;
    final Color borderColor;
    final Color textColor;
    final String statusText;
    final String tooltipText;

    switch (status) {
      case SessionStatus.connected:
        dotColor = AppColors.neonMint;
        borderColor = AppColors.neonMint.withValues(alpha: 0.55);
        textColor = AppColors.textPrimary;
        statusText = 'Conectado';
        tooltipText = 'Sesión EducamosCLM conectada';
        break;
      case SessionStatus.expired:
        dotColor = AppColors.amberWarning;
        borderColor = AppColors.amberWarning.withValues(alpha: 0.75);
        textColor = AppColors.amberWarning;
        statusText = 'Sesión caducada';
        tooltipText = 'La sesión ha caducado. Pulsa para reconectar';
        break;
      case SessionStatus.disconnected:
        dotColor = AppColors.textSecondary;
        borderColor = AppColors.cardBorder;
        textColor = AppColors.textSecondary;
        statusText = 'Sin sesión';
        tooltipText = 'Pulsa para iniciar sesión en Aula Web';
        break;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          // Avatar circular con degradado azul-cian (y pequeño badge si Modo Presentación activo)
          GestureDetector(
            onTap: widget.onAvatarTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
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
                if (widget.modoPresentacionActivo)
                  Positioned(
                    bottom: -1,
                    right: -1,
                    child: Container(
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        color: AppColors.neonMint,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.scaffoldBackground,
                          width: 1.8,
                        ),
                      ),
                      child: const Icon(
                        Icons.shield_rounded,
                        size: 9,
                        color: AppColors.onNeonMint,
                      ),
                    ),
                  ),
              ],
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

          // Indicador dinámico de estado de sesión
          Tooltip(
            message: tooltipText,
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
                      color: borderColor,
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
                          color: dotColor,
                          shape: BoxShape.circle,
                          boxShadow: status != SessionStatus.disconnected
                              ? [
                                  BoxShadow(
                                    color: dotColor.withValues(alpha: 0.7),
                                    blurRadius: 7,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        statusText,
                        style: TextStyle(
                          color: textColor,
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
