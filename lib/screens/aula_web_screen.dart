import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../services/aula_virtual_service.dart';
import '../services/session_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Vista 4: "Aula Web"
/// Integra el Aula Virtual real (`aulasciclos2627.castillalamancha.es` con SSO
/// hacia `cerbero.jccm.es`), soporta apertura de enlaces `target="_blank"` en la
/// misma vista y captura nativamente `MoodleSession` + `sesskey`.
class AulaWebScreen extends StatefulWidget {
  final AulaVirtualService service;
  final SessionService sessionService;

  const AulaWebScreen({
    super.key,
    required this.service,
    required this.sessionService,
  });

  @override
  State<AulaWebScreen> createState() => _AulaWebScreenState();
}

class _AulaWebScreenState extends State<AulaWebScreen> {
  InAppWebViewController? _webViewController;
  late final TextEditingController _urlController;
  double _progresoCarga = 0.0;
  bool _cargandoPagina = true;
  late String _urlActual;
  late int _ultimaVersionNavegacion;
  bool _puedeIrAtras = false;
  bool _puedeIrAdelante = false;

  @override
  void initState() {
    super.initState();
    _urlActual = widget.service.urlAulaWebActiva.isNotEmpty
        ? widget.service.urlAulaWebActiva
        : SessionService.aulaVirtualHomeUrl;
    _ultimaVersionNavegacion = widget.service.navegacionWebVersion;
    _urlController = TextEditingController(text: _urlActual);
    widget.service.addListener(_sincronizarNavegacionExterna);
  }

