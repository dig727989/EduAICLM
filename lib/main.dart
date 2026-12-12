import 'package:flutter/material.dart';
import 'screens/main_shell_screen.dart';
import 'services/aula_virtual_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EduAiClmApp());
}

/// Punto de entrada raíz de la aplicación EduAICLM.
class EduAiClmApp extends StatefulWidget {
  const EduAiClmApp({super.key});

  @override
  State<EduAiClmApp> createState() => _EduAiClmAppState();
}

class _EduAiClmAppState extends State<EduAiClmApp> {
  late final AulaVirtualService _aulaService;

  @override
  void initState() {
    super.initState();
    _aulaService = AulaVirtualService();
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
      home: MainShellScreen(service: _aulaService),
    );
  }
}
