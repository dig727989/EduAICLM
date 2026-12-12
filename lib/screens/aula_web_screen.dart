import 'package:flutter/material.dart';
import '../services/aula_virtual_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Vista 4: "Aula Web"
/// Contenedor preparado para alojar el navegador integrado (WebView) de EducamosCLM.
class AulaWebScreen extends StatefulWidget {
  final AulaVirtualService service;

  const AulaWebScreen({
    super.key,
    required this.service,
  });

  @override
  State<AulaWebScreen> createState() => _AulaWebScreenState();
}

class _AulaWebScreenState extends State<AulaWebScreen> {
  bool _cargandoPagina = false;

  Future<void> _recargarVistaWeb() async {
    if (_cargandoPagina) return;
    setState(() => _cargandoPagina = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() => _cargandoPagina = false);
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Barra de dirección del navegador integrado en #0D0F12 (píldora)
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: AppTheme.sunkenPillDecoration(),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_rounded,
                  size: 15,
                  color: AppColors.neonMint,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    service.urlAulaWebActiva,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _recargarVistaWeb,
                  icon: _cargandoPagina
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.neonMint,
                          ),
                        )
                      : const Icon(
                          Icons.refresh_rounded,
                          size: 18,
                          color: AppColors.textPrimary,
                        ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Recargar Aula Web',
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Marcadores rápidos hacia cursos de EducamosCLM
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _PortalShortcutChip(
                  label: 'Área Personal',
                  isSelected: service.urlAulaWebActiva.endsWith('/my/'),
                  onTap: () {
                    service.abrirEnAulaWeb(
                      url: 'https://aulavirtual.educamosclm.es/my/',
                      titulo: 'Portal Principal · EducamosCLM',
                    );
                    _recargarVistaWeb();
                  },
                ),
                const SizedBox(width: 8),
                ...service.cursos.map(
                  (curso) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _PortalShortcutChip(
                      label: curso.codigo,
                      isSelected:
                          service.urlAulaWebActiva == curso.urlAulaVirtual,
                      onTap: () {
                        service.abrirEnAulaWeb(
                          url: curso.urlAulaVirtual,
                          titulo: '${curso.codigo} · ${curso.nombre}',
                        );
                        _recargarVistaWeb();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Contenedor WebView preparado para EducamosCLM
          Expanded(
            child: Container(
              decoration: AppTheme.elevatedCardDecoration(),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  // Barra de progreso o línea superior azul-cian
                  if (_cargandoPagina)
                    const LinearProgressIndicator(
                      minHeight: 3,
                      color: AppColors.neonMint,
                      backgroundColor: AppColors.sunkenSurface,
                    )
                  else
                    Container(
                      height: 3,
                      decoration: const BoxDecoration(
                        gradient: AppColors.primaryGradient,
                      ),
                    ),

                  // Cabecera interna simulando el portal integrado
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.sunkenSurface,
                      border: Border(
                        bottom: BorderSide(color: AppColors.listDivider),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.school_rounded,
                            color: AppColors.textPrimary,
                            size: 17,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                service.tituloAulaWebActivo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Text(
                                'Sesión SSO JCCM autenticada · Cookie activa',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.neonMint.withValues(alpha: 0.14),
                            borderRadius:
                                BorderRadius.circular(AppColors.pillRadius),
                          ),
                          child: const Text(
                            'WebView Ready',
                            style: TextStyle(
                              color: AppColors.neonMint,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Viewport listo para alojar WebViewWidget(controller: ...)
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 12),
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.sunkenSurface,
                              border: Border.all(
                                color: AppColors.neonMint,
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      AppColors.neonMint.withValues(alpha: 0.2),
                                  blurRadius: 16,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.language_rounded,
                              color: AppColors.textPrimary,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Contenedor Integrado EducamosCLM',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Viewport preparado para renderizar WebViewWidget sobre:\n${service.urlAulaWebActiva}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.sunkenSurface,
                              borderRadius:
                                  BorderRadius.circular(AppColors.cardRadius),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            child: const Column(
                              children: [
                                _WebFeatureRow(
                                  icon: Icons.verified_user_outlined,
                                  title: 'Persistencia de sesión SAML / MoodleSession',
                                  subtitle:
                                      'Sincronización automática de entregas y calificaciones',
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(vertical: 10),
                                  child: Divider(
                                    color: AppColors.listDivider,
                                    height: 1,
                                  ),
                                ),
                                _WebFeatureRow(
                                  icon: Icons.upload_file_outlined,
                                  title: 'Subida directa de prácticas (.zip / Git)',
                                  subtitle:
                                      'Compatible con selector nativo de archivos en Android e iOS',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                onPressed: () async {
                                  await service.sincronizarConEducamos();
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Datos extraídos del Aula Web sincronizados.',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.sync_rounded, size: 17),
                                label: const Text('Sincronizar'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => service.cambiarSeccion(2),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.textPrimary,
                                  side: const BorderSide(
                                    color: AppColors.cardBorder,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppColors.pillRadius,
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 11,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.assignment_turned_in_outlined,
                                  size: 17,
                                ),
                                label: const Text('Abrir tarea en lista'),
                              ),
                            ],
                          ),
                        ],
                      ),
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

class _PortalShortcutChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _PortalShortcutChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: isSelected ? AppColors.primaryGradient : null,
          color: isSelected ? null : AppColors.sunkenSurface,
          borderRadius: BorderRadius.circular(AppColors.pillRadius),
          border: isSelected
              ? null
              : Border.all(
                  color: AppColors.cardBorder.withValues(alpha: 0.7),
                ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _WebFeatureRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _WebFeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.neonMint, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
