# Guía paso a paso (para personas sin experiencia)

Esta guía te lleva desde cero hasta tener la app funcionando en tu
congregación. Está pensada para **Windows** (si usas Mac/Linux, los
comandos son equivalentes).

> **Regla de oro:** no borres ni modifiques archivos que no entiendas.
> Si algo falla, vuelve a este documento y repite el paso.

---

## 0. Qué vas a necesitar (y cuánto cuesta)

- Una computadora con Windows 10/11, macOS o Linux.
- Conexión a internet.
- Una cuenta de Google (Gmail) para Firebase y GitHub.
- Tiempo: ~2-3 horas la primera vez.

Todo el software que usamos es **gratuito**.

---

## 1. Instalar el entorno de desarrollo

### 1.1 Instalar Git
1. Ve a https://git-scm.com/download/win y descarga el instalador.
2. Ejecútalo con las opciones por defecto (Next → Next → Install).
3. Abre **PowerShell** (búscalo en el menú Inicio) y escribe:
   ```powershell
   git --version
   ```
   Debe mostrar algo como `git version 2.x.x`. Si no, reinicia la PC.

### 1.2 Instalar Flutter
1. Ve a https://docs.flutter.dev/get-started/install/windows
2. Descarga el SDK (archivo `.zip`).
3. Extrae en `C:\flutter` (no en `Program Files`).
4. Agrega `C:\flutter\bin` al **PATH** del sistema:
   - Busca "Variables de entorno" en el menú Inicio.
   - En "Variables del sistema" → `Path` → Editar → Nuevo → `C:\flutter\bin`.
5. Abre una **nueva** PowerShell y ejecuta:
   ```powershell
   flutter --version
   flutter doctor
   ```
   `flutter doctor` te dirá qué falta. Corrige lo que indique (Android Studio,
   licencias, etc.).

### 1.3 Instalar Android Studio (para compilar APK)
1. Descarga desde https://developer.android.com/studio
2. Instálalo con opciones por defecto.
3. Abre Android Studio → More Actions → SDK Manager → instala
   "Android SDK Platform" y "Android SDK Build-Tools".
4. Acepta licencias:
   ```powershell
   flutter doctor --android-licenses
   ```
   (presiona `y` a todo).

### 1.4 Instalar OpenCode (tu asistente de IA)
OpenCode es la herramienta que te ayudará a configurar todo sin saber
programar.

1. Ve a https://opencode.ai (o el sitio oficial de OpenCode) y descarga el
   instalador para tu sistema.
2. Instálalo con opciones por defecto.
3. Abre OpenCode y verifica que inicia correctamente.
   - Si te pide una API key, sigue las instrucciones en pantalla (puedes
     usar un proveedor gratuito).

> **Alternativa (Claude Code):** si prefieres Claude Code, instálalo con
> `npm install -g @anthropic-ai/claude-code` (requiere Node.js). Pero
> OpenCode es el recomendado para este proyecto.

### 1.5 Instalar Node.js (para Firebase CLI)
1. Descarga desde https://nodejs.org (versión LTS).
2. Instala con opciones por defecto.
3. Verifica:
   ```powershell
   node --version
   npm --version
   ```

### 1.6 Instalar Firebase CLI
```powershell
npm install -g firebase-tools
firebase --version
firebase login
```
Se abrirá el navegador: inicia sesión con la cuenta de Google de la
congregación.

---

## 2. Crear tu proyecto desde la plantilla

1. Ve al repositorio plantilla:
   https://github.com/angelrivas2025/congregacion-app-template
2. Haz clic en el botón verde **"Use this template"** → **"Create a new
   repository"**.
3. Ponle un nombre (ej: `congregacion-mi-ciudad`), déjalo **Privado**.
4. Haz clic en **Create repository**.
5. En tu PC, abre PowerShell y clona:
   ```powershell
   cd D:\
   git clone https://github.com/TU_USUARIO/congregacion-mi-ciudad.git
   cd congregacion-mi-ciudad
   git remote remove origin
   ```

---

## 3. Prompt para preparar el entorno (OpenCode)

Abre OpenCode en la carpeta del proyecto y pega este prompt exacto:

> **Prompt 1 — Preparar entorno:**
> ```
> Lee únicamente AGENT_SETUP.md y PASO-A-PASO-BEGINNER.md.
> Prepara el entorno de desarrollo para esta congregación:
> 1. Copia lib/core/config/app_secrets.dart.example a
>    lib/core/config/app_secrets.dart y reemplaza los valores PLACEHOLDER
>    con valores vacíos (strings vacíos) para que compile.
> 2. Copia lib/core/constants/firebase_config.dart a una versión con
>    placeholders si no existe.
> 3. Ejecuta flutter pub get.
> 4. Ejecuta flutter analyze y dime solo los errores (no warnings).
> 5. No modifiques servicios ni lógica de negocio.
> ```

OpenCode instalará las dependencias y te dirá si falta algo.

---

## 4. Configurar Firebase (tu base de datos)

### 4.1 Crear proyecto Firebase
1. Ve a https://console.firebase.google.com
2. Clic en **"Agregar proyecto"**.
3. Nombre del proyecto: el de tu congregación.
4. Desactiva Google Analytics (opcional) → Crear proyecto.

