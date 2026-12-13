import 'package:flutter/material.dart';
import '../services/aula_virtual_service.dart';
import '../services/session_service.dart';
import '../theme/app_colors.dart';
import '../widgets/live_sync_progress_bar.dart';
import '../widgets/quick_nav_bar.dart';
import '../widgets/session_expired_banner.dart';
import '../widgets/top_header_bar.dart';
import 'asistente_ia_screen.dart';
import 'aula_web_screen.dart';
import 'mis_asignaturas_screen.dart';
import 'tareas_apuntes_screen.dart';

/// Pantalla contenedora principal que articula la cabecera superior,
/// el banner de sesión caducada, la barra de navegación rápida de 4 botones
/// cuadrados, el modal de Modo Presentación y las transiciones suaves entre vistas.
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

class _MainShellScreenState extends State<MainShellScreen>
    with SingleTickerProviderStateMixin {
  bool _aulaWebMontada = false;
  late int _ultimoIndiceSeccion;
  late final AnimationController _tabTransitionController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _ultimoIndiceSeccion = widget.service.seccionActiva;
    _tabTransitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1.0,
    );
    final curved = CurvedAnimation(
      parent: _tabTransitionController,
      curve: Curves.easeOutCubic,
    );
    _fadeAnimation = Tween<double>(begin: 0.25, end: 1.0).animate(curved);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.018),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void dispose() {
    _tabTransitionController.dispose();
    super.dispose();
  }

  void _reconectarAulaWeb() {
    widget.service.abrirEnAulaWeb(
      url: SessionService.aulaVirtualHomeUrl,
      titulo: 'Reconectar · Aula Ciclos CLM',
    );
  }

  void _mostrarModalAvatarModoPresentacion(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: AppColors.cardBorder),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: Listenable.merge([widget.service, widget.sessionService]),
          builder: (context, _) {
            final status = widget.sessionService.status;
            final modoPresentacion = widget.service.modoPresentacionActivo;

            final String estadoTexto;
            final Color estadoColor;
            switch (status) {
              case SessionStatus.connected:
                estadoTexto = 'EducamosCLM · Sesión nativa activa';
                estadoColor = AppColors.neonMint;
                break;
              case SessionStatus.expired:
                estadoTexto = 'EducamosCLM · Sesión caducada';
                estadoColor = AppColors.amberWarning;
                break;
              case SessionStatus.disconnected:
                estadoTexto = 'EducamosCLM · Pendiente de iniciar sesión';
                estadoColor = AppColors.textSecondary;
                break;
            }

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
                              estadoTexto,
                              style: TextStyle(
                                color: estadoColor,
                                fontSize: 12.5,
                                fontWeight: status != SessionStatus.disconnected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Interruptor de "Modo Presentación (mantener caché local)"
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.sunkenSurface,
                      borderRadius: BorderRadius.circular(AppColors.cardRadius),
                      border: Border.all(
                        color: modoPresentacion
                            ? AppColors.neonMint.withValues(alpha: 0.6)
                            : AppColors.cardBorder,
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        activeThumbColor: AppColors.onNeonMint,
                        activeTrackColor: AppColors.neonMint,
                        inactiveThumbColor: AppColors.textSecondary,
                        inactiveTrackColor: AppColors.cardSurface,
                        secondary: Icon(
                          Icons.shield_outlined,
                          color: modoPresentacion
                              ? AppColors.neonMint
                              : AppColors.textSecondary,
                        ),
                        title: const Text(
                          'Modo Presentación (mantener caché local)',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Text(
                            'Bloquea cualquier borrado o sobrescritura de SQLite si falla Internet o la sesión.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                        value: modoPresentacion,
                        onChanged: (valor) {
                          widget.service.cambiarModoPresentacion(valor);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Diagnóstico resumido de sesión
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
                        if (status == SessionStatus.expired) {
                          _reconectarAulaWeb();
                        } else {
                          widget.service.cambiarSeccion(3);
                        }
                      },
                      icon: const Icon(Icons.language_rounded, size: 17),
                      label: Text(
                        status == SessionStatus.expired
                            ? 'Reconectar en Aula Web'
                            : (status == SessionStatus.connected
                                ? 'Ir a Aula Web'
                                : 'Iniciar sesión en Aula Web'),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.service, widget.sessionService]),
      builder: (context, _) {
        final indiceActual = widget.service.seccionActiva;
        if (indiceActual == 3 && !_aulaWebMontada) {
          _aulaWebMontada = true;
        }

        if (indiceActual != _ultimoIndiceSeccion) {
          _ultimoIndiceSeccion = indiceActual;
          _tabTransitionController.forward(from: 0.0);
        }

        final vistas = <Widget>[
          RepaintBoundary(child: AsistenteIaScreen(service: widget.service)),
          RepaintBoundary(child: MisAsignaturasScreen(service: widget.service)),
          RepaintBoundary(child: TareasApuntesScreen(service: widget.service)),
          _aulaWebMontada
              ? RepaintBoundary(
                  child: AulaWebScreen(
                    service: widget.service,
                    sessionService: widget.sessionService,
                  ),
                )
              : const SizedBox.shrink(),
        ];

        return Scaffold(
          backgroundColor: AppColors.scaffoldBackground,
          resizeToAvoidBottomInset: true,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                TopHeaderBar(
                  searchQuery: widget.service.busqueda,
                  onSearchChanged: widget.service.actualizarBusqueda,
                  sessionStatus: widget.sessionService.status,
                  modoPresentacionActivo: widget.service.modoPresentacionActivo,
                  onAvatarTap: () =>
                      _mostrarModalAvatarModoPresentacion(context),
                  onSessionTap: () {
                    if (widget.sessionService.isExpired) {
                      _reconectarAulaWeb();
                    } else if (widget.sessionService.isConnected) {
                      _mostrarModalAvatarModoPresentacion(context);
                    } else {
                      widget.service.cambiarSeccion(3);
                    }
                  },
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: widget.service.sincronizando
                      ? LiveSyncProgressBar(
                          statusText: widget.service.estadoProgresoSync,
                          progress: widget.service.progresoSincronizacion,
                        )
                      : const SizedBox.shrink(),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: widget.sessionService.isExpired
                      ? SessionExpiredBanner(onReconectar: _reconectarAulaWeb)
                      : const SizedBox.shrink(),
                ),
                QuickNavBar(
                  selectedIndex: indiceActual,
                  onDestinationSelected: widget.service.cambiarSeccion,
                ),
                Expanded(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: IndexedStack(
                        index: indiceActual,
                        children: vistas,
                      ),
                    ),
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
