# Editor de layout: siguiente tramo verificable

Referencia de solo lectura: Android `8fec6306`. El [editor original](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/LayoutEditorScreens.kt#L726-L742) abre el duplicado **sin activarlo**: editar un layout incompleto puede dejar sin borrar, retorno o espacio. El [cálculo de movimientos](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/LayoutEditorScreens.kt#L2144-L2189) remueve e inserta una sola vez, reajusta el índice en la misma fila y acepta controles para subir/bajar además de arrastrar. El [render de previsualización](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/app/LayoutEditorBoard.kt#L43-L91) permite elegir por separado tipo de campo y acción de retorno. Esa elección no se guarda en el layout.

Secuencia propuesta, no activada:

1. Editor de copia y vista inerte, con teclas de muestra y IDs estables; mover por flechas accesibles antes de añadir gesto. Una edición con ID o revisión obsoleta no mueve la nueva tecla de ese índice. Rechazar operaciones que dejen una fila sin teclas. Guardado primero solo como borrador.
2. Validar límites de filas, celdas y ancho, retorno/espacio/borrado y el globo público por separado; nunca permitir convertir teclas de sistema, privacidad, URL/correo o globo en acciones arbitrarias. Mantener un botón explícito de volver al layout original aun si la vista previa falla. Sin ejecución de plugins, acciones de red, macros multiapp ni importación de texto desde el host. No incorporar layouts/gestos al código visual v1.
3. Vista previa 390 pt, también en pantalla baja y rotada, con controles que no escriban. Aceptación: pruebas de movimiento de misma fila al primer/último hueco, fila más corta, duplicados, última tecla y restauración; en UIKit comparar con Original Android antes de habilitar un layout. Gestos y toolbar se agregan como perfiles de acciones locales cerradas, no como libre acceso al documento.

No sustituye las pruebas reales del teclado. No cambia las ramas Android ni permisos.

### Gestos y herramientas: puertos independientes

En [ToolboxArrangeScreen.kt](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/ToolboxArrangeScreen.kt#L107-L127), reordenar solo reasigna las posiciones visibles, no las herramientas ocultas o fijadas. `WMToolboxOrder` porta esa regla con un chequeo adicional de revisión por orden visible (si llega tarde no muta) y permutación exacta; el panel accesible existente sigue usando flechas para sus cuatro herramientas. Carpetas, segunda barra y drag siguen pendientes.

[ToolbarHideSwipe.kt](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/ToolbarHideSwipe.kt#L24-L48) da prioridad al control que ya consumió el gesto y abandona si el primer desplazamiento claramente válido va hacia arriba o al costado; usa 48 dp al bajar. El recognizer UIKit actual no garantiza ese orden. Siguiente prueba de paridad: prioridad tool/scroll, dominante descendente vs horizontal (incluido cambio de dirección) y cancelaciones; medir 48 dp frente a puntos UIKit por separado, no cambiar el globo ni los gestos de campos privados.

### Primera implementación: borrador de Español (Latinoamérica)

App → Teclado → Diseño y tamaño → **Editor de layout**. Carga el mismo asset original empaquetado en la app (la extensión no usa ni ve el borrador), dibuja 4 filas inertes, permite elegir una tecla de texto, moverla con flechas, ajustar ancho relativo/altura/separación y añadir/quitar alternativos acotados. ID estable y revisión evitan movimientos desde vistas obsoletas. La validación aplica todos los cambios o ninguno, no permite filas vacías y conserva acciones esenciales; la validación no activa, publica ni persiste el layout. Cerrar la pantalla descarta la copia. Este tramo no porta otras capas, drag, perfiles o sincronización. Falta comprobar UI, VoiceOver y geometría del iPhone 14 Pro.

En `7295391`, la [suite Linux independiente](https://github.com/Aless-sz/WM/actions/runs/48956364959/job/150575194456) aprobó 15/15 con recurso incluido (14 casos sintéticos más el asset LatAm real). Esto no prueba el empaquetado ni la pantalla UIKit/SwiftUI.

### Biblioteca local de borradores

La app permite guardar hasta ocho borradores, abrir una copia, duplicarla o volver al original con confirmación. Se almacena un único archivo de hasta 128 KiB en el sandbox de la app, por reemplazo atómico con protección/exclusión de respaldo cuando está en iOS. No se cambia el archivo fuente, no se comparte con el teclado y ninguna copia se activa. Al restaurar se validan IDs, teclas de sistema y límites contra el asset instalado. Si el archivo no es válido se conserva sin sobrescribir. La primera biblioteca guarda la capa de letras y sus alternativos; símbolos/capas siguen pendientes.
