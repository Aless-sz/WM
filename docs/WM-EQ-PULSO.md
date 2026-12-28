# WM EQ Pulso · continuidad de pruebas Android

## Punto de partida

- Usar `Aless-sz/WM`, rama `WM-Testing`, base `fc4962f0e6fcd1fb1e26709cf8393b62de37569c`. Leer también [la ficha de la base](WM-TESTING-MEDIA-EQ.md). Continuar el panel en `WM-Testing-EQ-Pulso`. No modificar Main-WM, lanzar CI ni subir APK, certificados, claves, capturas o datos del teléfono.
- La primera prueba corresponde a la base. **Pulso** es el nombre de la segunda prueba ARM64, anterior al Candidato. El cambio de nombre del archivo no altera el paquete ni el nombre del lanzador.
- Referencia privada `WM-EQ-Pulso-arm64.apk` (antes `WM-EQ-2-panel-arm64.apk`), paquete `com.wasimaster.wmkeyboard.eqtest`, versionCode 510. SHA-256 del archivo `50c8b758a569e4f98d173430b41673b39657cb64c328c31c11a5eb6f3efecd43`.
- **No sustituirla por Candidate**. El parche de esa variante usa `eqcandidate` y modifica la compilación y el flujo de CI. No aplicarlo sobre esta rama.
- La fuente exacta de Pulso no está en este punto de control. La sesión anterior anotó la rama local `WM-EQ-Panel`, los cambios `984d7fc3` y `4521940a` para la segunda prueba y el ajuste posterior `9f3d26d942fa43749d462c416208cae56f9f4f0b`. Son pistas de recuperación, no referencias descargables confirmadas. No presentar una compilación de la base como Pulso. Si aparece el clon antiguo, conservar también los tests sin seguimiento y revisar el diff antes de integrar.
- La firma de la referencia es Android Debug. Para actualizar en el mismo paquete se necesita su clave original. No se recuperó esa clave aquí. Comparar certificados con `apksigner verify --print-certs` antes de entregar una actualización. Mantener el almacén y sus credenciales fuera del repo. No desinstalar ni modificar los teclados existentes.

## Incidencias de Pulso comunicadas por la persona que probó el teléfono

Ejecutar tres ensayos independientes con Spotify. Usar el mismo volumen bajo y salida en cada comparación. Separar el estado visible, la adquisición real del efecto y el cambio de sonido. Antes de B y C obtener de nuevo una conexión válida con el EQ encendido antes de iniciar la reproducción.

| Ensayo | Preparación y acción | Resultado reportado | Qué verificar por separado |
| --- | --- | --- | --- |
| A · sesión previa desconocida | Con WM sin sesión conocida, iniciar Spotify y reproducir. Después abrir WM y encender el EQ. | Solo se conectó al cerrar y reabrir Spotify y pulsar Play. | Distinguir si Android entrega una apertura nueva o si la sesión ya empezó antes de registrar el receptor. Mantener un estado honesto si no hay sesión identificable. |
| B · sesión conocida | Partir de Conectado. Apagar y volver a encender sin pausar, cambiar de pista ni reiniciar Spotify. | Quedó en espera con la música en curso. | Apagar debe quitar el efecto inmediatamente. Al reactivar, verificar si la sesión sigue siendo válida y se recupera sin requerir otro Play. Probar también un cierre de sesión entre ambos pasos. |
| C · retirada de recientes | Partir de Conectado, retirar WM de recientes, volver a abrirlo con Spotify reproduciendo. No forzar detención. | No recuperó la conexión hasta reiniciar Spotify y reproducir. | Registrar por separado si siguen vivos el proceso, el servicio y el efecto, y si solo se perdió el estado de la interfaz. No confundir retirar de recientes con ocultar el teclado. |

Para cada ensayo registrar versión, ruta de salida, secuencia de apertura y cierre observada, estado del servicio y resultado audible. No guardar títulos, identificadores personales ni registros completos del teléfono. Repetir con parlante, cable y Bluetooth en el RedMagic. **Pendientes de reproducción independiente**. No inferir éxito de audio a partir de Conectado.

## Agregar banda

Se informó que el botón no daba respuesta con la frecuencia vacía y 0 dB. En la base, `EqBandEditor` deshabilita el botón si el valor no es válido y no explica por qué. 0 dB es válido. Probar en dos pasos independientes.