  @override
  void didUpdateWidget(covariant AulaWebScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service) {
      oldWidget.service.removeListener(_sincronizarNavegacionExterna);
      widget.service.addListener(_sincronizarNavegacionExterna);
    }
  }

  @override
  void dispose() {
    widget.service.removeListener(_sincronizarNavegacionExterna);
    _urlController.dispose();
    super.dispose();
  }

  /// Al pulsar cualquier tarjeta del chat o fila de asignaturas/tareas/apuntes,
  /// carga directamente esa URL exacta en el InAppWebViewController activo.
  void _sincronizarNavegacionExterna() {
    final versionActual = widget.service.navegacionWebVersion;
    final nuevaUrl = widget.service.urlAulaWebActiva;
    if (versionActual != _ultimaVersionNavegacion && nuevaUrl.isNotEmpty) {
      _ultimaVersionNavegacion = versionActual;
      _cargarUrl(nuevaUrl);
    }
  }

  bool get _soportaWebViewNativo {
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    if (bindingName.contains('Test')) {
      return false;
    }
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  void _actualizarTextoUrl(String nuevaUrl) {
    _urlActual = nuevaUrl;
    if (_urlController.text != nuevaUrl) {
      _urlController.text = nuevaUrl;
    }
  }

  Future<void> _cargarUrl(String rawUrl) async {
    var destino = rawUrl.trim();
    if (destino.isEmpty) return;
    if (!destino.startsWith('http://') && !destino.startsWith('https://')) {
      destino = 'https://$destino';
    }

    setState(() {
      _actualizarTextoUrl(destino);
      _cargandoPagina = true;
    });

    await _webViewController?.loadUrl(
      urlRequest: URLRequest(url: WebUri(destino)),
    );
  }

  Future<void> _actualizarEstadoHistorial() async {
    final controller = _webViewController;
    if (controller == null || !mounted) return;
    final atras = await controller.canGoBack();
    final adelante = await controller.canGoForward();
    if (!mounted) return;
    setState(() {
      _puedeIrAtras = atras;
      _puedeIrAdelante = adelante;
    });
  }

  /// Comprueba si la página cargada pertenece a `aulasciclos2627.castillalamancha.es`
  /// y extrae nativamente `MoodleSession` + `sesskey` desde `M.cfg.sesskey`.
  Future<void> _verificarYCapturarSesion(
    InAppWebViewController controller,
    WebUri? url,
  ) async {
    if (url == null) return;

    final uri = Uri.tryParse(url.toString());
    if (SessionService.isCerberoSsoUrl(uri)) {
      widget.sessionService.markSessionExpired(
        reason: 'Redirección SSO a Cerbero JCCM (${url.toString()})',
      );
      return;
    }

    if (!SessionService.isAulaCiclosUrl(uri)) {
      return;
    }

    final pathLower = uri!.path.toLowerCase();
    if (pathLower.contains('/login/')) {
      widget.sessionService.markSessionExpired(
        reason: 'Formulario de login en Aula Ciclos',
      );
      return;
    }

    try {
      final cookieManager = CookieManager.instance();
      final baseWebUri = WebUri('https://aulasciclos2627.castillalamancha.es');

      List<Cookie> cookies = await cookieManager.getCookies(url: baseWebUri);
      if (cookies.isEmpty) {
        cookies = await cookieManager.getCookies(url: url);
      }

      Cookie? moodleSessionCookie;
      for (final cookie in cookies) {
        final valor = cookie.value?.toString() ?? '';
        if (cookie.name == 'MoodleSession' && valor.isNotEmpty) {
          moodleSessionCookie = cookie;
          break;
        }
      }

      if (moodleSessionCookie == null) {
        for (final cookie in cookies) {
          final valor = cookie.value?.toString() ?? '';
          if (cookie.name.startsWith('MoodleSession') && valor.isNotEmpty) {
            moodleSessionCookie = cookie;
            break;
          }
        }
      }

      if (moodleSessionCookie == null) {
        return;
      }

      final moodleSessionValue = moodleSessionCookie.value.toString().trim();
      if (moodleSessionValue.isEmpty) {
        return;
      }

      // 1. Extraer `sesskey` evaluando `M.cfg.sesskey`
      String? sesskey = await _extraerSesskeyPorJs(controller);

      // 2. Respaldo en código fuente HTML si M.cfg aún no expuso el valor
      if (sesskey == null || sesskey.isEmpty) {
        final html = await controller.getHtml();
        if (html != null && html.isNotEmpty) {
          sesskey = _extraerSesskeyDesdeHtml(html);
        }
      }

      if (sesskey != null && sesskey.isNotEmpty) {
        final eraConectado = widget.sessionService.isConnected;
        widget.sessionService.updateSession(
          moodleSession: moodleSessionValue,
          sesskey: sesskey,
          baseUrl: SessionService.aulaVirtualBaseUrl,
          sourceUrl: url.toString(),
        );

        if (!eraConectado && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Sesión de Aula Ciclos conectada. Ya puedes sincronizar tus cursos.',
              ),
              action: SnackBarAction(
                label: 'Sincronizar',
                textColor: AppColors.neonMint,
                onPressed: () {
                  widget.service.cambiarSeccion(1);
                  widget.service.sincronizarConEducamos();
                },
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint(
        '[EduAICLM][AulaWebScreen] Error comprobando sesión nativa: $e',
      );
    }
  }

  Future<String?> _extraerSesskeyPorJs(
    InAppWebViewController controller,
  ) async {
    final resultado = await controller.evaluateJavascript(
      source: '''
        (function() {
          try {
            if (document.body && document.body.classList) {
              if (document.body.classList.contains('notloggedin') ||
                  document.body.classList.contains('guestuser')) {
                return '';
              }
            }
            if (window.M && window.M.cfg && window.M.cfg.sesskey) {
              return String(window.M.cfg.sesskey);
            }
          } catch (_) {}
          return '';
        })();
      ''',
    );

    final texto = resultado?.toString().trim() ?? '';
    if (texto.isEmpty || texto == 'null') return null;
    return texto;
  }

  String? _extraerSesskeyDesdeHtml(String html) {
    final noAutenticado = RegExp(
      r'<body[^>]*class="[^"]*\b(notloggedin|guestuser)\b[^"]*"',
      caseSensitive: false,
    ).hasMatch(html);
    if (noAutenticado) return null;

    final patrones = <RegExp>[
      RegExp(r'"sesskey"\s*:\s*"([A-Za-z0-9]+)"'),
      RegExp(r'logout\.php\?sesskey=([A-Za-z0-9]+)'),
      RegExp(r'name="sesskey"\s+value="([A-Za-z0-9]+)"'),
      RegExp(r'[?&]sesskey=([A-Za-z0-9]+)'),
    ];

    for (final patron in patrones) {
      final coincidencia = patron.firstMatch(html);
      final valor = coincidencia?.group(1)?.trim();
      if (valor != null && valor.isNotEmpty) {
        return valor;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.sessionService,
      builder: (context, _) {
        final conectado = widget.sessionService.isConnected;
        final caducada = widget.sessionService.isExpired;
        final enAulaCiclos =
            _urlActual.contains(SessionService.aulaCiclosDomain);
        final enPortalEducamos =
            _urlActual.contains('educamosclm.castillalamancha.es');

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Barra de navegación y URL editable tipo píldora (#0D0F12)
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: AppTheme.sunkenPillDecoration(),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _puedeIrAtras
                          ? () => _webViewController?.goBack()
                          : null,
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16,
                        color: _puedeIrAtras
                            ? AppColors.textPrimary
                            : AppColors.textSecondary.withValues(alpha: 0.35),
                      ),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Atrás',
                    ),
                    IconButton(
                      onPressed: _puedeIrAdelante
                          ? () => _webViewController?.goForward()
                          : null,
                      icon: Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                        color: _puedeIrAdelante
                            ? AppColors.textPrimary
                            : AppColors.textSecondary.withValues(alpha: 0.35),
                      ),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Adelante',
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _urlActual.startsWith('https')
                          ? Icons.lock_rounded
                          : Icons.language_rounded,
                      size: 14.5,
                      color: AppColors.neonMint,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: TextField(
                        controller: _urlController,
                        onSubmitted: (valor) {
                          widget.service.abrirEnAulaWeb(
                            url: valor,
                            titulo: 'Navegación manual',
                          );
                          _cargarUrl(valor);
                        },
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.go,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontFamily: 'monospace',
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                          hintText: 'https://...',
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        widget.service.abrirEnAulaWeb(
                          url: SessionService.aulaVirtualHomeUrl,
                          titulo: 'Mis Cursos · Aula Ciclos CLM',
                        );
                        _cargarUrl(SessionService.aulaVirtualHomeUrl);
                      },
                      icon: const Icon(
                        Icons.home_outlined,
                        size: 18,
                        color: AppColors.textPrimary,
                      ),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Inicio Mis Cursos',
                    ),
                    IconButton(
                      onPressed: () {
                        if (_cargandoPagina) {
                          _webViewController?.stopLoading();
                          setState(() => _cargandoPagina = false);
                        } else {
                          _webViewController?.reload();
                        }
                      },
                      icon: Icon(
                        _cargandoPagina
                            ? Icons.close_rounded
                            : Icons.refresh_rounded,
                        size: 18,
                        color: AppColors.textPrimary,
                      ),
                      visualDensity: VisualDensity.compact,
                      tooltip: _cargandoPagina ? 'Detener' : 'Recargar',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Accesos rápidos: Mis Cursos (Ciclos 26/27) y Portal EducamosCLM
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _QuickPortalChip(
                      label: 'Mis Cursos (Ciclos)',
                      icon: Icons.school_outlined,
                      isSelected: enAulaCiclos,
                      onTap: () {
                        widget.service.abrirEnAulaWeb(
                          url: SessionService.aulaVirtualHomeUrl,
                          titulo: 'Mis Cursos · Aula Ciclos CLM',
                        );
                        _cargarUrl(SessionService.aulaVirtualHomeUrl);
                      },
                    ),
                    const SizedBox(width: 8),
                    _QuickPortalChip(
                      label: 'Portal EducamosCLM',
                      icon: Icons.account_balance_outlined,
                      isSelected: enPortalEducamos,
                      onTap: () {
                        widget.service.abrirEnAulaWeb(
                          url: SessionService.educamosPortalUrl,
                          titulo: 'Portal Principal · EducamosCLM',
                        );
                        _cargarUrl(SessionService.educamosPortalUrl);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Estado de captura de sesión MoodleSession + sesskey
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: AppTheme.elevatedCardDecoration(
                  highlightNeon: conectado,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: conectado
                            ? AppColors.neonMint
                            : (caducada
                                ? AppColors.amberWarning
                                : AppColors.textSecondary),
                        shape: BoxShape.circle,
                        boxShadow: (conectado || caducada)
                            ? [
                                BoxShadow(
                                  color: (conectado
                                          ? AppColors.neonMint
                                          : AppColors.amberWarning)
                                      .withValues(alpha: 0.6),
                                  blurRadius: 7,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        conectado
                            ? 'Sesión activa · sesskey ${widget.sessionService.sesskeyMasked}'
                            : (caducada
                                ? 'Sesión caducada · Completa el acceso SSO en Cerbero JCCM'
                                : 'Inicia sesión SSO (Cerbero JCCM) para conectar tu Aula Virtual'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: conectado
                              ? AppColors.textPrimary
                              : (caducada
                                  ? AppColors.amberWarning
                                  : AppColors.textSecondary),
                          fontSize: 12,
                          fontWeight: (conectado || caducada)
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (conectado)
                      const Icon(
                        Icons.verified_rounded,
                        color: AppColors.neonMint,
                        size: 17,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Contenedor principal del navegador InAppWebView
              Expanded(
                child: Container(
                  decoration: AppTheme.elevatedCardDecoration(),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      if (_soportaWebViewNativo &&
                          _cargandoPagina &&
                          _progresoCarga < 1.0)
                        LinearProgressIndicator(
                          value: _progresoCarga > 0 ? _progresoCarga : null,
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
                      Expanded(
                        child: _soportaWebViewNativo
                            ? InAppWebView(
                                initialUrlRequest: URLRequest(
                                  url: WebUri(_urlActual),
                                ),
                                initialSettings: InAppWebViewSettings(
                                  javaScriptEnabled: true,
                                  domStorageEnabled: true,
                                  thirdPartyCookiesEnabled: true,
                                  supportMultipleWindows: true,
                                  javaScriptCanOpenWindowsAutomatically: true,
                                  sharedCookiesEnabled: true,
                                  allowsBackForwardNavigationGestures: true,
                                  mediaPlaybackRequiresUserGesture: false,
                                  useOnDownloadStart: true,
                                ),
                                onWebViewCreated: (controller) {
                                  _webViewController = controller;
                                  final pendiente =
                                      widget.service.urlAulaWebActiva;
                                  if (pendiente.isNotEmpty &&
                                      pendiente != _urlActual) {
                                    _cargarUrl(pendiente);
                                  }
                                },
                                onCreateWindow: (
                                  controller,
                                  createWindowAction,
                                ) async {
                                  final request = createWindowAction.request;
                                  debugPrint(
                                    '[EduAICLM][WebView] Interceptada apertura de nueva ventana (target="_blank"): ${request.url}',
                                  );
                                  if (request.url != null) {
                                    await controller.loadUrl(
                                      urlRequest: request,
                                    );
                                  }
                                  return false;
                                },
                                onLoadStart: (controller, url) {
                                  if (!mounted) return;
                                  final uri = url != null
                                      ? Uri.tryParse(url.toString())
                                      : null;
                                  if (SessionService.isCerberoSsoUrl(uri)) {
                                    widget.sessionService.markSessionExpired(
                                      reason:
                                          'Redirección en curso a Cerbero JCCM',
                                    );
                                  }
                                  setState(() {
                                    _cargandoPagina = true;
                                    if (url != null) {
                                      _actualizarTextoUrl(url.toString());
                                    }
                                  });
                                },
                                onProgressChanged: (controller, progress) {
                                  if (!mounted) return;
                                  setState(() {
                                    _progresoCarga = progress / 100.0;
                                    if (progress == 100) {
                                      _cargandoPagina = false;
                                    }
                                  });
                                },
                                onLoadStop: (controller, url) async {
                                  if (!mounted) return;
                                  setState(() {
                                    _cargandoPagina = false;
                                    if (url != null) {
                                      _actualizarTextoUrl(url.toString());
                                    }
                                  });
                                  await _actualizarEstadoHistorial();
                                  await _verificarYCapturarSesion(
                                    controller,
                                    url,
                                  );
                                },
                                onReceivedError: (controller, request, error) {
                                  debugPrint(
                                    '[EduAICLM][WebView Error] URL: ${request.url} | '
                                    'Tipo: ${error.type} | '
                                    'Descripción: ${error.description} | '
                                    'MainFrame: ${request.isForMainFrame}',
                                  );
                                  if (request.isForMainFrame ?? true) {
                                    if (!mounted) return;
                                    setState(() => _cargandoPagina = false);
                                  }
                                },
                                onReceivedHttpError: (
                                  controller,
                                  request,
                                  errorResponse,
                                ) {
                                  debugPrint(
                                    '[EduAICLM][WebView HTTP Error] URL: ${request.url} | '
                                    'Status: ${errorResponse.statusCode} ${errorResponse.reasonPhrase ?? ''} | '
                                    'MainFrame: ${request.isForMainFrame}',
                                  );
                                  final code = errorResponse.statusCode ?? 0;
                                  final reqUri = Uri.tryParse(
                                    request.url.toString(),
                                  );
                                  if ((request.isForMainFrame ?? true) &&
                                      (code == 401 || code == 403) &&
                                      SessionService.isAulaCiclosUrl(reqUri)) {
                                    widget.sessionService.markSessionExpired(
                                      reason:
                                          'HTTP $code en ${request.url}',
                                    );
                                  }
                                },
                              )
                            : _FallbackWebViewPreview(url: _urlActual),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickPortalChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _QuickPortalChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          gradient: isSelected ? AppColors.primaryGradient : null,
          color: isSelected ? null : AppColors.sunkenSurface,
          borderRadius: BorderRadius.circular(AppColors.pillRadius),
          border: isSelected
              ? null
              : Border.all(
                  color: AppColors.cardBorder.withValues(alpha: 0.75),
                ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14.5,
              color:
                  isSelected ? AppColors.textPrimary : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Vista de respaldo limpia utilizada únicamente en entornos de test sin motor nativo.
class _FallbackWebViewPreview extends StatelessWidget {
  final String url;

  const _FallbackWebViewPreview({required this.url});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.language_rounded,
              color: AppColors.neonMint,
              size: 40,
            ),
            const SizedBox(height: 12),
            const Text(
              'Navegador Aula Ciclos CLM',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              url,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
