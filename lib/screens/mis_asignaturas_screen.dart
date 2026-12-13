import 'package:flutter/material.dart';
import '../models/apunte.dart';
import '../models/curso.dart';
import '../models/tarea.dart';
import '../services/aula_virtual_service.dart';
import '../services/session_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/academic_list_items.dart';
import '../widgets/dark_shimmer_skeleton.dart';
import '../widgets/detalle_academico_sheets.dart';
import '../widgets/pill_tab_selector.dart';
import '../widgets/resumen_entregas_banner.dart';

/// Vista 2: "Mis Asignaturas"
/// Incluye el banner superior con degradado azul-cian y botón "Sincronizar",
/// selector horizontal de asignaturas de desarrollo de software, selector de
/// dos pestañas píldora ("Tareas Entregables" / "Apuntes") y lista limpia
/// dividida por líneas #262B36.
class MisAsignaturasScreen extends StatefulWidget {
  final AulaVirtualService service;

  const MisAsignaturasScreen({
    super.key,
    required this.service,
  });

  @override
  State<MisAsignaturasScreen> createState() => _MisAsignaturasScreenState();
}

class _MisAsignaturasScreenState extends State<MisAsignaturasScreen> {
  int _tabSeleccionada = 0; // 0: Tareas Entregables, 1: Apuntes

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final cursoId = service.cursoSeleccionadoId;
    final cursoActivo = service.obtenerCursoPorId(cursoId);

    final tareas = service.obtenerTareas(cursoId: cursoId);
    final apuntes = service.obtenerApuntes(cursoId: cursoId);
    final pendientesMostradas = tareas.where((t) => !t.entregada).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        // Banner superior con degradado azul-cian y botón "Sincronizar"
        ResumenEntregasBanner(
          entregasPendientes: cursoActivo == null
              ? service.totalTareasPendientes
              : pendientesMostradas,
          subtitulo: cursoActivo == null
              ? '${service.cursos.length} asignaturas ${service.usandoDatosReales ? 'reales en caché SQLite' : 'de muestra · inicia sesión para sincronizar'}'
              : '${cursoActivo.codigo} · ${cursoActivo.profesor}',
          ultimaSincronizacion: service.ultimaSincronizacion,
          sincronizando: service.sincronizando,
          onSincronizar: () async {
            final res = await service.sincronizarConEducamos();
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(res.mensaje),
                action: res.requiereLogin
                    ? SnackBarAction(
                        label: 'Aula Web',
                        textColor: AppColors.neonMint,
                        onPressed: () => service.cambiarSeccion(3),
                      )
                    : null,
              ),
            );
          },
        ),
        const SizedBox(height: 16),

        // Encabezado de filtro por módulo
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              service.usandoDatosReales
                  ? 'Mis Asignaturas (${service.cursos.length})'
                  : 'Módulos 2º DAM',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (cursoActivo != null)
              GestureDetector(
                onTap: () => service.seleccionarCurso(null),
                child: const Text(
                  'Ver todas',
                  style: TextStyle(
                    color: AppColors.neonMint,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Mantener visibles las asignaturas actuales durante la sincronización
        if (service.sincronizando && service.cursos.isEmpty)
          const DarkCourseCardSkeletonRow()
        else
          SizedBox(
            height: 124,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: service.cursos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final curso = service.cursos[index];
                final seleccionado = curso.id == cursoId;
                final pendientesCurso =
                    service.tareasPendientesPorCurso(curso.id);

                return _CursoCard(
                  curso: curso,
                  seleccionado: seleccionado,
                  pendientes: pendientesCurso,
                  onTap: () {
                    service.seleccionarCurso(seleccionado ? null : curso.id);
                  },
                  onAbrirWeb: () {
                    service.abrirEnAulaWeb(
                      url: curso.urlAulaVirtual,
                      titulo: '${curso.codigo} · ${curso.nombre}',
                    );
                  },
                );
              },
            ),
          ),
        const SizedBox(height: 18),

        // Selector de dos pestañas píldora
        PillTabSelector(
          selectedIndex: _tabSeleccionada,
          firstLabel: 'Tareas Entregables',
          secondLabel: 'Apuntes',
          firstCount: tareas.length,
          secondCount: apuntes.length,
          onTabChanged: (index) => setState(() => _tabSeleccionada = index),
        ),
        const SizedBox(height: 10),

        // Mantener visibles los datos actuales de SQLite durante la sincronización
        if (service.sincronizando && tareas.isEmpty && apuntes.isEmpty)
          const DarkSyncSkeletonList(itemCount: 4)
        else if (_tabSeleccionada == 0)
          _buildTareasList(context, tareas)
        else
          _buildApuntesList(context, apuntes),
      ],
    );
  }

  Widget _buildTareasList(BuildContext context, List<Tarea> tareas) {
    if (tareas.isEmpty) {
      return const _EmptyAcademicState(
        mensaje: 'No hay tareas entregables para el filtro actual.',
      );
    }

    return Column(
      children: List.generate(tareas.length, (index) {
        final tarea = tareas[index];
        return Column(
          children: [
            TareaListTile(
              tarea: tarea,
              onTap: () => widget.service.abrirEnAulaWeb(
                url: tarea.urlEntrega,
                titulo: '${tarea.asignaturaCodigo} · ${tarea.titulo}',
              ),
              onLongPress: () => DetalleAcademicoSheets.mostrarDetalleTarea(
                context,
                tarea: tarea,
                service: widget.service,
              ),
            ),
            if (index < tareas.length - 1)
              const Divider(color: AppColors.listDivider, height: 1),
          ],
        );
      }),
    );
  }

  Widget _buildApuntesList(BuildContext context, List<Apunte> apuntes) {
    if (apuntes.isEmpty) {
      return const _EmptyAcademicState(
        mensaje: 'No hay apuntes publicados para el filtro actual.',
      );
    }

    return Column(
      children: List.generate(apuntes.length, (index) {
        final apunte = apuntes[index];
        return Column(
          children: [
            ApunteListTile(
              apunte: apunte,
              onTap: () => widget.service.abrirEnAulaWeb(
                url: apunte.url.isNotEmpty
                    ? apunte.url
                    : SessionService.aulaVirtualHomeUrl,
                titulo: '${apunte.asignaturaCodigo} · ${apunte.titulo}',
              ),
              onLongPress: () => DetalleAcademicoSheets.mostrarDetalleApunte(
                context,
                apunte: apunte,
                service: widget.service,
              ),
            ),
            if (index < apuntes.length - 1)
              const Divider(color: AppColors.listDivider, height: 1),
          ],
        );
      }),
    );
  }
}

