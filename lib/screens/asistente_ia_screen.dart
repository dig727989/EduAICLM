import 'package:flutter/material.dart';
import '../models/mensaje_chat.dart';
import '../services/aula_virtual_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/academic_list_items.dart';

/// Vista 1: "Asistente IA"
/// Conectada con Gemini (`gemini-3.5-flash-lite`) y la caché SQLite.
/// Muestra `mensaje` dentro de una tarjeta #1E222B y renderiza debajo
/// `tareas_relacionadas` como tarjetas clicables que abren directamente su URL
/// en "Aula Web".
class AsistenteIaScreen extends StatefulWidget {
  final AulaVirtualService service;

  const AsistenteIaScreen({
    super.key,
    required this.service,
  });

  @override
  State<AsistenteIaScreen> createState() => _AsistenteIaScreenState();
}

class _AsistenteIaScreenState extends State<AsistenteIaScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  double _ultimoBottomInset = 0.0;

  @override
  void initState() {
    super.initState();
    _inputFocusNode.addListener(() {
      if (_inputFocusNode.hasFocus) {
        _desplazarAlFinal();
      }
    });
  }

  @override
  void dispose() {
    _inputFocusNode.dispose();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _desplazarAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _enviarTexto([String? predefinido]) async {
    if (widget.service.consultandoIA) return;

    final texto = predefinido ?? _inputController.text;
    if (texto.trim().isEmpty) return;

    if (predefinido == null) {
      _inputController.clear();
    }

    _desplazarAlFinal();
    await widget.service.enviarMensajeIA(texto);
    if (!mounted) return;
    _desplazarAlFinal();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    if (bottomInset > _ultimoBottomInset) {
      _desplazarAlFinal();
    }
    _ultimoBottomInset = bottomInset;

    final service = widget.service;
    final consultando = service.consultandoIA;
    final filtro = service.busqueda.trim().toLowerCase();

    final mensajes = service.mensajes.where((m) {
      if (filtro.isEmpty) return true;
      final enTexto = m.texto.toLowerCase().contains(filtro);
      final enRelacionadas = m.tareasRelacionadas.any(
        (t) =>
            t.titulo.toLowerCase().contains(filtro) ||
            t.asignatura.toLowerCase().contains(filtro),
      );
      return enTexto || enRelacionadas;
    }).toList();

    final totalElementos = mensajes.length + (consultando ? 1 : 0);

    return Column(
      children: [
        // Sugerencias rápidas en píldoras oscuras (#0D0F12)
        SizedBox(
          height: 38,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: AulaVirtualService.sugerenciasRapidasIA.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final sugerencia = AulaVirtualService.sugerenciasRapidasIA[index];
              return InkWell(
                onTap: consultando ? null : () => _enviarTexto(sugerencia),
                borderRadius: BorderRadius.circular(AppColors.pillRadius),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: AppTheme.sunkenPillDecoration(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 13.5,
                        color: AppColors.neonMint,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        sugerencia,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),

        // Historial del chat con respuestas IA y tarjetas clicables
        Expanded(
          child: totalElementos == 0
              ? const Center(
                  child: Text(
                    'No hay mensajes que coincidan con la búsqueda.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : ListView.separated(
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: totalElementos,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    if (consultando && index == mensajes.length) {
                      return const _AiTypingCard();
                    }
                    final msg = mensajes[index];
                    if (msg.esUsuario) {
                      return _UserMessageBubble(mensaje: msg);
                    }
                    return _AiMessageSection(
                      mensaje: msg,
                      service: service,
                    );
                  },
                ),
        ),

        // Barra inferior para escribir: píldora #0D0F12 con botón "Enviar" en #3EE08F
        SafeArea(
          top: false,
          bottom: bottomInset == 0,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              6,
              16,
              bottomInset > 0 ? 8 : 12,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 5, 6, 5),
              decoration: AppTheme.sunkenPillDecoration(),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      focusNode: _inputFocusNode,
                      enabled: !consultando,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _enviarTexto(),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13.5,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Pregunta sobre tus entregas o apuntes...',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 36,
                    child: ElevatedButton.icon(
                      onPressed: consultando ? null : _enviarTexto,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.neonMint,
                        foregroundColor: AppColors.onNeonMint,
                        disabledBackgroundColor:
                            AppColors.neonMint.withValues(alpha: 0.55),
                        disabledForegroundColor: AppColors.onNeonMint,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppColors.pillRadius),
                        ),
                        elevation: 0,
                      ),
                      icon: consultando
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.onNeonMint,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 15),
                      label: const Text(
                        'Enviar',
                        style: TextStyle(
                          color: AppColors.onNeonMint,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AiTypingCard extends StatelessWidget {
  const _AiTypingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: AppTheme.elevatedCardDecoration(),
      child: const Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.neonMint,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Consultando a Gemini con tus datos de SQLite...',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UserMessageBubble extends StatelessWidget {
  final MensajeChat mensaje;

  const _UserMessageBubble({required this.mensaje});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
          decoration: const BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                mensaje.texto,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                mensaje.hora,
                style: TextStyle(
                  color: AppColors.textPrimary.withValues(alpha: 0.75),
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiMessageSection extends StatelessWidget {
  final MensajeChat mensaje;
  final AulaVirtualService service;

  const _AiMessageSection({
    required this.mensaje,
    required this.service,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Tarjeta principal de respuesta IA en #1E222B con borde #2A2F3D
        Container(
          padding: const EdgeInsets.all(15),
          decoration: AppTheme.elevatedCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.primaryGradient,
                    ),
                    child: Icon(
                      mensaje.esError
                          ? Icons.info_outline_rounded
                          : Icons.auto_awesome_rounded,
                      color: AppColors.textPrimary,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'Asistente EduAI · Gemini',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    mensaje.hora,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                mensaje.texto,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),

        // Tarjetas clicables de `tareas_relacionadas` debajo de la respuesta IA
        if (mensaje.tareasRelacionadas.isNotEmpty) ...[
          const SizedBox(height: 10),
          ...mensaje.tareasRelacionadas.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ChatTaskCard(
                item: item,
                onOpenInWebView: () {
                  service.abrirEnAulaWeb(
                    url: item.url,
                    titulo: '${item.codigoAsignatura} · ${item.titulo}',
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}
