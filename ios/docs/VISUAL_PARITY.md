# Paridad visual de WM Keyboard

Referencia Android: [8fec630](https://github.com/Aless-sz/WM/tree/8fec63065cfb119b59cfb3848b82443821103695), solo lectura. La captura privada adjunta corresponde a **Símbolos primarios con fila numérica habilitada** y personalización oscura; no es el tema predeterminado de Android. No se incorpora esa imagen al repositorio.

| Área | Diferencia en la evidencia iOS anterior (48420316466) | Adaptación y comprobación |
| --- | --- | --- |
| Símbolos | La foto iOS mostraba la página extendida, azul oscuro y sin una fila numérica separada. No era una comparación de la misma pantalla. | [BuiltInLayouts](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/language/src/main/java/com/wasimaster/wmkeyboard/core/layout/BuiltInLayouts.kt#L1421-L1531) y [HiddenRowHolds](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/HiddenRowHolds.kt#L23-L66): dígitos, fila de relleno, alternantes, signos y relaciones de ancho. XCTest solicita la página correcta con la fila numérica activa, verifica posiciones y escribe `@` antes de guardar `SYMBOLS`. El globo público de Apple se mantiene cuando iOS lo exige. |
| Geometría y tipografía | Botones más redondos, 19 pt de grosor medio; alternantes no anotados. | [KeyboardScreen](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L34506-L34548): 23sp de texto normal, ~16sp de modo, pista 8.5sp; se adaptan a puntos UIKit. Esquinas 8 y gaps base 5/6 como aproximación normalizada; el alto total, área segura y controles obligatorios de iOS limitan una correspondencia píxel a píxel. El toggle de pistas y los ajustes de dimensiones siguen locales. |
| Herramientas e iconos | Barra de botones rectangulares, SF Symbols. | Círculos de 36 pt inspirados por los 38dp fuente, orden configurable conservado; ToolBox local al inicio. Se reutilizan nueve trazados Material Symbols originales de Android con aviso Apache-2.0. iOS conserva ocultar y cambiar de sistema. Clipboard y control multimedia no se simulan ni se habilitan; calculadora permanece en la app contenedora. |
| Temas | Azul iOS en modificadores, panel oscuro gris; no había una variante negra de WM. | [ThemeSpec](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L1860-L1887): dos familias AMOLED añadidas con fondo, teclas, modificadores y herramientas originales. Lavanda es una muestra configurable, no el valor de fábrica de Pitch black. El editor conserva paletas, formas, contraste y añade color de herramientas independiente. |
| Navegación | Formulario estándar iOS en la app contenedora. | [RootEntries](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/RootEntries.kt#L70-L166): categorías Organización Android, tarjetas agrupadas, buscador, destinos y herramientas reales. La extensión sigue guardando sus propios ajustes, sin App Groups. Inter y Manrope del repositorio, OFL, solo app. |
| Menús y motion | UIMenu nativo para mantener pulsado; animación breve iOS con Reducción de movimiento. | Las pistas y opciones de pulsación larga se portan; el panel flotante propio de Android y su animación/seguimiento táctil aún no son equivalentes. Composición de teclas muertas, fondos importados y otros editores completos siguen pendientes. |

La comparación de entrada se hizo con la captura Android privada y las evidencias reales del run anterior; no se presenta una maqueta como evidencia del nuevo resultado. La captura iOS de símbolos equivalente y la reevaluación de autocorrección, inglés, selector y campos privados esperan CI. Las ramas Android no se modifican.

## Capturas comparables, tamaño 14 Pro

La corrida visual siguiente usa primero iPhone 14 Pro de simulador y verifica tamaño lógico observado por XCTest. [Apple](https://support.apple.com/en-us/111849) indica 1179 × 2556 píxeles para dicho modelo; las capturas se exportan reducidas para entrega y se registra la resolución original. Si se usa otra geometría, se identifica como tal. APP muestra ajustes de la app; LETTERS, SYMBOLS, EMOJI, TOOLBOX y KSETTINGS muestran el teclado o sus propios paneles después de llegar a ellos por interacción real. Una foto en simulador no equivale a un iPhone 14 Pro físico.

El menú alternante ahora está dibujado dentro del teclado y sigue el hold/steer del original; la animación respetará Reducción de movimiento. El editor conserva colores y añade formas independientes de ThemeSpec. No se portan los botones de datos/sistema incompatibles como decoraciones. Quedan la comparación real de la nueva corrida y la lista completa de utilidades compatibles; sin ampliación de permisos.

## Catálogo y nuevos detalles visuales

Los [recursos Android de emoji](https://github.com/Aless-sz/WM/tree/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/assets/emoji) se portan completos para navegación Unicode, incluyendo tonos y formas; la vista recicla celdas y no pretende copiar el dibujo de los emojis del sistema. La animación de entrada sigue [PanelMotion](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/PanelMotion.kt) y el editor usa las funciones de [ThemeSpec](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L428-L439) como referencia de estados presionados, sin afirmar paridad exacta de transiciones o métricas finales antes de captura.

Siguiente refinamiento: RGB opaco por rol siguiendo el selector cromático de Android, con vista previa y contraste, orden de toolbox y buscador interno de emoji. El caso `EMOJISEARCH` prueba texto ficticio; el campo real solo recibe un emoji tras la acción explícita. El visor y las cuatro pruebas pendientes se informarán por ejecución, no se compararán maquetas.

## CI 48434145200 y 48435755704: dimensiones verificadas

El perfil real del simulador fue iPhone 14 Pro, iOS 26.2 (no fallback), PNG nativo 1179 × 2556. La captura disponible muestra la interfaz agrupada de la **app**. No sirve para medir teclado. Aunque el registro de WM-Aless apareció en Ajustes, no apareció un control suyo dentro del área visible tras el cambio; no hubo fotos nuevas de letras, símbolos, emojis o toolbox. No se atribuye causa al motor ni se usa una maqueta para completar la comparación.

## Cierre del perfil iPhone 14 Pro para `b8109d5`

El [último job](https://github.com/Aless-sz/WM/actions/runs/48438177874/job/148782447674) no mostró un control visible de WM-Aless tras el cambio de teclado y no produjo capturas de la extensión. No se completó la comparación actual de letras, símbolos, emoji/búsqueda ni herramientas con Android. El siguiente control visual será una captura del selector y otra de la extensión activa tras una pulsación de prueba, antes de medir geometría o probar los paneles.

### Evidencia de la comparación A/B

[SE 3 actual](https://github.com/Aless-sz/WM/actions/runs/48471983141/job/148898216504): capturas reales de dos escrituras muestran ESP, caracteres secundarios de esquina, teclas redondeadas y globo. Los círculos de la barra se ven sin glifos; la captura no acredita fidelidad de iconos. No se evaluaron símbolos, temas ni otras pantallas del teclado en esta sonda. [14 Pro actual](https://github.com/Aless-sz/WM/actions/runs/48471983141/job/148898216257): la captura final muestra el panel sin teclado ni cursor; no sirve para medir geometría final ni compararlo con Android.

### Validación de barra circular y AMOLED

Se colocaron los círculos detrás de los botones Material mediante vistas hermanas. [El caso AMOLED](https://github.com/Aless-sz/WM/actions/runs/48550295753/job/149165179708) alcanzó fila numérica pero se detuvo intentando reabrir Ajustes; no produjo capturas válidas. No declarar corrección visual ni equivalencia con Android hasta revisar letras y símbolos reales.

### AMOLED: captura no obtenida

El [retest en iPhone 14 Pro](https://github.com/Aless-sz/WM/actions/runs/48560544766/job/149201383013) ejecutó WM-Aless y buscó «Todo negro», pero perdió esa tarjeta en la jerarquía de accesibilidad. No hay capturas comparables de AMOLED con fila numérica en este commit; la solución de capas no se da por verificada visualmente.

### Captura del 10 de diciembre · `639a4a8`

El [caso AMOLED en iPhone 14 Pro/iOS 26.2](https://github.com/Aless-sz/WM/actions/runs/48571704370/job/149241183227) no alcanzó la galería: XCTest agotó el tiempo al consultar el menú de teclados del sistema. La extensión sí inició y registró un primer layout. Sin capturas verificables de letras, símbolos o barra clara; no se afirma render de iconos corregidos, fila numérica ni alternativos en AMOLED. La próxima captura debe separarse del recorrido de la galería y conservar una primera imagen apenas se verifique la extensión en pantalla.

### 10 de diciembre · Resultado del control individual

[El control SE 3](https://github.com/Aless-sz/WM/actions/runs/48597270952) se canceló sin runner macOS y no generó imágenes. Siguen pendientes la captura mínima del teclado actual y la captura AMOLED con fila numérica, iconos y alternativos. El preset de prueba no verifica la galería ni se usa en producción.

### 11 de diciembre · Editor RGB del teclado: colores originales

El selector local de un rol muestra los 15 [colores base de ThemeSpec](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L2270-L2274) y seis [neutros de ColorPicker](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/ColorPicker.kt#L109-L112), en orden del original. Se cotejaron los 21 RGB opacos y la [regresión Swift en Linux](https://github.com/Aless-sz/WM/actions/runs/48880411216/job/150320151671) verificó el orden exacto. La ejecución no prueba el render UIKit. Los controles de contraste y el indicador de selección son de iOS; conserva deslizadores, vista previa y persistencia por rol. No equivale a portar la rueda HSVA, transparencia, Material You ni todas las animaciones.

Validación pendiente: con el iPhone 14 Pro comprobar el desplazamiento, contraste, VoiceOver, selección y efecto sobre una sola superficie; probar tanto claro como AMOLED, y comparar capturas de letras y símbolos con fila numérica, caracteres secundarios e iconos. No hay nuevas capturas ni ejecución macOS de esta revisión. La [transferencia visual entre procesos](ISOLATED_VISUAL_TRANSFER.md) usa códigos v1 en el panel local del teclado; no comparte almacenamiento y su operación en UIKit está pendiente.

### 12 de diciembre · Pivote de paneles y gaps de RGB/AMOLED

- El origen ahora conserva el rectángulo del botón, recorta sus cuatro bordes al panel y usa el centro resultante, como [PanelMotion.kt](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/PanelMotion.kt#L368-L380). Si el botón queda encima, la animación nace en el borde superior, no fuera del panel; hay valores de reserva si no se detecta. Mantiene 190 ms y Reducir movimiento, no retiene capturas o panel saliente. El cierre animado, la máscara recortada y el morph del título de Android no se portan aquí. [Tres regresiones geométricas pasaron en Swift/Linux](https://github.com/Aless-sz/WM/actions/runs/48949663464/job/150553605957). Validar animación/VoiceOver y geometría en 390 pt y paisaje.
- [ColorPicker.kt](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/ColorPicker.kt#L668-L790) tiene rueda, canal alfa, ajedrez de transparencia y entrada hex de 3/6/8 dígitos. iOS tiene RGB opaco, lectura hex y grilla de cinco columnas en lugar de círculos de 32 dp y flujo flexible. Los 21 RGB y su orden coinciden; la interacción y la geometría no.
- [AMOLED en ThemeSpec](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L1860-L1887) fija fondo, tecla, modificador y círculos, pero también chip de sugerencia `#15171B` y popup `#24262C`. UIKit aún carece de roles AMOLED independientes para chip y popup; no declarar paridad. Próxima comparación: capturar letras y símbolos, chips, popup y barra en el mismo 14 Pro, tonos claro y AMOLED, además de verificar contraste y fila. No se realizó una captura en este checkpoint.

### 12 de diciembre · Roles AMOLED y máscara de entrada

- Se portaron `#15171B` en las sugerencias (incluidos candidatos de glide) y `#24262C` en las ventanas de alternativos y su muestra, en ambos AMOLED. [ThemeSpec fijado](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L1865-L1887). Otros temas conservan el color previo. No añade campos al código v1.
- [RevealShape de Android](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/PanelMotion.kt#L448-L455): se aproxima la máscara de entrada redondeada y acotada desde el botón; se retira al terminar/cancelar y no reemplaza una máscara del panel. No se guarda captura de paneles salientes ni se oculta texto vía transiciones persistentes. Sigue pendiente un cierre no basado en capturas.
- El siguiente mapa de [personalización de layouts](LAYOUT_EDITOR_SCOPE.md) propone un editor sobre borrador, sin activar una configuración parcial. Pendientes capturas reales del panel/chips/alternativos AMOLED a 390 pt, reducir movimiento y comprobar animaciones canceladas.

La rueda HSV, brillo, teclado hex local y muestra de opacidad sobre ajedrez siguen [ColorPicker.kt](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/ColorPicker.kt#L668-L790). La opacidad distinta de 100 % queda solo en vista previa, sin guardado ni aplanamiento; v1 es opaco. El teclado hex es parte del panel y no toca el campo anfitrión. Falta validar gesto de rueda/desplazamiento, distribución de swatches, contraste y controles accesibles en dispositivo.

Para comparar capturas, registrar resolución y los puntos visibles del host: Apple [especifica 1179 × 2556 px para el iPhone 14 Pro](https://support.apple.com/es-cl/111849); a escala 3× corresponde a 393 × 852 pt nominales antes de descontar áreas del sistema. Los 390 pt de las fixtures son una aproximación de geometría: no son una medición de la ventana del teclado en ese dispositivo.

[Swift/Linux 220/220](https://github.com/Aless-sz/WM/actions/runs/48954287638/job/150568519216) incluye colores AMOLED, recorte de entrada, HSV/hex y transferencias atómicas. No hay capturas del HEAD ni equivalencia visual verificada todavía.

### 12 de diciembre · Cierre sin reutilizar contenido

Cierre explícito por Volver, Teclado o ABC: después de desmontar el panel se anima durante 140 ms una capa neutra y no interactiva hacia el botón de regreso. Solo conserva rectángulos; no retiene la vista, texto ni captura. Replica el recorte y la aceleración de [PanelMotion.kt](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/PanelMotion.kt#L425-L443), no el contenido saliente del original. Respeta Reducir movimiento; un cierre por privacidad/ocultación no anima. Validar interrupciones y ausencia de capas residuales en el 14 Pro.

El [código visual v2](VISUAL_FORMAT_V2.md) queda como diseño paralelo, sin cambio al formato v1. En el editor RGB un arrastre no persiste cada muestra: se previsualiza y guarda el valor cambiado al soltar; cancelar no escribe. VoiceOver guarda por ajuste discreto. Medir escrituras efectivas y fluidez con Xcode.

[Geometría, contrato de layouts y pruebas Linux](https://github.com/Aless-sz/WM/actions/runs/48956364959/job/150575194456) aprobados; no miden la animación ni certifican render, accesibilidad o capturas del 14 Pro.

### 12 de diciembre · Diámetro del toolbar a 393 pt

La cara decorativa usa 38 pt preferidos, siguiendo el botón de 38 dp del [original fijado](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L16258-L16267). Se queda detrás del área pulsable y se reduce si la celda no la admite; el radio propio se conserva, incluido 0. En el cálculo nominal de 393 pt caben ocho controles con los márgenes extendidos; comprobar las dimensiones reales con iOS, no igualar automáticamente dp y pt. Tipografía, iconos y áreas de pulsación no se cambian en este tramo.

El nuevo agarre de herramientas y el arrastre de letras son puertos del comportamiento, con alternativas por botones. El gesto descendente del toolbar se valida por intención antes de actuar (8 pt de reconocimiento y más de 48 pt para completar); no se toca el gesto de espacio. Probar con barra real a 393 pt, giro, alto compacto y Reduce Motion. No hay evidencia nueva de captura ni se aplicaron colores v2.

### 12 de diciembre · Muestra v2 de ocho superficies

La app presenta muestras del tablero, letras, modificadores, espacio, retorno, barra, sugerencias y alternativos sobre una base sólida clara/oscura. El alfa se resuelve antes de medir contraste, sin escribir el tema del teclado. Esto no certifica colores sobre un fondo real, ni interoperabilidad visual a 393 pt. Conservar los controles Android ya portados (23/16/8,5 pt aproximados y 38 pt en la barra) y comprobar lado a lado letras/símbolos/AMOLED tras una validación del iPhone 14 Pro.

[Pruebas de composición y capas en Linux, `09168cc`](https://github.com/Aless-sz/WM/actions/runs/48961203064/job/150590580730): 10/10 RGBA y 7/7 de capas; no se sacaron capturas del 14 Pro ni se aplicó ningún v2.

### 13 de diciembre · Segunda fila opcional y estados RGBA

La segunda barra respeta el principio de [preferencia/orden separados de Android](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/AppearanceLayoutScreens.kt#L1100-L1172). En iOS ocupa una fila de 40 pt con los círculos y recursos existentes, por encima de las sugerencias, y se elimina del cálculo de altura al ocultarla. Se limita a cuatro acciones locales y las flechas sustituyen el arrastre en ese ajuste. Quedan medir áreas pulsables, solape con sugerencias y rotación a 393 pt nominales, no equivalentes por sí solos a la ventana real del teclado.

La app muestra las ocho superficies del formato v2 y su contraste con la tinta legible, con el tablero fijo. Alternativos simula una celda elegida, no un cambio de la ventana completa. Pulsación de teclas/herramientas/sugerencias aproxima el fallback de Android; el ejemplo Frost usa el blanco semitransparente `0x73FFFFFF` de [ThemeSpec.kt](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L1994). No imita el fondo de pantalla ni la interpolación Compose; no cambia los códigos, no se guarda ni se aplica. Sin captura UIKit nueva: las medidas AMOLED, autocorrección y campos privados conservan sondas separadas.

[Swift/Linux `4e542b2`](https://github.com/Aless-sz/WM/actions/runs/49081665492/job/150977851977): segunda barra 17/17 y vista RGBA 20/20. Valida orden y composición, no apariencia, altura real ni fluidez en el iPhone 14 Pro.

### 13 de diciembre · Comparación de transparencias y alternativos

Se mantiene la paleta al alternar el fondo blanco/negro, para que el único cambio sea el soporte del alfa. Vista apilada por superficie, sin depender de dos columnas fijas a 393 pt nominales; se distingue la tinta de reposo sobre la muestra pulsada y la tinta de máximo contraste. No se mide un fondo real o materiales del sistema. Se añade al editor de borrador una cuadrícula inerte de alternativos, con indicación del primer carácter y orden accesible. Se inspira en el editor Android, no implementa su ubicación por tecla ni habilita layouts. Sin captura nueva. Comparación y accesibilidad quedan en la [matriz iOS](IOS_VALIDATION_MATRIX.md).

[Swift/Linux `e05ce6a`](https://github.com/Aless-sz/WM/actions/runs/49084077041/job/150985377133): 27/27 en RGBA, 23/23 en disponibilidad de segunda barra y 17/17 capas de símbolos. No mide iPhone, intervenciones de VoiceOver ni fidelidad en capturas.

### 13 de diciembre · Referencia de tinta, alternativos y modo compacto

Popup nativo usa 18 pt nominales como aproximación a [Android 18sp](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L32202-L32218); el margen, giro y el tipo nominal aún requieren captura. La vista RGBA añade muestras estáticas y contraste por rol con la tinta de referencia en vez de usar solo la óptima. Inserción, selección y producción v2 no cambian. Las columnas por tecla de borrador están en el editor de la app, no se aplican a la extensión. Los ajustes desde 393 pt nominales, iconos Material, accesibilidad y animaciones se compararán según la [matriz iOS](IOS_VALIDATION_MATRIX.md).

### 13 de diciembre · Interrupciones de alternativos y formas de la vista v2

La vista RGBA refleja radio de teclas, modificadores, Espacio/Retorno, barra y alternativos. En la barra, cero oculta la cara circular pero conserva el icono; cara transparente no equivale a eliminar el control. Las formas, contraste y etiquetas son referencias de app, no preset aplicado. En el popup nativo, un cambio a Reducir movimiento asienta la animación abierta manteniendo el control seleccionado en su centro y sin producir texto. Contrastar capturas de Android y UIKit con mismas capas y tema; giro, VoiceOver e iconos reales siguen pendientes en [matriz iOS](IOS_VALIDATION_MATRIX.md).

### 13 de diciembre · Posición y tamaño de pista

[Original Android](ANDROID_IOS_CROSSWALK.md#delta-de-implementación--pistas-y-alternativos): seis anclajes, con desplazamientos arbitrarios en Android que iOS no replica. iOS usa 1 pt vertical, 4 pt laterales y tamaños 7/8,5/10 pt. Son métricas de referencia, no capturas. Se mide la etiqueta en las dimensiones que recibe la tecla; si no cabe sin invadir la letra/imagen no se dibuja. Verificar legibilidad, contrastes (normal/reforzado), fila numérica, barras y sugerencias en 14 Pro/SE 3 con los mismos presets. La etiqueta decorativa no duplica el foco accesible. El popup conserva salida explícita y no redirige foco tras una cancelación del sistema.
