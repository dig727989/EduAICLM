# EduAICLM — Aula Virtual Inteligente para Ciclos Formativos

**EduAICLM** es una aplicación móvil multiplataforma (**Android** e **iOS**) desarrollada en **Flutter** que conecta directamente con el Aula Virtual de Formación Profesional de EducamosCLM (`https://aulasciclos2627.castillalamancha.es`) e integra un **Asistente de Inteligencia Artificial** para consultar asignaturas, entregas pendientes y apuntes en lenguaje natural.

---

## 1. Qué es EduAICLM y qué problema resuelve

En el día a día de un estudiante de Formación Profesional, revisar qué prácticas están pendientes, en qué tema se subió un PDF o cuándo cierra una entrega obliga a entrar repetidamente por navegador web, autenticarse en el portal institucional y abrir asignatura por asignatura y bloque por bloque.

**EduAICLM** resuelve esa fricción unificando toda la experiencia académica en una sola aplicación móvil rápida, oscura y pensada para el teléfono:

- **Bandeja unificada de entregas y apuntes:** reúne en un vistazo todas las tareas evaluables (indicando claramente cuáles están pendientes y cuáles ya se han enviado) y todos los recursos didácticos de cada bloque o unidad de trabajo.
- **Asistente de IA contextual:** permite preguntar en español natural (*"¿Qué entregas me faltan esta semana?"*, *"¿Dónde están los apuntes del Tema 3?"*, *"Planifícame el estudio de hoy"*) obteniendo respuestas basadas exclusivamente en los datos reales del alumno junto con **tarjetas clicables**.
- **Acceso directo con un toque:** pulsar cualquier tarea, apunte o tarjeta recomendada por la IA abre directamente su página exacta dentro del navegador integrado ya autenticado, listo para entregar la práctica o descargar el archivo sin volver a iniciar sesión.

---

## 2. Cómo funciona por dentro (Arquitectura sin servidor propio)

La aplicación funciona de forma **100 % autónoma en el dispositivo del alumno**, sin servidores intermedios que almacenen credenciales ni datos académicos de terceros:

```mermaid
flowchart LR
    A["Alumno en App"] --> B["Aula Web (InAppWebView)\nSSO Cerbero JCCM"]
    B -->|"Captura nativa\nMoodleSession + sesskey"| C["SessionService"]
    C --> D["MoodleScraperService\n(Lotes paralelos 4x)"]
    D -->|"Transacción Batch"| E[("SQLite Local\nDatabaseService")]
    E --> F["Vistas Asignaturas,\nTareas y Apuntes"]
    E -->|"JSON compacto"| G["AiAssistantService\n(Gemini API)"]
    G -->|"Tarjetas clicables"| B
```

### Autenticación nativa sin guardar contraseñas
- El alumno inicia sesión directamente en la pestaña **Aula Web** mediante `flutter_inappwebview`, pasando por la pasarela oficial **SSO Cerbero JCCM** (`cerbero.jccm.es`) igual que haría en cualquier navegador.
- La app **jamás pide ni guarda el usuario o la contraseña**. Cuando el navegador interno accede a `aulasciclos2627.castillalamancha.es`, `SessionService` lee de forma nativa la cookie `HttpOnly` `MoodleSession` (a través de `CookieManager` en Android y `WKHTTPCookieStore` en iOS, sin depender de `document.cookie`) y extrae el token de sesión `sesskey`.
- Si la sesión caduca o el servidor redirige de nuevo a `cerbero.jccm.es`, la cabecera pasa automáticamente a estado **Sesión caducada** en ámbar y muestra un aviso discreto con el botón **Reconectar**.

