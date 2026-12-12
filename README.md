# EduAICLM

Aplicación móvil en **Flutter** con arquitectura limpia para gestionar asignaturas, apuntes y entregas del Aula Virtual **EducamosCLM** integrada con un **Asistente de IA**.

## Arquitectura del Proyecto

```text
lib/
├── main.dart
├── theme/
│   ├── app_colors.dart           # Paleta Dark UI (#12151A, #1E222B, #0D0F12, #3EE08F) y degradado (#5B5FEF -> #00D2FF)
│   └── app_theme.dart            # ThemeData Material 3 y decoraciones reutilizables
├── models/
│   ├── curso.dart                # Modelo Curso (asignaturas 2º DAM)
│   ├── tarea.dart                # Modelo Tarea (entregas pendientes y calificadas)
│   ├── apunte.dart               # Modelo Apunte (recursos, unidades y puntos clave)
│   └── mensaje_chat.dart         # Modelo MensajeChat (respuestas IA con tarjetas de tareas)
├── services/
│   └── aula_virtual_service.dart # Estado reactivo, sincronización, filtros y motor contextual IA
├── screens/
│   ├── main_shell_screen.dart    # Contenedor principal con cabecera y navegación rápida
│   ├── asistente_ia_screen.dart  # Chat IA con píldoras rápidas y tarjetas clicables "Ir a entrega"
│   ├── mis_asignaturas_screen.dart # Filtro por módulos de desarrollo + entregas y apuntes
│   ├── tareas_apuntes_screen.dart  # Bandeja unificada con banner "Sincronizar" y pestañas píldora
│   └── aula_web_screen.dart      # Contenedor preparado para WebView de EducamosCLM
└── widgets/
    ├── top_header_bar.dart       # Avatar degradado, buscador píldora #0D0F12 y punto de sesión #3EE08F
    ├── quick_nav_bar.dart        # 4 botones cuadrados (BorderRadius 14)
    ├── resumen_entregas_banner.dart # Banner azul-cian con botón "Sincronizar" en verde neón
    ├── pill_tab_selector.dart    # Pestañas píldora con línea inferior activa #3EE08F
    ├── anillo_icono_estado.dart  # Icono circular con anillo neón (pendiente) o gris (entregada)
    ├── academic_list_items.dart  # Filas divididas por #262B36 y tarjetas de tarea del chat
    └── detalle_academico_sheets.dart # Modales de detalle con acción "Abrir tarea"
```

## Ejecución

Si acabas de clonar el repositorio y necesitas generar las carpetas nativas de plataforma (`android/`, `ios/`, `web/`, `macos/`):

```bash
flutter create . --project-name edu_ai_clm
flutter pub get
flutter run
```
