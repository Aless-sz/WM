# WM-ES: comprobación visual frente al original

Fecha: 15 de diciembre de 2026. Referencia `Main-WM` `032f21adecb0656ed08fa1bbfe10368bcfb666f3`; compilación de referencia de código `WM-ES` `d95eaf3a4bb9cd27b058f85d84ad5c365d52221c`. Ambas ramas declaran 0.6.9. El diff incluye únicamente recursos de texto y el identificador independiente de WM-ES, no cambios en Kotlin, Java, Rust, el inventario de ajustes o las notas de versión.

| Hallazgo en las capturas | Qué muestra el código |
| --- | --- |
| Original: fondo negro; ES: fondo oscuro gris y cabecera de Apariencia violácea. | `MainActivity.kt` aplica exactamente la misma paleta, incluido el oscurecimiento AMOLED de `SettingsColors.kt`. El negro puro de la referencia es compatible con AMOLED. Los modos, colores dinámicos y preferencias son por instalación; la captura no enseña los valores seleccionados. |
| En el Panel del portapapeles, la tecla `new` es más alta en ES; también son más altas otras filas de la cuadrícula. | `PanelLayoutEditorScreen.kt` usa la misma fórmula, incluida la altura de tecla, escala por fila y geometría del panel. Es una tecla de texto editable, no una etiqueta de novedades. No reemplazar el texto de una tecla guardada ni forzar sus dimensiones. |
| Original: recuadro de 54 ajustes nuevos y borde dorado en Animaciones. ES: no aparece el recuadro. | `NewSettings.kt` compara el inventario anterior **del mismo paquete** con el actual. Una instalación limpia no marca nada; una actualización puede marcar diferencias. Ambas ramas empacan las mismas notas 0.6.9; están disponibles en Acerca de. No simular un historial con “54” fijo. |
| Configuración inicial en el original y teclado ya activo en ES. | Las capturas no tienen el mismo teclado activo. No es evidencia de un cambio de navegación ni de funciones eliminadas. |

## Validación pendiente en Android
1. En ambos paquetes, comprobar versión, modo AMOLED, colores dinámicos, altura de tecla, tema del panel, tamaño de visualización y escala de fuente. Conservar el español en ES. Si se quieren aislar las diferencias geométricas del idioma, capturar también ambos en el mismo idioma.
2. Con un panel de prueba equivalente y sin leer el portapapeles real, capturar Apariencia y Panel del portapapeles. Comparar fondo, encabezado, tarjetas, filas y la tecla de texto. No restaurar ni sobrescribir el panel del usuario.
3. Comparar el aviso con dos instalaciones desechables que hayan seguido la misma secuencia de versiones y firma **dentro de cada paquete**; comprobar también Acerca de → Qué cambió en 0.6.9 en instalación limpia.
4. Confirmar instalación y comparación en un equipo o emulador antes de publicar otra APK. Esta revisión comprobó código y capturas aportadas, no una instalación nueva.
