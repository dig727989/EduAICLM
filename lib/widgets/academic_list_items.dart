import 'package:flutter/material.dart';
import '../models/apunte.dart';
import '../models/tarea.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'anillo_icono_estado.dart';

/// Fila limpia para lista de tareas separada por líneas divisorias (#262B36).
class TareaListTile extends StatelessWidget {
  final Tarea tarea;
  final VoidCallback onTap;

  const TareaListTile({
    super.key,
    required this.tarea,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pendiente = !tarea.entregada;

    return InkWell(
      onTap: onTap,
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
                    '${tarea.asignaturaCodigo} · ${tarea.asignaturaNombre}',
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
class ApunteListTile extends StatelessWidget {
  final Apunte apunte;
  final VoidCallback onTap;

  const ApunteListTile({
    super.key,
    required this.apunte,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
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

/// Tarjeta clicable de tarea mostrada bajo las respuestas del Asistente IA:
/// anillo verde neón (#3EE08F), título, asignatura, fecha límite a la derecha
/// y botón píldora verde neón "Ir a entrega" con texto oscuro #0D0F12 en negrita.
class ChatTaskCard extends StatelessWidget {
  final Tarea tarea;
  final VoidCallback onCardTap;
  final VoidCallback onIrAEntrega;

  const ChatTaskCard({
    super.key,
    required this.tarea,
    required this.onCardTap,
    required this.onIrAEntrega,
  });

  @override
  Widget build(BuildContext context) {
    final pendiente = !tarea.entregada;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onCardTap,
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
                    icono: tarea.entregada ? Icons.check_rounded : tarea.icono,
                    activoOPendiente: pendiente,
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
                                tarea.titulo,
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
                              tarea.fechaLimiteTexto,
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
                          '${tarea.asignaturaCodigo} · ${tarea.asignaturaNombre}',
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
                  Text(
                    tarea.formatoEntrega,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                  SizedBox(
                    height: 32,
                    child: ElevatedButton.icon(
                      onPressed: onIrAEntrega,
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
                      label: const Text(
                        'Ir a entrega',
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
            ],
          ),
        ),
      ),
    );
  }
}