1. Dejar la frecuencia vacía, usar 0 dB y comprobar que no se añade nada. Mostrar un motivo junto al campo. Cubrir también frecuencia duplicada, límites y cupo.
2. Con espacio y sin 500 Hz existente, añadir 500 Hz a 0 dB. Confirmar una única banda, cambiar su ganancia, comprobar persistencia al cerrar y volver, editar y eliminar. El fallo con una frecuencia válida aún no está confirmado. A 0 dB comprobar la lista, no el oído.

## Panel y motor que hay que conservar

- En la cuadrícula de Herramientas, icono EQ propio de deslizadores. Debe abrir el editor dentro del teclado. Para la siguiente revisión se piden **deslizadores verticales en el teclado** con frecuencia y dB visibles, encendido, presets, alta, edición y borrado de bandas. Conservar tema, colores y animaciones de WM. No depender de Paraband.
- Multimedia mantiene controles rápidos. Panel, Multimedia y Configuración comparten `MediaEqState`, `MediaEqProfile` y preferencias `wm_media_eq`. Mantener los cortes de 160, 1800 y 8000 Hz, hasta cinco adicionales de 40 a 16000 Hz y ganancias de −6 a +6 dB. Al editar una superficie, comprobar las otras dos en ambos sentidos.
- Revisar `core/content/.../media/eq`, `MediaControlPanel.kt`, `MusicAppsScreen.kt`, la cuadrícula, `KeyboardScreen.kt` y `WMKeyboardService.kt`. La APK contiene `MediaEqSessions`, `MediaEqService.AndroidEqOutput`, `KeyboardBands` y `MediaEqPower`. La base no contiene toda esa separación.
- En la base el servicio registra el receptor de eventos de sesión al arrancar y lo quita al destruirse. Destruirlo libera los efectos. Es una hipótesis para A y B, no una demostración de la causa de C. No confundir metadatos de reproducción con un ID de sesión de efectos válido. No reutilizar identificadores obsoletos, adjuntar a la sesión global 0, grabar audio ni sondear continuamente.
- Probar por separado ocultar el IME, detener explícitamente el EQ y retirar la tarea. Cubrir `onFinishInputView(false)`, `onWindowHidden()` y la protección de `recycleIfGpuStranded()`. Al ocultar el IME un efecto válido debe mantenerse. Al apagarlo, deshabilitar y liberar el efecto y comprobar el retorno al sonido sin procesar. Medir batería en reposo y reproducción antes de afirmar un consumo.

## Evidencia y siguiente ejecución local

En una iteración anterior se registraron 10 pruebas de unidad y una de interfaz con Robolectric (Android 14). Se ejercitó la cuadrícula, Suave, una banda de 61 Hz, Plano en Multimedia y el servicio en espera al ocultar el teclado. La liberación se evaluó con dobles de prueba. El último ajuste visual y la prueba posterior no tienen resultado recuperado. Las clases `MediaEqSessionsTest` y `MediaEqKeyboardTest` de ese ensayo no están en la base. Recuperarlas o recrearlas antes de repetirlas. Ninguno de esos resultados valida el audio físico.

Antes de compilar comprobar JDK 21, SDK Android 37.0, Build Tools 36.0.0, herramientas nativas, memoria y espacio. Ejecutar localmente. Para la base, seguir la ficha original. Para la variante de panel, una vez recuperada, las órdenes de referencia son

```sh
./gradlew :core:content:testDebugUnitTest --tests 'com.wasimaster.wmkeyboard.core.media.eq.*' -Pwmkb.skipBenchmarks=true
./gradlew :app:testIntlDebugUnitTest --tests 'com.wasimaster.wmkeyboard.docshots.MediaEqKeyboardTest' -Pwmkb.docShots=true -Pwmkb.mediaEqSideBySide=true -Pwmkb.skipBenchmarks=true -Pwmkb.versionCode=51
./gradlew :app:assembleIntlDebug -Pwmkb.mediaEqSideBySide=true -Pwmkb.skipBenchmarks=true -Pwmkb.versionCode=51
```

Comprobar paquete, ABI, versión, firma y hash. Guardar en privado el binario y conservar en Git la fuente, las pruebas y el identificador del commit de cada entrega. Registrar por ensayo aprobado, fallido o pendiente con evidencia.
