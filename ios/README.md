# WM-Aless iOS — prototipo 0.2

Base Android: 8fec63065cfb119b59cfb3848b82443821103695. Licencia MIT original (../LICENSE).
Solo código inicial, no compilado ni probado en iOS. No es un port completo.

Incluye contenedor SwiftUI y extensión UIKit, layout español latinoamericano original, letras, símbolos, mayúsculas, variantes de caracteres, tema claro/oscuro y gesto de ocultar. No solicita acceso completo ni implementa red.

0.2: ajustes propios de la extensión (no compartidos con la app), cuatro colores de acento, forma de teclas, animación de pulsación opcional, controles de cursor y espacio tras punto/coma limitado al final del texto con contexto disponible. Aún no se ha comprobado el comportamiento real en iOS.

Pendiente: interfaz completa y ajustes originales, puente C/Swift con wm-engine, diccionarios, predicción, autocorrección, escritura por deslizamiento, temas avanzados, idiomas, emoji y herramientas compatibles. No incorporar plugins ejecutables, llama.cpp ni funciones sensibles hasta revisar los hallazgos de seguridad y restricciones de Apple.

En macOS con Xcode y XcodeGen: desde la raíz, ejecutar cd ios && xcodegen generate. Luego xcodebuild -project WMAless.xcodeproj -scheme WMAless -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build. Validar en simulador y dispositivo antes de firmar y distribuir con TestFlight. Los identificadores de paquete son provisionales. No hay IPA verificado.

## Continuidad del desarrollo

Antes de modificar código, leer [las instrucciones para Work](docs/WORK_INSTRUCTIONS.md) y [la bitácora de avances](docs/PROGRESS.md). Actualizar la bitácora después de cada checkpoint. Trabajar exclusivamente en WM-iOS.
