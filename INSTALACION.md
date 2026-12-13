# Guía de Instalación y Ejecución — EduAICLM

Esta guía explica paso a paso cómo configurar, ejecutar y compilar **EduAICLM** desde cero en cualquier ordenador, tanto en emuladores de desarrollo como instalada de forma independiente en teléfonos físicos **Android** e **iPhone (iOS)**.

---

## 1. Requisitos previos

Asegúrate de tener instaladas las siguientes herramientas según tu sistema operativo:

- **Flutter SDK** (versión `3.22` o superior, con Dart `>= 3.2`): [Guía oficial de instalación de Flutter](https://docs.flutter.dev/get-started/install).
- **Git**: para clonar el repositorio.
- **Para compilar en Android** *(Windows, macOS o Linux)*:
  - **Android Studio** con *Android SDK*, *Android SDK Command-line Tools* y *Platform-Tools* instalados.
  - Aceptar las licencias de Android ejecutando una vez:
    ```bash
    flutter doctor --android-licenses
    ```
- **Para compilar en iOS / iPhone** *(exclusivo en ordenadores macOS)*:
  - **Xcode** instalado desde el Mac App Store.
  - Herramientas de línea de comandos y **CocoaPods**:
    ```bash
    sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
    sudo xcodebuild -runFirstLaunch
    brew install cocoapods
    ```

Puedes comprobar que tu entorno está listo ejecutando:

```bash
flutter doctor
```

---

## 2. Configuración inicial y clave API de Gemini

### Paso 1: Clonar el proyecto e instalar dependencias

```bash
git clone <URL_DEL_REPOSITORIO>
cd EduAICLM
flutter pub get
```

### Paso 2: Crear el archivo `.env` con tu clave de Gemini

La aplicación carga la clave de la API de Gemini desde un archivo `.env` situado en la **raíz del proyecto** (este archivo está incluido en `.gitignore` para que tu clave privada nunca se suba a Git).

Crea un archivo llamado exactamente `.env` en la carpeta raíz `EduAICLM/` con el siguiente contenido:

```env
GEMINI_API_KEY=TU_CLAVE_DE_GOOGLE_AI_STUDIO
```

> **Cómo conseguir una clave gratuita en Google AI Studio:**
> 1. Accede a [Google AI Studio (aistudio.google.com)](https://aistudio.google.com/) con tu cuenta de Google.
> 2. Pulsa en **Get API key** → **Create API key**.
> 3. Copia la clave generada y pégala después de `GEMINI_API_KEY=` en tu archivo `.env`, sin comillas ni espacios adicionales.

---

## 3. Cómo ejecutar en desarrollo (emuladores y simuladores)

### Preparar dependencias nativas de iOS (solo la primera vez en macOS)

```bash
cd ios && pod install && cd ..
```

### Listar los dispositivos disponibles

Abre primero un emulador Android (desde *Android Studio → Device Manager*) o el simulador de iOS (`open -a Simulator` en macOS) y comprueba su identificador con:

```bash
flutter devices
```

### Lanzar la aplicación en modo desarrollo

- Si solo tienes un emulador o simulador abierto:
  ```bash
  flutter run
  ```
- Si tienes varios dispositivos activos a la vez, indica el ID que mostró `flutter devices`:
  ```bash
  flutter run -d <ID_DEL_DISPOSITIVO>
  ```

---

## 4. Cómo compilar e instalar en móviles físicos (`--release`)

Compilar en modo **`--release`** instala una versión optimizada y autónoma en tu teléfono: podrás desconectar el cable USB y abrir **EduAICLM** desde su icono como cualquier otra app instalada.

### Opción A: Teléfono físico Android

#### 1. Generar un archivo instalable `.apk` (para compartir o instalar manualmente)
```bash
flutter build apk --release
```
El archivo resultante quedará guardado en:
```text
build/app/outputs/flutter-apk/app-release.apk
```
Solo tienes que enviarlo a tu móvil Android y abrirlo para instalarlo.

#### 2. Instalar directamente por cable USB
1. En tu móvil Android, activa las **Opciones para desarrolladores** (pulsando 7 veces sobre *Número de compilación* en *Ajustes → Información del teléfono*) y activa la **Depuración por USB**.
2. Conecta el móvil por cable al ordenador y acepta la ventana de confianza en la pantalla del teléfono.
3. Compila e instala directamente con:
   ```bash
   flutter build apk --release
   flutter install --release
   ```
   *(O bien ejecuta directamente `flutter run --release` con el móvil seleccionado).*

---

### Opción B: iPhone físico (iOS, desde un Mac)

1. **Activar el Modo Desarrollador en el iPhone** *(iOS 16 o superior)*:
   - Conecta el iPhone al Mac por cable y desbloquéalo (pulsa *Confiar en este ordenador*).
   - En el iPhone ve a **Ajustes → Privacidad y seguridad → Modo Desarrollador**, actívalo y reinicia el teléfono si te lo solicita.

2. **Configurar la firma en Xcode**:
   - Abre el proyecto de iOS en Xcode:
     ```bash
     open ios/Runner.xcworkspace
     ```
   - En el panel izquierdo selecciona **Runner**, entra en la pestaña **Signing & Capabilities** y marca **Automatically manage signing**.
   - En **Team**, selecciona tu cuenta de Apple ID (puedes añadir una cuenta gratuita desde *Xcode → Settings → Accounts*).
   - En **Bundle Identifier**, escribe un identificador único (por ejemplo, `es.tuusuario.eduaiclm`) si el predeterminado ya está registrado.

3. **Compilar e instalar en modo independiente**:
   ```bash
   flutter run --release
   ```

4. **Autorizar el certificado de desarrollador en el iPhone** *(solo la primera vez con cuenta gratuita)*:
   - Si al tocar el icono de **EduAICLM** iOS indica *Desarrollador no confiable*, abre en tu iPhone:  
     **Ajustes → General → VPN y gestión de dispositivos**
   - Pulsa sobre tu correo de **App de desarrollador** y confirma **Confiar**. A partir de ese momento podrás abrir la app sin cable.

---

## 5. Solución rápida de problemas frecuentes

| Problema | Causa habitual | Solución rápida |
| :--- | :--- | :--- |
| **El Asistente IA indica que falta `GEMINI_API_KEY` o falla al arrancar `.env`** | El archivo `.env` no existe en la raíz, se guardó como `.env.txt` o se añadió después de compilar sin reiniciar la app. | Verifica que el archivo se llame exactamente `.env` en la raíz del proyecto, contenga `GEMINI_API_KEY=...` y detén y vuelve a lanzar `flutter run` (un *Hot Reload* no recarga nuevos assets). |
| **Errores extraños de compilación en Gradle o CocoaPods tras actualizar paquetes** | Caché intermedia desincronizada tras cambiar dependencias o iconos. | Ejecuta en la raíz:<br>`flutter clean && flutter pub get`<br>*(En macOS/iOS añade después: `cd ios && pod install && cd ..`)*. |
| **En iPhone no deja abrir la app o falla el despliegue desde Xcode** | Falta activar el *Modo Desarrollador* o confiar en el certificado personal de Apple ID. | Revisa *Ajustes → Privacidad y seguridad → Modo Desarrollador* y autoriza tu perfil en *Ajustes → General → VPN y gestión de dispositivos*. |
| **Aparece el aviso ámbar "Sesión caducada" al pulsar Sincronizar** | La sesión temporal de Moodle / SSO Cerbero JCCM ha expirado por inactividad. | Pulsa el botón verde neón **Reconectar** del banner superior (o entra en la pestaña **Aula Web**), completa el acceso en `cerbero.jccm.es` y, cuando la cabecera muestre **Conectado**, vuelve a pulsar **Sincronizar**. |
| **Vas a presentar la app en un aula con mala conexión Wi-Fi** | Cortes de red o caducidad de sesión durante la demostración. | Sincroniza tus asignaturas previamente con buena conexión, pulsa en el **avatar superior izquierdo** y activa **"Modo Presentación (mantener caché local)"**. Así SQLite quedará blindado y tanto las listas como el Asistente IA responderán al instante. |
