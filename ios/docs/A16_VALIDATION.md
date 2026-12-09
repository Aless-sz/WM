# ARM64 e iPhone 14 Pro

La CI estándar de repositorio público compila ARM64 en un Mac M1 para simulador y para iPhone sin firma, por separado, y comprueba con `lipo`, `vtool` y `nm` el CPU, plataforma y función Rust. No crea un binario autorizado para instalar, no ejecuta un iPhone real y no mide el A16. [Runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) · [Targets Rust iOS](https://doc.rust-lang.org/rustc/platform-support/apple-ios.html).

Protocolo futuro, solo con permiso para instalación local y dispositivo:

1. Registrar modelo [iPhone 14 Pro/A16](https://support.apple.com/es-cl/111849), versión de iOS, build, estado térmico y batería. Trabajar en la pantalla ficticia de prueba, sin conexión y sin acceso completo.
2. Medir proceso de extensión con [Instruments](https://developer.apple.com/documentation/xcode/gathering-information-about-memory-use), no solo app contenedora. Comparar OFF/OFF, sugerencias, corrección y ambas por separado. Registrar primer arranque y primera consulta tras reinicio, luego al menos 100 interacciones por variante, p50/p95 y máximo para consulta ABI y toque → sugerencia. Solo números y etiquetas, nada de texto tecleado.
3. Medir huella inicial, pico, memoria sostenida y ausencia de terminación al cambiar de campo, ocultar, rotar y reabrir. Revisar [jetsam](https://developer.apple.com/documentation/xcode/identifying-high-memory-use-with-jetsam-event-reports) si iOS termina la extensión. El tamaño del archivo de diccionario no es la huella real y no se supone un límite universal de iOS.
4. Umbral de ingeniería orientativo, no límite de Apple: p95 de UI sin bloquear un frame (16,7 ms a 60 Hz; medir a frecuencia alta aparte); conservar baseline sin red ni registros de escritura.
