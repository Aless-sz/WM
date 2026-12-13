# Códigos visuales v2 · códec aislado, sin aplicación

El v1 no cambia: 40 caracteres canónicos, seis RGB opacos, cinco radios, mismos IDs y vectores existentes. Tampoco se migra el estado activo ni el archivo del teclado en este tramo.

Formato fijado: identificador externo `WM2-` seguido de 64 caracteres del mismo alfabeto ASCII, exactamente 68 en total. El decodificador primero decide por prefijo o por longitud v1 exacta; nunca reintenta un paquete v2 rechazado como v1. Paquete de 40 bytes canónicos:

| Bytes | Campo |
| --- | --- |
| 0 | Versión 2, comprobada independientemente del prefijo |
| 1 | Familia existente, IDs de v1 conservados |
| 2–3 | Máscara de presencia big-endian: seis roles de v1 más sugerencias y alternativos. Bits 8–15 reservados en cero |
| 4–35 | Ocho tuplas RGBA de cuatro bytes, en orden de roles fijado. Ausente exige cuatro bytes cero; presente con alfa 0 sigue siendo distinto de ausente |
| 36–37 | Los mismos cinco radios codificados y bit reservado de v1 |
| 38–39 | CRC-16/CCITT-FALSE de los primeros 38 bytes, detección de errores de copia, no firma |

La representación es RGBA sin premultiplicar en sRGB; para roles texturizados/transparentes el contraste se calcula sobre el fondo **compuesto**, nunca sobre el RGB aislado. No incorporar rutas, imágenes, texto arbitrario, identificadores o ajustes de IA/teclado. El contenido se previsualiza localmente y no se aplica sin confirmación. Mantener un estado anterior restaurable en el mismo reemplazo atómico; formato de disco versionado por separado.

Compatibilidad: leer v1 sin cambios; una eventual exportación v1 solo si no pierde roles ni transparencia. Si una personalización no cabe, informar y ofrecer v2, no aplanar. La aplicación de v2 se mantiene desactivada hasta portar las ocho superficies de UIKit con contraste y referencias Android. Pruebas previstas: ambos vectores canónicos, fallos de familia/versiones/bits ignorados, alfa 0/255, formatos mezclados, roles escondidos, render claro/oscuro y restauración cruzada sin cambiar el documento anfitrión.

## Códec implementado, aplicación no disponible

`WMVisualPresetCodeV2` codifica y valida el paquete propuesto. `WMVisualTransferCode` decide por prefijo/longitud sin fallback; la pantalla real sigue llamando exclusivamente al lector v1. Una conversión explícita a v1 exige que todos los colores sean opacos y no existan overrides de sugerencias/alternativos. No toca el archivo activo ni dibuja colores. Los vectores incluyen transparencia 0 y 255, roles presentes vs ausentes, bits reservados con CRC válido, y corrupción de todos los caracteres de datos de un código. Falta implementar y validar el compositor y la aplicación a superficies UIKit; el código v1 permanece byte por byte igual.

[Swift/Linux sobre `4f63581`](https://github.com/Aless-sz/WM/actions/runs/48960412604/job/150588080495): 11/11 del códec v2; el lector v1 sigue cubierto en la suite general. No hay importación v2 en el teclado.

### Vista previa en la app, sin aplicar

**Apariencia → Vista previa RGBA** permite introducir un código v2 mediante un panel local y ver los ocho roles. El tablero se compone primero sobre una base sólida clara u oscura y cada otro rol sobre el tablero ya opaco; distinguir herencia de alfa 0. Se usa [source-over](https://www.w3.org/TR/compositing-1/) por canal codificado sRGB y se calcula contraste de luminancia lineal sobre el color final, eligiendo tinta blanca/negra con [la relación WCAG](https://www.w3.org/WAI/WCAG21/Understanding/contrast-minimum). Es una estimación de las muestras sólidas, no una certificación de contraste de la interfaz iOS. La app no lee ajustes del teclado, no aplica cambios ni guarda este código. El lector/producto v1, la aplicación de v2 y el archivo activo permanecen sin cambios.

### 13 de diciembre · Capas de previsualización al pulsar

En la vista previa aislada se alternan Reposo y Pulsación con estado textual y muestras leídas por accesibilidad. El tablero mantiene su apariencia; los otros siete roles muestran una muestra de pulsación (en alternativos, solo la celda seleccionada). Se recalcula contraste sobre el resultado de composición. Frost es una referencia explícita de overlay, no un campo codificado. Ni los bytes de WM2 ni la ruta v1 cambian. [20/20 comprobaciones Swift/Linux](https://github.com/Aless-sz/WM/actions/runs/49081665492/job/150977851977); sin medición UIKit.
