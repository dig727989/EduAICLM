import 'package:flutter/material.dart';
import '../services/aula_virtual_service.dart';
import '../theme/app_colors.dart';
import '../widgets/quick_nav_bar.dart';
import '../widgets/top_header_bar.dart';
import 'asistente_ia_screen.dart';
import 'aula_web_screen.dart';
import 'mis_asignaturas_screen.dart';
import 'tareas_apuntes_screen.dart';

/// Pantalla contenedora principal que articula la cabecera superior,
/// la barra de navegación rápida de 4 botones cuadrados y las 4 vistas.
class MainShellScreen extends StatelessWidget {
  final AulaVirtualService service;

  const MainShellScreen({
    super.key,
    required this.service,
  });

  void _mostrarPerfilEstudiante(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: AppColors.cardBorder),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.primaryGradient,
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: AppColors.sunkenSurface,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Denis Ignat · 2º DAM',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'IES Castilla-La Mancha · EducamosCLM Conectado',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final vistas = <Widget>[
          AsistenteIaScreen(service: service),
          MisAsignaturasScreen(service: service),
          TareasApuntesScreen(service: service),
          AulaWebScreen(service: service),
        ];

        return Scaffold(
          backgroundColor: AppColors.scaffoldBackground,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                TopHeaderBar(
                  searchQuery: service.busqueda,
                  onSearchChanged: service.actualizarBusqueda,
                  onAvatarTap: () => _mostrarPerfilEstudiante(context),
                ),
                QuickNavBar(
                  selectedIndex: service.seccionActiva,
                  onDestinationSelected: service.cambiarSeccion,
                ),
                Expanded(
                  child: IndexedStack(
                    index: service.seccionActiva,
                    children: vistas,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