### 4.2 Activar servicios
En el menú izquierdo de Firebase Console:
- **Authentication** → Comenzar → habilita "Correo/contraseña" y "Anónimo".
- **Firestore Database** → Crear base de datos → modo producción → ubicación
  (elige la más cercana, ej: `southamerica-east1`).
- **Storage** (opcional) → Comenzar.

### 4.3 Vincular tu app con Firebase
En PowerShell, dentro de la carpeta del proyecto:
```powershell
firebase login --reauth
flutterfire configure
```
- Selecciona el proyecto que creaste.
- Selecciona las plataformas: Android y Web (y iOS si aplica).
- Esto genera `firebase_options.dart` y `google-services.json` automáticamente.

### 4.4 Copiar credenciales a su lugar
```powershell
# Copia los archivos generados (flutterfire ya los coloca, pero verifica)
# Android:
Copy-Item android\app\google-services.json android\app\src\profile\google-services.json -Force
```

### 4.5 Reglas de Firestore
En Firebase Console → Firestore → Reglas, pega el contenido de
`firestore.rules` del proyecto y publica.

---

## 5. Personalizar la identidad de tu congregación

Abre OpenCode y pega este prompt:

> **Prompt 2 — Identidad:**
> ```
> Lee únicamente AGENT_SETUP.md.
> Aplica los cambios de identidad para la congregación "[NOMBRE]" con:
> - slug: [slug_sin_espacios] (ej: mi_ciudad)
> - package: com.congregacion.[slug]
> - coordenadas iniciales: [LAT, LNG]
> - ciudad: [CIUDAD], estado: [ESTADO], país: [PAIS]
> Edita solo: pubspec.yaml, android/app/build.gradle.kts,
> android/app/src/main/AndroidManifest.xml y lib/config/congregacion_config.dart.
> También reemplaza "araucaria_sur" por "[slug]" en los imports package: de
> todos los archivos Dart.
> No modifiques servicios ni lógica de negocio.
> ```

Reemplaza los valores entre corchetes con los de tu congregación.

---

## 6. Prompt para iniciar el programa (ejecutar la app)

### 6.1 En el navegador (más fácil para empezar)
```powershell
cd D:\congregacion-mi-ciudad
flutter run -d chrome
```
Se abrirá la app en Chrome. La primera compilación tarda varios minutos.

### 6.2 En un celular Android (por cable USB)
1. Activa "Opciones de desarrollador" y "Depuración USB" en tu celular.
2. Conecta el celular por USB.
3. Verifica que Flutter lo detecte:
   ```powershell
   flutter devices
   ```
4. Ejecuta:
   ```powershell
   flutter run
   ```

### 6.3 Prompt para OpenCode (si algo no compila)
> **Prompt 3 — Corregir compilación:**
> ```
> El comando flutter run falló con este error:
> [PEGA AQUÍ EL ERROR COMPLETO]
> Corrige únicamente el problema de compilación sin tocar servicios ni
> lógica de negocio. Explica qué cambiaste.
> ```

---

## 7. Compilar el APK para distribuir

Cuando todo funcione, genera el APK de release:
```powershell
flutter build apk --release
```
El archivo queda en:
`build\app\outputs\flutter-apk\app-release.apk`

Envíalo a los publicadores por WhatsApp/Drive. Ellos lo instalan tocando
el archivo (deben permitir "instalar apps de origen desconocido").

---

## 8. Actualizar la app en el futuro

Cuando la plantilla reciba mejoras:
```powershell
cd D:\congregacion-mi-ciudad
git remote add template https://github.com/angelrivas2025/congregacion-app-template.git
git fetch template
git merge template/main --allow-unrelated-histories
```
Si hay conflictos, pide ayuda a OpenCode con el error.

---

## 9. Problemas comunes y soluciones

| Problema | Solución |
|---|---|
| `flutter` no se reconoce | Agrega `C:\flutter\bin` al PATH y reinicia PowerShell. |
| `firebase` no se reconoce | `npm install -g firebase-tools` y reinicia. |
| Error de licencias Android | `flutter doctor --android-licenses` y acepta todo. |
| App no conecta a Firebase | Verifica que `google-services.json` esté en `android/app/`. |
| Error "MissingPluginException" | Ejecuta `flutter clean` y luego `flutter run`. |
| Pantalla en blanco | Revisa la consola del navegador (F12) y copia el error a OpenCode. |

---

## 10. Resumen de prompts para OpenCode

1. **Preparar entorno:** (Prompt 1 arriba)
2. **Identidad:** (Prompt 2 arriba)
3. **Corregir compilación:** (Prompt 3 arriba)
4. **Pregunta general:** "Lee AGENT_SETUP.md y respóndeme: [tu pregunta]"

> **Recuerda:** siempre dile a OpenCode que lea solo `AGENT_SETUP.md` y los
> archivos necesarios. Así gastas menos tokens y evitas que modifique cosas
> que no debe.

---

*Documento creado para congregaciones que usan la plantilla
`congregacion-app-template`. Mantén este archivo actualizado si cambias
el flujo.*