class _CursoCard extends StatelessWidget {
  final Curso curso;
  final bool seleccionado;
  final int pendientes;
  final VoidCallback onTap;
  final VoidCallback onAbrirWeb;

  const _CursoCard({
    required this.curso,
    required this.seleccionado,
    required this.pendientes,
    required this.onTap,
    required this.onAbrirWeb,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 220,
        padding: const EdgeInsets.all(13),
        decoration: AppTheme.elevatedCardDecoration(highlightNeon: seleccionado),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: seleccionado ? AppColors.primaryGradient : null,
                      color: seleccionado ? null : AppColors.sunkenSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          curso.icono,
                          size: 14,
                          color: AppColors.textPrimary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            curso.codigo,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (pendientes > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.neonMint.withValues(alpha: 0.14),
                      borderRadius:
                          BorderRadius.circular(AppColors.pillRadius),
                      border: Border.all(
                        color: AppColors.neonMint.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      '$pendientes pend.',
                      style: const TextStyle(
                        color: AppColors.neonMint,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: onAbrirWeb,
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.all(3),
                    child: Icon(
                      Icons.open_in_new_rounded,
                      size: 15,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              curso.nombre,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    curso.profesor,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                Text(
                  '${(curso.progreso * 100).round()}%',
                  style: TextStyle(
                    color: seleccionado
                        ? AppColors.neonMint
                        : AppColors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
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

class _EmptyAcademicState extends StatelessWidget {
  final String mensaje;

  const _EmptyAcademicState({required this.mensaje});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Center(
        child: Text(
          mensaje,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}
