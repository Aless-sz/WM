# Revisión estática UIKit / SwiftUI · WM-iOS

13 de diciembre de 2026. Base: `e4dd358`. Revisión manual de targets, APIs,
accesibilidad y ciclo de vida; ni compilación Apple ni ejecución UIKit.
No cambia SDK, permisos, runner, disponibilidad ni ramas Android.

## Targets y compilación

- [project.yml](../project.yml): deployment iOS 16 y modo Swift 5. La app contiene
  `App/**` y cinco fuentes compartidas (idioma, política de sugerencias, tema,
  galería y códec v2). La extensión contiene `Keyboard/**` más dos modelos
  deliberadamente compartidos (calculadora, entradas personales). No incorpora
  `App/WMDraft*` ni `App/WMAI*` a la extensión. XCTest está en un bundle separado,
  no en el target app/teclado. Todos los símbolos compartidos usados por las
  pantallas revisadas están en sus targets según las declaraciones estáticas.
- Se cotejaron las familias de API del corte: NavigationStack/NavigationLink,
  FocusState, propiedades AppStorage, Form/Picker, FileDocument y
  fileImporter/exporter, animaciones UIKit/Core Animation, UIButton.Configuration,
  UIAction y accessibilityCustomActions. No se identificó un uso inequívoco de una
  API posterior a iOS 16. Esto no sustituye typecheck del SDK, selección real de
  sobrecargas, disponibilidad de SDK/Xcode, enlace/nib ni inspección del bundle.
- En [KeyboardViewController.swift](../Keyboard/KeyboardViewController.swift) y su
  plist se conservan UIKit público, contenedor privado, la barrera de AMOLED
  `DEBUG && targetEnvironment(simulator)` y el globo del sistema; no se agrega
  acceso completo, datos compartidos ni permisos. Para Debug/Release/ABI, aplicar
  P0 de la [matriz iOS](IOS_VALIDATION_MATRIX.md). Swift en Linux con
  `-frontend -parse` constata sintaxis, no imports ni tipos UIKit/SwiftUI.

## Hallazgos y correcciones

| Superficie | Hallazgo estático | Respuesta |
| --- | --- | --- |
| Cambio de selección/campo | `selectionDidChange` antes solo descartaba candidatos glide: una predicción corriente y controles dependientes de rasgos podían quedar con el estado anterior hasta otro evento de texto/aparición. | Al empezar el cambio se descartan el popup y los resultados temporales; al concluir se comprueban de nuevo los rasgos usados por la interfaz y, si cambian, se vuelve a dibujar sin consultar contexto de texto. Si no cambian, se borran sugerencias sin formar un token. |
| Flechas de cursor de la barra principal | La petición pública de mover el cursor dependía de que el host notificase a tiempo una invalidación. | Se termina la interacción de popup/glide y se retiran predicciones antes del movimiento local. No se agrega lectura o escritura del documento. `test32ToolbarCursorClearsStaleSuggestions` verifica chip obsoleto, valor idéntico justo después de la flecha e inserción posterior en la posición ficticia esperada. |
| Panel Herramientas tras ocultar | Al desaparecer se reiniciaba el modelo de carpetas, pero `viewWillAppear` podía conservar sus vistas viejas en un controlador reutilizado. | Redibujar una caja que sigue abierta al reaparecer; no se modifica la carpeta persistida. |

## Riesgos pendientes en macOS

- **Activación y foco (P0):** reproducir `test19` antes de cualquier prueba de
  teclado; revisar disparo real de `Will/DidChange`, callbacks de hosts SwiftUI,
  UITextField, UITextView y WebKit y el cambio de rasgos sin `textDidChange`.
  Verificar restauración del idioma, campos separados y que la extensión no
  reciba ni retenga candidatos durante contraseña, URL o correo. La prueba 32
  verifica la flecha local, no sustituye las transiciones entre campos.
- **Accesibilidad (P1):** targets claros para flechas, iconos y galería; variantes
  tienen acción alternativa y modal AX. Pendiente demostrar retorno de foco al
  cerrar panel, tamaño táctil de teclas y segunda barra en 14 Pro, alcance con
  VoiceOver/Switch Control y truncamiento de fuentes grandes. La anchura nominal
  no prueba recortes ni hit testing real. `test31` utiliza un botón interactivo y
  `test32` cursor; ninguna se ejecutó aquí.
- **Ciclo de animación (P1):** ambos callbacks de UIKit y controles nuevos se
  revisaron junto a `WMPanelReveal` y `WMAlternatesPopup`. La revelación cancela
  máscaras al redibujar/rotar, Reduce Motion se respeta al abrir, y el cierre
  decora solo una capa neutra. Pendiente verificar cambio de Reduce Motion con
  popup ya abierto, foco al interrumpir animación y pivote de botones de la
  segunda barra (el pivote de reserva no es evidencia de paridad Android).
- **SwiftUI (P2):** borradores y RGBA permanecen vistas de la app; no hay acción
  de aplicar RGBA v2 o de activar borrador. Editor, selector y vista previa
  necesitan SDK y pruebas de cancelación/segunda presentación/retorno de foco; el
  selector no certifica archivo local. No confundir un análisis de targets
  y sintaxis con comprobación de retención en SwiftUI.

### Complemento · 13 de diciembre, base 16d5de7

Revisión estática de referencias propias entre los 30 archivos App, 30 Keyboard y 2 UITests de la base: cero declaraciones internas sin resolver en el cotejo. Los dos Info.plist parsean y se comprobó la presencia de los recursos externos declarados (`es_latam.wmlayout.json`, `apache-2.0.txt`) en el commit y en el sparse checkout aplicable. El nuevo botón decorativo queda en el directorio Keyboard, incluido por XcodeGen solo en la extensión; su política geométrica está en el archivo que ya usa la suite Linux. Esto no es un typecheck contra UIKit, ni valida disponibilidad SDK, SwiftUI, enlace ni foco real.

[Alternativos](../Keyboard/WMAlternatesPopup.swift): los botones y el Escape solo actúan sobre su overlay vigente. Un cierre interactivo de la sesión de accesibilidad solicita devolver el foco con [layoutChanged](https://developer.apple.com/documentation/uikit/uiaccessibility/notification/layoutchanged) si la tecla sigue en la misma ventana y dentro del teclado. Una cancelación de sesión por sistema no solicita foco. Ver comprobación VoiceOver/Switch Control en la [matriz iOS](IOS_VALIDATION_MATRIX.md).
