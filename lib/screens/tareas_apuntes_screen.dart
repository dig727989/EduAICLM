import 'package:flutter/material.dart';
import '../services/aula_virtual_service.dart';
import '../services/session_service.dart';
import '../theme/app_colors.dart';
import '../widgets/academic_list_items.dart';
import '../widgets/dark_shimmer_skeleton.dart';
import '../widgets/detalle_academico_sheets.dart';
import '../widgets/pill_tab_selector.dart';
import '../widgets/resumen_entregas_banner.dart';

/// Vista 3: "Tareas y Apuntes"
/// Banner superior con degradado azul-cian y botón "Sincronizar" en verde neón,
/// selector de dos pestañas píldora ("Tareas Entregables" y "Apuntes") y lista
/// limpia separada por líneas divisorias finas (#262B36).
class TareasApuntesScreen extends StatefulWidget {
  final AulaVirtualService service;

  const TareasApuntesScreen({
    super.key,
    required this.service,
  });

  @override
  State<TareasApuntesScreen> createState() => _TareasApuntesScreenState();
}

class _TareasApuntesScreenState extends State<TareasApuntesScreen> {
  int _tabSeleccionada = 0; // 0: Tareas Entregables, 1: Apuntes

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final tareas = service.obtenerTareas();
    final apuntes = service.obtenerApuntes();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        // Banner superior con degradado azul-cian y botón "Sincronizar"
        ResumenEntregasBanner(
          entregasPendientes: service.totalTareasPendientes,
          subtitulo: service.usandoDatosReales
              ? 'Datos reales sincronizados en SQLite · ${service.cursos.length} cursos'
              : 'Bandeja unificada · Inicia sesión y pulsa Sincronizar',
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
        const SizedBox(height: 18),

        // Selector de dos pestañas píldora (activa azul-cian, inactiva #0D0F12)
        PillTabSelector(
          selectedIndex: _tabSeleccionada,
          firstLabel: 'Tareas Entregables',
          secondLabel: 'Apuntes',
          firstCount: tareas.length,
          secondCount: apuntes.length,
          onTabChanged: (index) => setState(() => _tabSeleccionada = index),
        ),
        const SizedBox(height: 10),

        // Mantener visibles los datos actuales de SQLite mientras sincroniza
        if (service.sincronizando && tareas.isEmpty && apuntes.isEmpty)
          const DarkSyncSkeletonList(itemCount: 5)
        else if (_tabSeleccionada == 0)
          tareas.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'No se encontraron tareas entregables.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              : Column(
                  children: List.generate(tareas.length, (index) {
                    final tarea = tareas[index];
                    return Column(
                      children: [
                        TareaListTile(
                          tarea: tarea,
                          onTap: () => service.abrirEnAulaWeb(
                            url: tarea.urlEntrega,
                            titulo:
                                '${tarea.asignaturaCodigo} · ${tarea.titulo}',
                          ),
                          onLongPress: () =>
                              DetalleAcademicoSheets.mostrarDetalleTarea(
                            context,
                            tarea: tarea,
                            service: service,
                          ),
                        ),
                        if (index < tareas.length - 1)
                          const Divider(color: AppColors.listDivider, height: 1),
                      ],
                    );
                  }),
                )
        else
          apuntes.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'No se encontraron apuntes para tu búsqueda.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              : Column(
                  children: List.generate(apuntes.length, (index) {
                    final apunte = apuntes[index];
                    return Column(
                      children: [
                        ApunteListTile(
                          apunte: apunte,
                          onTap: () => service.abrirEnAulaWeb(
                            url: apunte.url.isNotEmpty
                                ? apunte.url
                                : SessionService.aulaVirtualHomeUrl,
                            titulo:
                                '${apunte.asignaturaCodigo} · ${apunte.titulo}',
                          ),
                          onLongPress: () =>
                              DetalleAcademicoSheets.mostrarDetalleApunte(
                            context,
                            apunte: apunte,
                            service: service,
                          ),
                        ),
                        if (index < apuntes.length - 1)
                          const Divider(color: AppColors.listDivider, height: 1),
                      ],
                    );
                  }),
                ),
      ],
    );
  }
}
