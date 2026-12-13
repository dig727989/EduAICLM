import 'package:flutter/material.dart';
import '../models/apunte.dart';
import '../models/mensaje_chat.dart';
import '../models/tarea.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'anillo_icono_estado.dart';

/// Fila limpia para lista de tareas separada por líneas divisorias (#262B36).
/// Al pulsarla navega directamente a su URL en "Aula Web".
class TareaListTile extends StatelessWidget {
  final Tarea tarea;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const TareaListTile({
    super.key,
    required this.tarea,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final pendiente = !tarea.entregada;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AnilloIconoEstado(
              icono: tarea.entregada ? Icons.check_rounded : tarea.icono,
              activoOPendiente: pendiente,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tarea.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${tarea.asignaturaCodigo} · ${tarea.bloque} · ${tarea.asignaturaNombre}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  tarea.fechaLimiteTexto,
                  style: TextStyle(
                    color: pendiente
                        ? AppColors.textSecondary
                        : AppColors.neonMint.withValues(alpha: 0.85),
                    fontSize: 12,
                    fontWeight: pendiente ? FontWeight.w500 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  pendiente ? 'Pendiente' : 'Entregada',
                  style: TextStyle(
                    color: pendiente
                        ? AppColors.neonMint
                        : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila limpia para lista de apuntes separada por líneas divisorias (#262B36).
/// Al pulsarla navega directamente a su URL en "Aula Web".
class ApunteListTile extends StatelessWidget {
  final Apunte apunte;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const ApunteListTile({
    super.key,
    required this.apunte,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
        child: Row(
          children: [
            AnilloIconoEstado(
              icono: apunte.icono,
              activoOPendiente: true,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    apunte.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${apunte.asignaturaCodigo} · ${apunte.unidad} (${apunte.formato})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  apunte.fechaPublicacion,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  apunte.tamano,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta clicable mostrada bajo las respuestas del Asistente IA para cada
/// elemento de `tareas_relacionadas`: anillo verde neón (#3EE08F), textos
/// blancos/grises y botón píldora verde neón "Ir a entrega" o "Abrir".
class ChatTaskCard extends StatelessWidget {
  final ItemRelacionadoIA item;
  final VoidCallback onOpenInWebView;

  const ChatTaskCard({
    super.key,
    required this.item,
    required this.onOpenInWebView,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpenInWebView,
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.elevatedCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnilloIconoEstado(
                    icono: item.icono,
                    activoOPendiente: true,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.titulo,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              item.fechaLimite,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.bloque.isNotEmpty
                              ? '${item.asignatura} · ${item.bloque}'
                              : item.asignatura,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      item.esTareaEntrega ? 'Entrega Moodle' : 'Recurso Moodle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 32,
                    child: ElevatedButton.icon(
                      onPressed: onOpenInWebView,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.neonMint,
                        foregroundColor: AppColors.onNeonMint,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppColors.pillRadius),
                        ),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.arrow_outward_rounded, size: 15),
                      label: Text(
                        item.etiquetaBoton,
                        style: const TextStyle(
                          color: AppColors.onNeonMint,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