### Extracción optimizada de datos en paralelo
- `MoodleScraperService` utiliza una única conexión HTTP persistente (`keep-alive`) por sincronización y procesa las asignaturas en **lotes paralelos de 4 en 4** (`Future.wait`).
- Para cubrir **todos los temas y bloques** de cada módulo (y no solo el bloque *General*), lanza simultáneamente por asignatura:
  1. `/mod/assign/index.php?id=<courseId>`: tabla completa de tareas entregables con su bloque/tema, fecha límite y estado real de entrega (*Enviado para calificar* frente a *Sin entrega*).
  2. `/course/resources.php?id=<courseId>`: listado completo de apuntes, PDFs, carpetas, páginas, libros y enlaces de todas las unidades.
  3. Endpoint interno AJAX `core_courseformat_get_state` y eventos del calendario (`core_calendar_get_action_events_by_timesort`) para completar cuestionarios (`mod/quiz`) y fechas de cierre, usando el recorrido por páginas `section=N` únicamente como respaldo si un curso devuelve cero elementos.
- Durante la sincronización la interfaz **nunca se bloquea**: una barra lineal verde neón muestra el avance en tiempo real (*"Sincronizando 3/8 asignaturas..."*) y las listas se refrescan progresivamente al terminar cada lote.

### Caché local en SQLite y Modo Presentación
- `DatabaseService` guarda cursos, tareas y apuntes en una base de datos local **SQLite** (`sqflite`) empleando operaciones por lotes (`txn.batch()`) dentro de una sola transacción atómica.
- Al abrir la aplicación, los datos se cargan al instante desde SQLite incluso sin cobertura.
- Al pulsar sobre el avatar superior se puede activar el interruptor **"Modo Presentación (mantener caché local)"** (guardado en preferencias locales): cuando está activo, bloquea cualquier borrado o sobrescritura de SQLite ante fallos de Internet o caducidad de sesión, garantizando que las listas y el Asistente IA respondan de inmediato durante una demostración en directo.

### Asistente de IA interactivo con salida estructurada
- `AiAssistantService` conecta mediante peticiones REST con el modelo **`gemini-3.5-flash-lite`** de Google Gemini leyendo la clave desde un archivo local `.env`.
- Antes de cada consulta del alumno, construye un JSON compacto de una sola línea con la fecha/hora actual del dispositivo y los registros reales de SQLite (asignaturas, bloques, tareas, estados, fechas y URLs).
- Fuerza salida estructurada (`"responseMimeType": "application/json"`) con un esquema fijo (`mensaje` + `tareas_relacionadas`), lo que permite dibujar debajo de cada respuesta tarjetas interactivas con botón **"Ir a entrega"** o **"Abrir"** que cargan la URL exacta en **Aula Web**.

---

## 3. Diseño e interfaz

La interfaz sigue una estética **Dark UI** diseñada para ofrecer alto contraste, jerarquía clara por elevación y fatiga visual mínima:

- **Superficies oscuras por capas:** fondo principal carbón profundo (`#12151A`), tarjetas elevadas en gris pizarra (`#1E222B` con borde `#2A2F3D` y `BorderRadius 16`) y buscadores o campos de texto hundidos tipo píldora (`#0D0F12`, `BorderRadius 24`).
- **Identidad visual:** degradado diagonal azul índigo (`#5B5FEF`) a cian eléctrico (`#00D2FF`) en banners, avatar, sección activa y pestañas seleccionadas.
- **Acentos semánticos:** verde menta neón (`#3EE08F`) para acciones principales (*Sincronizar*, *Enviar*, *Ir a entrega*, *Reconectar*), línea activa de pestañas y anillos luminosos de tareas pendientes; gris neutro para entregas completadas; y ámbar (`#F59E0B`) para avisos de sesión caducada.
- **Navegación fluida sin recargas:** estructura basada en `IndexedStack` con `RepaintBoundary` y transiciones suaves (`FadeTransition` + `SlideTransition`), manteniendo viva la sesión y la página actual de **Aula Web** al cambiar entre las 4 secciones (*Asistente IA*, *Mis Asignaturas*, *Tareas y Apuntes* y *Aula Web*).

---

## 4. Tecnologías utilizadas y estructura del proyecto

