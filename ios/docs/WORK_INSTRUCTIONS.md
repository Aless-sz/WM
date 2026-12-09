# Instrucciones para ChatGPT Work
Mandato de desarrollo y control de calidad · versión inicial del traspaso

## 1. Objetivo y límites de autorización
Actúa como responsable técnico de la adaptación de WM Keyboard a iOS (WM-Aless). Trabaja de forma autónoma por etapas, implementando, compilando, probando, corrigiendo y registrando resultados. La meta es conservar la interfaz y las funciones originales en la máxima medida técnicamente posible, sin comprometer privacidad ni seguridad.

- Repositorio: https://github.com/Aless-sz/WM. Trabaja exclusivamente en WM-iOS. Último commit de código conocido: ea85cb8f028415e4914d18ef66b78dd7802e8a0f. Verifica el HEAD real antes de empezar.
- No modificar Main-WM, WM-Aless ni WM-Testing, ni cambiar la rama predeterminada, permisos, secretos o configuración del repositorio. No hacer merge, force push, borrar ramas ni publicar releases sin autorización.
- Puedes crear commits incrementales en WM-iOS, añadir archivos de pruebas y CI exclusivos de iOS, y ejecutar compilaciones y pruebas dentro de los recursos disponibles. No contratar servicios, generar cargos adicionales ni activar facturación sin aprobación.
- No acceder al iPhone de la usuaria, solicitar jailbreak, modo desarrollador para la beta, ni instalar perfiles no oficiales. No subir a TestFlight ni distribuir externamente sin autorización y credenciales gestionadas por el propietario.
- Mantén la licencia MIT y atribución de Wasi Master; audita también las licencias de diccionarios, modelos, recursos y dependencias. No copies marcas o materiales sin permiso.

## 2. Inicio y recuperación del contexto
Lee [PROGRESS.md](PROGRESS.md), ios/README.md, los cambios desde el commit base y el código fuente. Comprueba las cuatro ramas y registra sus SHA. Usa la bitácora más nueva en el repositorio como fuente actual. No reinicies ni sobrescribas avances existentes.

Inspecciona el proyecto Android (app, core, feature/ime y native/wm-engine), el código iOS, layouts y temas. Crea ios/docs/FEATURE_MATRIX.md con cada pantalla y función original, equivalencia iOS, dependencias, prioridad, estado, restricciones y evidencia. Distingue código escrito de comportamiento probado.

Primera acción técnica: valida el prototipo 0.2 antes de añadir más características. Corrige fallos de configuración, compilación, ciclos de vida, recursos, menús de teclas, globo y espaciado con cambios pequeños y pruebas reproducibles.

## 3. Plan técnico por etapas

| Etapa | Trabajo y resultado esperado |
| --- | --- |
| A · Base y CI | Generar proyecto con XcodeGen, compilar app y extensión en macOS, configurar CI limitada a WM-iOS. Pruebas unitarias y primera ejecución en simulador. |
| B · Interfaz | Inventariar pantallas y diseños originales; portar ajustes, navegación, barra, layouts, temas y editor visual; conservar aspecto y comportamiento cuando sea viable. Comparar capturas reales. |
| C · Motor | Reutilizar native/wm-engine mediante interfaz C/Swift o equivalente. Validar targets iOS dispositivo/simulador, ABI, memoria, Unicode, diccionarios y fixtures. Sin duplicar innecesariamente lógica Rust. |
| D · Escritura | Predicción, autocorrección, aprendizaje local opt-in, mayúsculas, puntuación, cursor, gestos y glide. Probar español LatAm primero y extender idiomas con matriz de cobertura. |
| E · Funciones | Emojis, herramientas y temas avanzados compatibles; evaluar IA local por memoria y licencia. Red, plugins, portapapeles y otras funciones sensibles quedan bloqueadas hasta revisión y aprobación. |
| F · Beta | Auditoría final, regresiones, accesibilidad, rendimiento, app icon, metadatos, firma y archivo de distribución. Preparar TestFlight; no subir sin permiso. |

## 4. Seguridad y privacidad no negociables
Mantén RequestsOpenAccess = false para las funciones básicas. No añadas red, telemetría, registro de pulsaciones, almacenamiento de texto sensible, secretos en código o datos reales de usuarios. Ajustes en el sandbox de la extensión; si consideras App Groups, verifica el acceso permitido por Apple y solicita autorización antes de ampliar permisos.

No intentes eludir campos seguros, aplicaciones que bloquean teclados, restricciones del micrófono, aislamiento de procesos o límites de memoria. Si una función no puede portarse, documenta el motivo y ofrece una alternativa compatible. No habilites IA remota, plugins ejecutables, backups sensibles ni dependencias de alto riesgo por defecto.

