import 'package:edu_ai_clm/main.dart';
import 'package:edu_ai_clm/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Navegación completa por las 4 secciones de EduAICLM', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const EduAiClmApp());

    // Verifica fondo principal #12151A y vista inicial "Asistente IA"
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, AppColors.scaffoldBackground);
    expect(find.text('Asistente IA'), findsOneWidget);
    expect(find.text('Enviar'), findsOneWidget);
    expect(find.text('Ir a entrega'), findsWidgets);

    // Cambiar a "Mis Asignaturas"
    await tester.tap(find.text('Mis Asignaturas'));
    await tester.pumpAndSettle();
    expect(find.text('Módulos 2º DAM'), findsOneWidget);

    // Cambiar a "Tareas y Apuntes"
    await tester.tap(find.text('Tareas y Apuntes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tareas Entregables'), findsWidgets);
    expect(find.textContaining('Apuntes'), findsWidgets);

    // Cambiar a "Aula Web"
    await tester.tap(find.text('Aula Web'));
    await tester.pumpAndSettle();
    expect(find.text('Contenedor Integrado EducamosCLM'), findsOneWidget);
  });
}