### Stack tecnológico
| Capa | Tecnología / Paquete | Propósito |
| :--- | :--- | :--- |
| Framework UI | **Flutter** & **Dart** (Material 3) | Aplicación nativa compilada para Android e iOS |
| Navegador y SSO | `flutter_inappwebview` | Login SSO en Cerbero JCCM y lectura nativa de cookies `HttpOnly` |
| Red y Scraping | `http` + `html` | Peticiones keep-alive paralelas a AJAX/HTML de Moodle 4.x |
| Persistencia local | `sqflite` + `path` + `shared_preferences` | Caché relacional SQLite en lote y preferencias del Modo Presentación |
| Inteligencia Artificial | **Google Gemini REST API** (`gemini-3.5-flash-lite`) | Respuestas en lenguaje natural con JSON estructurado |
| Configuración e iconos | `flutter_dotenv` + `flutter_launcher_icons` | Carga segura de variables `.env` e iconos adaptativos nativos |

### Mapa de carpetas (`lib/`)
```text
lib/
├── main.dart                          # Punto de entrada asíncrono, carga de .env e inyección raíz
├── theme/
│   ├── app_colors.dart                # Tokens de color Dark UI, degradado azul-cian y radios
│   └── app_theme.dart                 # Configuración global ThemeData y decoraciones de tarjetas
├── models/
│   ├── curso.dart                     # Modelo de asignatura y serialización SQLite
│   ├── tarea.dart                     # Modelo de entrega/cuestionario con bloque, fecha y estado
│   ├── apunte.dart                    # Modelo de apunte/recurso (PDF, carpeta, URL, página, libro)
│   └── mensaje_chat.dart              # Mensajes del chat y elementos de tareas_relacionadas
├── services/
│   ├── session_service.dart           # Gestión reactiva de MoodleSession, sesskey y caducidad
│   ├── moodle_scraper_service.dart    # Extracción paralela por lotes de todos los bloques de Moodle
│   ├── database_service.dart          # Persistencia local SQLite (v2) con escritura batch atómica
│   ├── ai_assistant_service.dart      # Cliente REST de Gemini con contexto compacto desde SQLite
│   └── aula_virtual_service.dart      # Coordinador de estado de UI, filtros, caché y Modo Presentación
├── screens/
│   ├── main_shell_screen.dart         # Cabecera, navegación de 4 secciones, IndexedStack y perfil
│   ├── asistente_ia_screen.dart       # Chat con sugerencias rápidas y tarjetas de acceso directo
│   ├── mis_asignaturas_screen.dart    # Carrusel de módulos y listado filtrado por asignatura
│   ├── tareas_apuntes_screen.dart     # Bandeja global de entregas pendientes y apuntes
│   └── aula_web_screen.dart           # Navegador integrado conectado al Aula Virtual y SSO
└── widgets/
    ├── top_header_bar.dart            # Avatar degradado, buscador píldora e indicador de sesión
    ├── quick_nav_bar.dart             # Botonera rápida de 4 secciones con esquinas redondeadas
    ├── live_sync_progress_bar.dart    # Barra lineal verde neón de sincronización no bloqueante
    ├── session_expired_banner.dart    # Banner ámbar con botón directo "Reconectar"
    ├── resumen_entregas_banner.dart   # Tarjeta resumen con degradado azul-cian y botón "Sincronizar"
    ├── pill_tab_selector.dart         # Selector píldora entre "Tareas Entregables" y "Apuntes"
    ├── anillo_icono_estado.dart       # Anillo circular neón (pendiente) o gris (entregada)
    ├── academic_list_items.dart       # Filas de tareas/apuntes y tarjetas clicables del chat
    ├── detalle_academico_sheets.dart  # Fichas modales de detalle con pulsación larga
    └── dark_shimmer_skeleton.dart     # Efectos skeleton oscuros para cargas iniciales
```

---

## 5. Instalación y puesta en marcha

¿Quieres probar la aplicación en un simulador o instalarla directamente en tu móvil Android o iPhone?  
Consulta la guía paso a paso en **[INSTALACION.md](./INSTALACION.md)**.