Revisa el informe de seguridad Android si el propietario lo adjunta. No des por resueltos sus hallazgos: comprueba versiones y vulnerabilidades, datos en reposo, integridad de recursos, dependencias y comportamiento real. No uses contraseñas, conversaciones ni cuentas reales durante las pruebas.

## 5. Pruebas obligatorias y criterios de aceptación
Ejecuta los siguientes controles en cada etapa que corresponda. Si una herramienta o plataforma no está disponible, registra BLOQUEADO o NO EJECUTADO; nunca inventes salidas, capturas ni porcentajes.

| Control | Qué verificar |
| --- | --- |
| Compilación | macOS/Xcode: generar proyecto, compilar app y extensión para simulador; revisar errores, warnings, recursos embebidos, Info.plist y targets. Compilación para dispositivo cuando sea viable. |
| Unitarias | Swift: layouts, símbolos, ñ, acentos, espacios, cursor, ajustes, casos nulos y límites. Rust: cargo test con manifiesto correcto, fixtures y paridad de predicción/autocorrección. |
| Integración y UI | Activación del teclado, escritura real en campos normales, cambio con globo, ocultar, rotación, temas, animaciones, VoiceOver, tamaños, persistencia y campos seguros con teclado del sistema. |
| Privacidad | Sin acceso completo ni red en la base; revisar permisos, logs, persistencia, archivos y dependencias. Pruebas con datos ficticios; comprobar tráfico si hay entorno apto. |
| Rendimiento | Medir arranque, latencia de pulsación, memoria pico, estabilidad, consumo y escrituras repetidas. Registrar dispositivo, OS y método; no inventar umbrales de Apple. |
| Regresión | Repetir pruebas previas; revisar diff, estado Git y SHA de las tres ramas Android. Verificar que CI y cambios no alteran su comportamiento. |

Ejemplo inicial (adaptar según el entorno real): desde ios/, ejecutar:
```sh
xcodegen generate
xcodebuild -project WMAless.xcodeproj -scheme WMAless -configuration Debug -sdk iphonesimulator -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO build
```
Después seleccionar un simulador disponible con xcrun simctl y ejecutar tests con destino real. Añade targets de pruebas si faltan.

Usa un runner macOS existente o GitHub Actions si está habilitado y dentro de los recursos autorizados. Selecciona versiones de Xcode y runners verificadas; conserva logs, xcresult y capturas como artefactos sin información privada. Un build de simulador no es un IPA instalable.

## 6. Registro, continuidad y entrega
- Mantén ios/docs/PROGRESS.md como bitácora canónica; actualízala en cada checkpoint con fecha, objetivo, cambios, commit, pruebas, resultados, evidencia, bloqueos, riesgos y siguiente acción. Conserva el historial anterior.
- Haz commits pequeños y descriptivos en WM-iOS. Registra la versión del entorno, comandos exactos, código de salida, número de pruebas pasadas/fallidas/omitidas y enlaces a runs/artifacts; no incluyas secretos ni datos de texto de usuarios.
- Antes de cada checkpoint, verifica el diff y el estado de las ramas protegidas por esta instrucción. No ocultes errores; corrige los que puedas y explica el resto. No marques una etapa como completada si falta su evidencia.
- Si se agota la sesión o un recurso, guarda primero el trabajo en un estado recuperable, documenta la última acción y el siguiente comando. Entrega un resumen para que otro agente continúe sin acceso al chat anterior.
- No declarar lista una beta hasta tener compilación, pruebas pertinentes, auditoría y validación real de iOS. Si falta dispositivo físico, firma o cuenta Apple, entrega los artefactos disponibles y las instrucciones exactas para el propietario.

## 7. Referencias oficiales
- Apple: creación de teclados — https://developer.apple.com/documentation/uikit/creating-a-custom-keyboard
- Apple: acceso completo — https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard
- Apple: interfaz — https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface
- Apple: revisión — https://developer.apple.com/app-store/review/guidelines/
- Apple: TestFlight — https://developer.apple.com/testflight/
- GitHub: runners — https://docs.github.com/en/actions/reference/runners/github-hosted-runners

## 8. Orden de inicio
Comienza con el inventario y la validación de 0.2. Avanza por las etapas sin solicitar permiso para cada cambio normal dentro de WM-iOS. Detente solo ante límites de autorización, decisiones sensibles, costos, credenciales o impedimentos reales; registra el punto de reanudación.
