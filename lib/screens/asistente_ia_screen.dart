import 'package:flutter/material.dart';
import '../models/mensaje_chat.dart';
import '../services/aula_virtual_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/academic_list_items.dart';
import '../widgets/detalle_academico_sheets.dart';

/// Vista 1: "Asistente IA"
/// Chat moderno con sugerencias rápidas en píldoras oscuras, tarjetas de respuesta
/// en #1E222B con tarjetas clicables de tareas debajo y barra inferior #0D0F12
/// con botón "Enviar" en verde neón (#3EE08F).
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

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _enviarTexto([String? predefinido]) async {
    final texto = predefinido ?? _inputController.text;
    if (texto.trim().isEmpty) return;

    if (predefinido == null) {
      _inputController.clear();
    }

    await widget.service.enviarMensajeIA(texto);
    if (!mounted) return;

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

  @override
  Widget build(BuildContext context) {
    final filtro = widget.service.busqueda.trim().toLowerCase();
    final mensajes = widget.service.mensajes.where((m) {
      if (filtro.isEmpty) return true;
      final enTexto = m.texto.toLowerCase().contains(filtro);
      final enTareas = m.tareasSugeridas.any(
        (t) =>
            t.titulo.toLowerCase().contains(filtro) ||
            t.asignaturaCodigo.toLowerCase().contains(filtro),
      );
      return enTexto || enTareas;
    }).toList();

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
                onTap: () => _enviarTexto(sugerencia),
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

        // Historial del chat con respuestas IA y tarjetas de tareas
        Expanded(
          child: mensajes.isEmpty
              ? const Center(
                  child: Text(
                    'No hay mensajes que coincidan con la búsqueda.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : ListView.separated(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: mensajes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final msg = mensajes[index];
                    if (msg.esUsuario) {
                      return _UserMessageBubble(mensaje: msg);
                    }
                    return _AiMessageSection(
                      mensaje: msg,
                      service: widget.service,
                    );
                  },
                ),
        ),

        // Barra inferior para escribir: píldora #0D0F12 con botón "Enviar" en #3EE08F
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 5, 6, 5),
              decoration: AppTheme.sunkenPillDecoration(),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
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
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 36,
                    child: ElevatedButton.icon(
                      onPressed: _enviarTexto,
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
                      icon: const Icon(Icons.send_rounded, size: 15),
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
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.textPrimary,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'Asistente EduAI · 2º DAM',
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

        // Tarjetas clicables de tareas debajo de la respuesta IA
        if (mensaje.tareasSugeridas.isNotEmpty) ...[
          const SizedBox(height: 10),
          ...mensaje.tareasSugeridas.map(
            (tarea) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ChatTaskCard(
                tarea: tarea,
                onCardTap: () => DetalleAcademicoSheets.mostrarDetalleTarea(
                  context,
                  tarea: tarea,
                  service: service,
                ),
                onIrAEntrega: () {
                  service.abrirEnAulaWeb(
                    url: tarea.urlEntrega,
                    titulo: '${tarea.asignaturaCodigo} · ${tarea.titulo}',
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
