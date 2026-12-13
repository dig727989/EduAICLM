import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'screens/main_shell_screen.dart';
import 'services/aula_virtual_service.dart';
import 'services/session_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint('[EduAICLM] Aviso cargando .env: $e');
  }
  runApp(const EduAiClmApp());
}

/// Punto de entrada raíz de la aplicación EduAICLM.
class EduAiClmApp extends StatefulWidget {
  final SessionService? sessionService;

  const EduAiClmApp({
    super.key,
    this.sessionService,
  });

  @override
  State<EduAiClmApp> createState() => _EduAiClmAppState();
}

class _EduAiClmAppState extends State<EduAiClmApp> {
  late final AulaVirtualService _aulaService;
  late final SessionService _sessionService;

  @override
  void initState() {
    super.initState();
    _sessionService = widget.sessionService ?? SessionService.instance;
    _aulaService = AulaVirtualService(sessionService: _sessionService);
    _aulaService.inicializar();
  }

  @override
  void dispose() {
    _aulaService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EduAICLM',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: MainShellScreen(
        service: _aulaService,
        sessionService: _sessionService,
      ),
    );
  }
}
