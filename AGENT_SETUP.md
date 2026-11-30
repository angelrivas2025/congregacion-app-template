# AGENT_SETUP — Configuración de nueva congregación

Este repositorio es una **plantilla base** de la app de gestión territorial.
No contiene claves de API ni datos de ninguna congregación. Sigue estas
reglas para adaptarla a una nueva congregación sin tocar lógica de negocio.

## Reglas para el agente

1. **Lee SOLO este archivo** y los archivos listados abajo. No analices el
   resto del proyecto ni modifiques servicios.
2. **No toques lógica de negocio ni servicios existentes.** Solo reemplaza
   identificadores y configuración inicial.
3. Todos los cambios de identidad deben quedar en los archivos listados.

## Archivos a editar (identidad)

1. `pubspec.yaml`
   - `name:` → slug de la congregación (ej: `congregacion_ejemplo`).
   - `description:` → descripción de la congregación.
2. `android/app/build.gradle.kts`
   - `namespace` y `applicationId` → `com.congregacion.<slug>`.
   - Alias/contraseñas del keystore → valores de la nueva congregación
     (o usa `key.properties`).
3. `android/app/src/main/AndroidManifest.xml`
   - `android:label` → nombre visible de la app.
4. `lib/config/congregacion_config.dart`
   - `nombre`, `slug`, `packageName`, `latInicial`, `lngInicial`,
     `bboxMapbox`, `ciudad`, `estado`, `pais`, `regionPoi`.

## Renombrado de paquete (imports)

El nombre de paquete `araucaria_sur` aparece en imports
(`package:araucaria_sur/...`). Reemplázalo por el nuevo slug en todos los
archivos Dart (búsqueda y reemplazo global). También actualiza
`android/app/src/main/kotlin/.../MainActivity.kt` si corresponde.

## Dónde colocar credenciales (NO versionar)

Crea una carpeta `config_privada/` (ya está en `.gitignore`) y coloca ahí:

- `google-services.json` (Android) → copiar a `android/app/google-services.json`
  y `android/app/src/profile/google-services.json`.
- `firebase_options.dart` → copiar a `lib/firebase_options.dart` y/o
  `lib/core/config/firebase_options.dart`.
- `.firebaserc` → raíz del proyecto.
- `app_secrets.dart` (APIs: Mapbox, Gemini, Groq, Algolia) →
  `lib/core/config/app_secrets.dart` (usa `app_secrets.dart.template` como
  base).

Alternativa: ejecutar `flutterfire configure` con la cuenta de la
congregación para generar `firebase_options.dart` y `google-services.json`.

## Flujo rápido para una nueva congregación

1. Clonar la plantilla:
   ```powershell
   git clone --depth 1 https://github.com/<org>/congregacion-app-template.git D:\congregacion_nueva
   cd D:\congregacion_nueva
   git remote remove origin
   ```
2. Ejecutar en OpenCode:
   > "Lee únicamente `AGENT_SETUP.md` y aplica los cambios de identidad
   > para la congregación '[NOMBRE]' (paquete `com.congregacion.[slug]`,
   > coordenadas iniciales `[LAT, LNG]`). No analices otros archivos ni
   > modifiques servicios."
3. Cuando la congregación cree su cuenta de Google/Firebase:
   - `firebase login --reauth` con la cuenta de esa congregación.
   - `flutterfire configure` apuntando al proyecto nuevo.
   - Colocar las claves en `config_privada/` y copiarlas a sus rutas.

## Verificación

- `flutter analyze` no debe reportar errores de importación.
- `flutter build apk --debug` debe compilar (con credenciales configuradas).
- No debe haber claves reales en el repositorio.
