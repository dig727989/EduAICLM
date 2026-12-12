import 'package:flutter/material.dart';
import '../services/aula_virtual_service.dart';
import '../services/session_service.dart';
import '../theme/app_colors.dart';
import '../widgets/quick_nav_bar.dart';
import '../widgets/top_header_bar.dart';
import 'asistente_ia_screen.dart';
import 'aula_web_screen.dart';
import 'mis_asignaturas_screen.dart';
import 'tareas_apuntes_screen.dart';

/// Pantalla contenedora principal que articula la cabecera superior,
/// la barra de navegación rápida de 4 botones cuadrados y las 4 vistas.
class MainShellScreen extends StatefulWidget {
  final AulaVirtualService service;
  final SessionService sessionService;

  const MainShellScreen({
    super.key,
    required this.service,
    required this.sessionService,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  bool _aulaWebMontada = false;

  void _mostrarEstadoSesionOPerfil(BuildContext context) {
    final conectado = widget.sessionService.isConnected;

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.cardBorder,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.primaryGradient,
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: AppColors.sunkenSurface,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Alumno · 2º DAM',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          conectado
                              ? 'EducamosCLM · Sesión nativa activa'
                              : 'EducamosCLM · Pendiente de iniciar sesión',
                          style: TextStyle(
                            color: conectado
                                ? AppColors.neonMint
                                : AppColors.textSecondary,
                            fontSize: 12.5,
                            fontWeight:
                                conectado ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.sunkenSurface,
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Base URL: ${widget.sessionService.baseUrl}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'MoodleSession: ${widget.sessionService.moodleSessionMasked ?? 'No capturada'}',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'sesskey: ${widget.sessionService.sesskeyMasked ?? 'No capturado'}',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    widget.service.cambiarSeccion(3);
                  },
                  icon: const Icon(Icons.language_rounded, size: 17),
                  label: Text(
                    conectado ? 'Ir a Aula Web' : 'Iniciar sesión en Aula Web',
                  ),
                ),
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
      listenable: Listenable.merge([widget.service, widget.sessionService]),
      builder: (context, _) {
        if (widget.service.seccionActiva == 3 && !_aulaWebMontada) {
          _aulaWebMontada = true;
        }

        final vistas = <Widget>[
          AsistenteIaScreen(service: widget.service),
          MisAsignaturasScreen(service: widget.service),
          TareasApuntesScreen(service: widget.service),
          _aulaWebMontada
              ? AulaWebScreen(
                  service: widget.service,
                  sessionService: widget.sessionService,
                )
              : const SizedBox.shrink(),
        ];

        return Scaffold(
          backgroundColor: AppColors.scaffoldBackground,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                TopHeaderBar(
                  searchQuery: widget.service.busqueda,
                  onSearchChanged: widget.service.actualizarBusqueda,
                  isSessionConnected: widget.sessionService.isConnected,
                  onAvatarTap: () => _mostrarEstadoSesionOPerfil(context),
                  onSessionTap: () {
                    if (widget.sessionService.isConnected) {
                      _mostrarEstadoSesionOPerfil(context);
                    } else {
                      widget.service.cambiarSeccion(3);
                    }
                  },
                ),
                QuickNavBar(
                  selectedIndex: widget.service.seccionActiva,
                  onDestinationSelected: widget.service.cambiarSeccion,
                ),
                Expanded(
                  child: IndexedStack(
                    index: widget.service.seccionActiva,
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
