import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Estados posibles de la sesión del alumno frente al Aula Virtual.
enum SessionStatus {
  disconnected,
  connected,
  expired,
}

/// Servicio global encargado de almacenar y exponer las credenciales de sesión
/// capturadas nativamente desde el Aula Virtual de Ciclos Formativos (CLM).
class SessionService extends ChangeNotifier {
  static final SessionService instance = SessionService._internal();

  factory SessionService() => instance;

  SessionService._internal();

  /// Constructor auxiliar para instancias aisladas en tests.
  @visibleForTesting
  SessionService.forTesting();

  /// Dominios y rutas oficiales del Aula Virtual de Ciclos, SSO Cerbero y EducamosCLM.
  static const String aulaCiclosDomain = 'aulasciclos2627.castillalamancha.es';
  static const String cerberoSsoDomain = 'cerbero.jccm.es';
  static const String aulaVirtualBaseUrl =
      'https://aulasciclos2627.castillalamancha.es';
  static const String aulaVirtualHomeUrl =
      'https://aulasciclos2627.castillalamancha.es/my/courses.php';
  static const String educamosPortalUrl =
      'https://educamosclm.castillalamancha.es/';

  SessionStatus _status = SessionStatus.disconnected;
  String _baseUrl = aulaVirtualBaseUrl;
  String? _moodleSession;
  String? _sesskey;
  DateTime? _ultimaCaptura;
  String? _ultimaUrlCapturada;

  SessionStatus get status => _status;
  String get baseUrl => _baseUrl;
  String? get moodleSession => _moodleSession;
  String? get sesskey => _sesskey;
  DateTime? get ultimaCaptura => _ultimaCaptura;
  String? get ultimaUrlCapturada => _ultimaUrlCapturada;

  /// Devuelve `true` únicamente cuando la sesión está activa y autenticada.
  bool get isConnected =>
      _status == SessionStatus.connected &&
      (_moodleSession != null && _moodleSession!.isNotEmpty) &&
      (_sesskey != null && _sesskey!.isNotEmpty);

  /// Devuelve `true` cuando se ha detectado redirección a `cerbero.jccm.es`
  /// o error de autenticación en el servidor Moodle.
  bool get isExpired => _status == SessionStatus.expired;

  /// Versión enmascarada de `MoodleSession` segura para logs o diagnóstico.
  String? get moodleSessionMasked =>
      _moodleSession != null ? maskToken(_moodleSession!) : null;

  /// Versión enmascarada de `sesskey` segura para logs o diagnóstico.
  String? get sesskeyMasked =>
      _sesskey != null ? maskToken(_sesskey!) : null;

  /// Comprueba si una URL pertenece al dominio `aulasciclos2627.castillalamancha.es`.
  static bool isAulaCiclosUrl(Uri? uri) {
    if (uri == null || uri.host.isEmpty) return false;
    final host = uri.host.toLowerCase();
    return host == aulaCiclosDomain || host.endsWith('.$aulaCiclosDomain');
  }

  /// Comprueba si una URL corresponde al proveedor de identidad SSO `cerbero.jccm.es`.
  static bool isCerberoSsoUrl(Uri? uri) {
    if (uri == null || uri.host.isEmpty) return false;
    final host = uri.host.toLowerCase();
    return host == cerberoSsoDomain || host.endsWith('.$cerberoSsoDomain');
  }

  /// Oculta la parte central de un token sensible por seguridad.
  static String maskToken(String token) {
    final clean = token.trim();
    if (clean.isEmpty) return '****';
    if (clean.length <= 4) {
      return '${clean[0]}***';
    }
    if (clean.length <= 8) {
      return '${clean.substring(0, 2)}****${clean.substring(clean.length - 1)}';
    }
    return '${clean.substring(0, 3)}****${clean.substring(clean.length - 3)}';
  }

  /// Registra o actualiza `MoodleSession`, `sesskey` y `baseUrl`, marcando
  /// la sesión como `connected` y limpiando cualquier estado caducado previo.
  void updateSession({
    required String moodleSession,
    required String sesskey,
    String baseUrl = aulaVirtualBaseUrl,
    String? sourceUrl,
  }) {
    final cleanCookie = moodleSession.trim();
    final cleanSesskey = sesskey.trim();
    final cleanBaseUrl = baseUrl.trim().isEmpty
        ? aulaVirtualBaseUrl
        : baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

    if (cleanCookie.isEmpty || cleanSesskey.isEmpty) return;

    final changed = _status != SessionStatus.connected ||
        _moodleSession != cleanCookie ||
        _sesskey != cleanSesskey ||
        _baseUrl != cleanBaseUrl;

    _status = SessionStatus.connected;
    _baseUrl = cleanBaseUrl;
    _moodleSession = cleanCookie;
    _sesskey = cleanSesskey;
    _ultimaCaptura = DateTime.now();
    _ultimaUrlCapturada = sourceUrl;

    debugPrint(
      '[EduAICLM][SessionService] Sesión capturada correctamente -> '
      'baseUrl: $_baseUrl | '
      'MoodleSession: ${maskToken(cleanCookie)} | '
      'sesskey: ${maskToken(cleanSesskey)}'
      '${sourceUrl != null ? ' | URL: $sourceUrl' : ''}',
    );

    if (changed || _ultimaCaptura != null) {
      notifyListeners();
    }
  }

  /// Marca la sesión como caducada (`SessionStatus.expired`) para activar
  /// el indicador ámbar (#F59E0B) y el banner de reconexión.
  void markSessionExpired({String? reason}) {
    _moodleSession = null;
    _sesskey = null;
    if (_status == SessionStatus.expired) return;
    _status = SessionStatus.expired;
    debugPrint(
      '[EduAICLM][SessionService] Sesión caducada detectada'
      '${reason != null ? ' ($reason)' : ''}.',
    );
    notifyListeners();
  }

  /// Limpia las credenciales almacenadas volviendo al estado inicial sin sesión.
  void clearSession() {
    if (_moodleSession == null &&
        _sesskey == null &&
        _status == SessionStatus.disconnected) {
      return;
    }
    _status = SessionStatus.disconnected;
    _moodleSession = null;
    _sesskey = null;
    _ultimaCaptura = null;
    _ultimaUrlCapturada = null;
    debugPrint('[EduAICLM][SessionService] Sesión desconectada.');
    notifyListeners();
  }

  /// Cabeceras HTTP autenticadas con `MoodleSession` listas para peticiones a Moodle.
  Map<String, String> get authenticatedHeaders {
    if (_moodleSession == null || _moodleSession!.isEmpty) {
      return const {};
    }
    return {
      'Cookie': 'MoodleSession=$_moodleSession',
      'Accept': 'application/json, text/html, */*',
    };
  }

  /// Construye un endpoint relativo sobre la `baseUrl` guardada en la sesión.
  Uri buildEndpoint(String path, [Map<String, dynamic>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$_baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    return uri.replace(
      queryParameters: queryParameters.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
    );
  }

  /// Realiza una petición HTTP GET autenticada usando la sesión capturada.
  Future<http.Response> authenticatedGet(Uri uri) {
    return http.get(uri, headers: authenticatedHeaders);
  }
}
