# WM-Aless iOS — prototipo 0.1

Base Android: 8fec63065cfb119b59cfb3848b82443821103695. Licencia MIT original (../LICENSE).
Solo código inicial, no compilado ni probado en iOS. No es un port completo.

Incluye contenedor SwiftUI y extensión UIKit, layout español latinoamericano original, letras, símbolos, mayúsculas, variantes de caracteres, tema claro/oscuro y gesto de ocultar. No solicita acceso completo ni implementa red.

Pendiente: interfaz completa y ajustes originales, puente C/Swift con wm-engine, diccionarios, predicción, autocorrección, escritura por deslizamiento, temas avanzados, idiomas, emoji y herramientas compatibles. No incorporar plugins ejecutables, llama.cpp ni funciones sensibles hasta revisar los hallazgos de seguridad y restricciones de Apple.

En macOS con Xcode y XcodeGen: desde la raíz, ejecutar cd ios && xcodegen generate. Luego xcodebuild -project WMAless.xcodeproj -scheme WMAless -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build. Validar en simulador y dispositivo antes de firmar y distribuir con TestFlight. Los identificadores de paquete son provisionales. No hay IPA verificado.
