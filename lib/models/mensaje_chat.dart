import 'tarea.dart';

/// Modelo que representa un mensaje en la conversación con el Asistente IA.
class MensajeChat {
  final String id;
  final String texto;
  final bool esUsuario;
  final String hora;
  final List<Tarea> tareasSugeridas;

  const MensajeChat({
    required this.id,
    required this.texto,
    required this.esUsuario,
    required this.hora,
    this.tareasSugeridas = const [],
  });
}
