# WM EQ Pulso · continuidad de pruebas Android

## Implementación actual en WM-Testing-EQ-Pulso

Esta rama reconstruye el panel a partir de la base de Testing y conserva su fuente. La antigua APK 510 sirve de referencia y el Candidato queda fuera. El siguiente hito usa **WM EQ Pulso** y un ID nuevo, `com.wasimaster.wmkeyboard.eqpulso`. No reemplaza `eqtest`, WM normal ni WM ES.

### Entrega ARM64 verificada

- Fuente del binario en [4f06c943](https://github.com/Aless-sz/WM/commit/4f06c943775ea33a0e56356c8d159b062cce6e7d). El registro posterior solo añade esta nota.
- Archivo privado `WM-EQ-Pulso-Grafico-arm64.apk`. Versión 520, paquete `com.wasimaster.wmkeyboard.eqpulso`. Siguiente versión base a partir de 53.
- SHA-256 del archivo `02d515ebd4e3857c1de6c1a771b97f8c82ee95a4edaea34156527f45dddc41cd`.
- Verificados localmente el certificado de Pulso y la firma APK v2, ABI única arm64-v8a, etiqueta en español, versión, paquete, alineación, integridad ZIP y presencia del servicio, receptor y clases del panel. No se ejecutó CI para esta entrega.

### Pruebas locales de esta rama

Pasaron las 18 pruebas del paquete EQ en Gradle, con cero fallos, errores u omisiones. De ellas, 14 comprueban el modelo de bandas, la escala del gráfico y el ciclo de las sesiones con salidas simuladas. Las otras cuatro usan Robolectric API 34 en español.

1. Ajustes muestra el motivo con los Hz vacíos y acepta 500 Hz a 0 dB.
2. El editor del teclado agrega 500 Hz, cambia al gráfico, selecciona esa banda, la sube a +1 dB, guarda y recupera Mi sonido y la elimina. Se corrigió la fila de frecuencias que quedaba fuera del alto del panel.
3. Un gesto sobre el punto de 160 Hz eleva la ganancia sin mover la banda vecina. Un segundo gesto sobre el deslizador vertical la baja.
4. El servicio en espera se mantiene al retirar el panel de la composición y simular la retirada de la tarea. El apagado y la destrucción dejan el estado OFF.

Estas pruebas no incluyen un IME instalado en un teléfono, ni una sesión real de Spotify. En A se simularon el anuncio previo, la ausencia total de anuncio y un ID suministrado por el reproductor. En B se probó la reconexión de un ID conocido y se descartó uno cerrado. En C se probó el servicio en espera y se comprobó que otro proceso no hereda IDs. Queda pendiente verificar los tres casos en hardware, sonido activo al ocultar el IME, apagado audible, consumo, cable, Bluetooth y parlante.

### Continuar aquí

- Desde Herramientas → EQ se abre el panel con el tema de WM. El encabezado alterna entre Bandas y Gráfico. Mover un punto edita su ganancia. Tocar la frecuencia de una banda adicional en Bandas abre el teclado numérico para editarla o borrarla. En Gráfico, tocar la etiqueta para seleccionarla y volver a tocar para editar. Los puntos se sitúan en una escala logarítmica, la línea representa los ajustes y no una medición acústica.
- Probar + Agregar → 500 → Agregar. A 0 dB debe aparecer la banda, aunque no se oiga un cambio. Se validan límites, cupo, duplicados y campos vacíos. Comprobar también en la página de la herramienta y en Apps de música. Usar Guardar preset para conservar un perfil personal completo en Mi sonido. Una nueva pulsación de Guardar preset lo sustituye. Los presets rápidos mantienen las bandas adicionales.
- El registro de sesiones está en memoria, separado de los efectos del servicio. Al apagar se deshabilitan y liberan los efectos. Al encender, se vuelven a adjuntar las sesiones conocidas sin un cierre posterior. El receptor de WM puede recibir aperturas antes de abrir el EQ. Los eventos duplicados no crean efectos duplicados. El servicio no se detiene por retirar la tarea ni por ocultar el teclado. Una terminación de proceso sí destruye este estado.
- Para A, comprobar por separado el caso de un anuncio recibido antes de encender y el de **ningún anuncio recibido**. Con el acceso de Multimedia ya concedido se revisa el controlador local al iniciar y en cambios de reproducción. Solo se usa un ID positivo publicado explícitamente por la app para música. También se admite que un reproductor abra Pulso como panel de efectos de Android si entrega una sesión musical válida y se puede identificar al llamante. No hay garantía de que Spotify incluya esos datos o muestre el selector. El nombre y la carátula no constituyen un ID de efecto. Si falta el ID se distingue música en reproducción de efecto conectado.
- No hay rastreo especial mediante Shizuku, root, permiso DUMP ni sesión global. No se guarda el historial de reproductores, no se capturan muestras ni se usa sondeo periódico. El selector de Android no habilita el efecto por sí solo. Al evaluar batería comparar con una sesión de control en la misma salida y volumen.

### Compilar y actualizar en privado

La firma permanente es exclusiva de Pulso. El respaldo cifrado y el acceso están en carpetas privadas separadas del propietario en Drive. Buscar «WM EQ Pulso · Firma Android» y «WM Pulso · Acceso privado» solo con autorización. Extraer el PKCS12 y usar el archivo de contraseña **fuera de Git**. No registrar su contenido. Alias `pulso`. Certificado SHA-256 `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a`. La variante exige ese certificado y rechaza usar a la vez el indicador de la antigua prueba.

```sh
export WM_PULSO_STORE=/ruta/privada/WM-EQ-Pulso.p12
export WM_PULSO_PASSWORD_FILE=/ruta/privada/WM-Pulso-acceso-privado.txt
./gradlew --no-configuration-cache --max-workers=1 :app:assembleIntlDebug -Pwmkb.pulso=true -Pwmkb.skipBenchmarks=true -Pwmkb.versionCode=52
./gradlew --no-configuration-cache :core:content:testDebugUnitTest -Pwmkb.eqUiTest=true -Pwmkb.skipBenchmarks=true --tests 'com.wasimaster.wmkeyboard.core.media.eq.*'
```

Usar un número mayor en futuras actualizaciones. Verificar con `aapt dump badging` y `apksigner verify --print-certs`. Las órdenes históricas de la sección final solo sirven para el prototipo. No subir binarios ni material de firma al repositorio.

## Referencia histórica de la APK 510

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

## Bitácora · Pulido del panel de pruebas

- **Código:** Ajustes reúne todas las bandas en una lista ascendente. Las bandas fijas solo editan ganancia; las personalizadas también se pueden mover de frecuencia o quitar. «Agregar banda» propone una frecuencia libre. Multimedia conserva tres ajustes rápidos con Hz visibles; no cambia el formato de presets ni el límite de ±6 dB.
- **Estado:** el reajuste de vista no controla el encendido. El panel diferencia EQ apagado, sin reproducción detectada, reproducción sin sesión compatible y sesión conectada. Una pausa explícita del único reproductor local de música tiene prioridad sobre el indicador general de audio; la adquisición de IDs no se modifica. Los estados se anuncian de forma no intrusiva para accesibilidad.
- **Verificación:** se revisó el alcance en GitHub con apoyo de Teamily (análisis estático). Se añadieron casos para alta a 0 dB, frecuencia repetida, edición fija y clasificación de reproducción; no se ejecutaron las pruebas Android de esta revisión ni se generó APK. Falta verificar en el RedMagic guardado sin Spotify, reapertura, pausa/Reproducir, reactivación del EQ, salida Bluetooth/cable, tamaño reducido y TalkBack. «Conectada» no sustituye una comparación audible con el EQ apagado.
- **Entrega futura:** no cambiar el paquete ni el firmante permanente de Pulso. Verificar ambos contra la APK instalada y usar un número de versión superior. No tocar WM ES. El rango avanzado se evalúa aparte.

## Bitácora · Revisión de lógica y presets con nombre (28 dic)

- Codex revisó `3121e3a` y reportó reproducir problemas de migración, escrituras obsoletas, edición concurrente y observación de reproductores. Se contrastaron los mecanismos en el código; no equivale a probar audio en el teléfono.
- Se migra «Mi sonido» antes de la primera escritura rápida; la biblioteca comparte observación y verifica preferencias vigentes antes de escribir. Los nombres nuevos equivalentes por NFC y mayúsculas no duplican presets existentes.
- Se bloquea guardar o quitar una banda si cambió externamente mientras se editaba. La sugerencia de frecuencia es visible sin enfocar el campo. El gráfico vuelve a leer el tamaño en cada gesto. Se observan todos los controladores locales sin cambiar los requisitos para aplicar el efecto.
- GitHub `52219914393` y `52233678159`: 23/24; se destrabó el diálogo, pero quedaron fallas de verificación de la sugerencia y de inyección táctil. Las correcciones y regresiones deben pasar juntas antes de empaquetar. Sin prueba de audio real ni nueva APK de esta revisión.

- **Verificación 04:21 (Chile):** `52244685306` sobre `ccb7faf` compiló el código de prueba. El resultado registró 21 entradas: 19 aprobadas y dos errores a nivel de clase. `MediaEqPanelTest` y `NamedEqPresetsTest` no llegaron a ejecutar sus casos: Maven Central respondió HTTP 429 al descargar el Android simulado de Robolectric. No es un diagnóstico de error del EQ. No se generó APK; próximo paso: completar ambas suites con la dependencia oficial disponible.

## Pulso ARM64 · 28 de diciembre de 2026

Rama `qa/pulso-arm64` desde `a5a666b`. El [código de la compilación](https://github.com/Aless-sz/WM/commit/632b6caf06337edee1d0a22808b09b67955565b4) incluye ajustes de tres áreas.

- El EQ examina los reproductores locales en reproducción en orden de prioridad. Omite controladores incompatibles y acepta el primero que publique un ID positivo para música. No filtra por nombre de aplicación. Una sesión de control, título o carátula por sí solos no permiten adjuntar un efecto.
- El editor del teclado bloquea guardar y borrar si la banda ha cambiado en Ajustes. Las pruebas cubren la segunda apertura de «Agregar banda», la edición a 260 dp y el gráfico tras reducir el ancho de 380 a 260 dp.
- La tarea de Actions descarga y valida por SHA-256 los dos archivos de Android para Robolectric antes de ejecutar pruebas. Al actualizar Robolectric conviene revisar las versiones y las sumas de `.github/scripts/pulso-robolectric.sh`.

### Compilación y pruebas

**Pruebas locales.** Las 33 pruebas del código de compilación pasaron con Gradle 9.8.2, JDK 21 y Robolectric 4.17. La segunda pasada local incluyó una prueba adicional, `MediaEqCrossPanelTest`. Pasaron 34 de 34 sin omisiones. El caso adicional crea «Viaje», rechaza « viaje », aplica Graves desde el teclado, observa los dB en Multimedia, cancela y confirma la actualización del preset y lo restaura conservando la banda de 500 Hz.

```sh
runtime_dir="$(mktemp -d)"
bash .github/scripts/pulso-robolectric.sh "$runtime_dir"
JAVA_TOOL_OPTIONS="-Drobolectric.dependency.dir=$runtime_dir" \
  ./gradlew --no-configuration-cache --max-workers=2 \
  :core:content:testDebugUnitTest -Pwmkb.eqUiTest=true -Pwmkb.skipBenchmarks=true \
  --tests 'com.wasimaster.wmkeyboard.core.media.eq.*'
```

**GitHub Actions.** [Ejecución 52273903621](https://github.com/Aless-sz/WM/actions/runs/52273903621) aprobada. Pasaron las 33 pruebas y se generaron los dos APK. Al descargarlos se verificaron los hashes de los ZIP y de los APK, el paquete de cada variante, código 530, solo ARM64, alineación de 16 KB, integridad y presencia de los componentes de IME y EQ. Lab tiene firma v2 de prueba. El otro APK se verificó sin firma. El commit posterior de continuidad incorpora únicamente documentación, la prueba entre paneles y su comprobación en la lista de suites para futuras ejecuciones.

| Archivo | Paquete | Uso |
| --- | --- | --- |
| `WM-EQ-Pulso-Lab-530-arm64.apk` | `com.wasimaster.wmkeyboard.eqpulso.lab` | Prueba instalable aparte. La clave de depuración del ejecutor es temporal. No confiar en ella para futuras actualizaciones de Lab. |
| `WM-EQ-Pulso-530-arm64-unsigned.apk` | `com.wasimaster.wmkeyboard.eqpulso` | Entrada sin firmar para la firma privada de Pulso. No instalar directamente. |

SHA-256 de los APK extraídos

- [Pulso Lab](https://github.com/Aless-sz/WM/actions/runs/52273903621/artifacts/18040759350) — `c07739b33be86280476c46d2c6983ae7fa6c232f0bca5cccd9522595dd034312`
- [Pulso sin firma](https://github.com/Aless-sz/WM/actions/runs/52273903621/artifacts/18040484375) — `364ed0e52dc51b7aca2ade5ed1d047f066bc6d38bd714836bc1b2ea8d33ef6c0`

El flujo usa `assembleIntlDebug`, base 53 y los dos modos explícitos `-Pwmkb.pulsoLab=true` o `-Pwmkb.pulso=true -Pwmkb.pulsoUnsigned=true`. Los archivos de Actions se conservan 14 días. Mantener el firmante oficial fuera del repositorio y verificar identidad, versión y certificado antes de actualizar Pulso.

### Pendiente en hardware

1. En el RedMagic, abrir Herramientas → EQ con el reproductor ya sonando. Registrar por separado reproducción detectada, sesión de efecto y cambio audible. Repetir con otro reproductor local y dos controladores presentes.
2. Con una sesión conectada, apagar y encender sin pausar. Probar pausa y Play, ocultar el teclado y retirar la tarea de recientes. Distinguir la retirada de la tarea de la muerte del proceso.
3. Comparar con el efecto apagado a volumen bajo y constante por Bluetooth, cable y parlante. Revisar batería y la interfaz del IME estrecho. La prueba de actualización con datos anteriores requiere el paquete Pulso y su certificado permanente.

## Pulso Curva 540 · 28 de diciembre de 2026

Rama `qa/pulso-arm64`. El [editor y el regreso al reproductor](https://github.com/Aless-sz/WM/commit/f4d6d6f4ea9b2f97a8f3511a07cf1a0f79d31dbc) están en `f4d6d6f4`. Las [optimizaciones y sus pruebas](https://github.com/Aless-sz/WM/commit/34cb666af1d9446660a9299c78f8028d6faad8c0) están en `34cb666a`. La compilación de este último commit reemplaza la de `f4d6d6f4`, cancelada por la regla de concurrencia de la rama.

### Comportamiento y límites

- Herramientas → EQ y Multimedia → icono de deslizadores abren `KeyboardEqPanel`. Desde Multimedia se mantiene el seguimiento del reproductor. La flecha de la cabecera vuelve al reproductor. El servicio consulta `MediaEqBack` antes de cerrar Multimedia al recibir Atrás o Escape. La ventana flotante tiene su propia flecha y no captura Atrás del teclado. La entrada directa desde Herramientas conserva la navegación de WM.
- Gráfico permite mover una banda en ambos ejes. X recorre 40 a 16 000 Hz en escala logarítmica. Y recorre de −6 a +6 dB en pasos de 1 dB. El umbral horizontal de 3 dp evita cambiar Hz por un pequeño temblor. Se pueden cruzar frecuencias y editar el valor exacto. Si dos bandas coinciden se desplaza solo la que se arrastra hasta un Hz libre. La flecha curva deshace el último movimiento mientras el perfil siga igual y la vista permanezca abierta.
- La curva representa los valores solicitados. El backend sigue usando bandas de `DynamicsProcessing`, sin ajuste independiente de Q ni medición de respuesta acústica. No se añadió Paraband ni Shizuku.
- Se conservan tres bandas principales y hasta cinco adicionales. Los presets de fábrica aplican los dB a las tres principales ordenadas por frecuencia. El formato histórico `Hz:dB` sigue siendo válido. `:q` identifica una banda principal movida y `:x` una adicional que ocupa una frecuencia de fábrica. Estos sufijos indican el rol de la banda, no el factor Q. «Mi sonido» y los presets con nombre conservan los roles. Los nombres se gestionan desde Ajustes.

### Rendimiento y pruebas

- Cada sesión nueva recibe el perfil completo. Después se reenvían solo los índices modificados y la atenuación si cambia el pico. Al cambiar el número de bandas se reconstruye el efecto. Los puntos que bajan en Hz se escriben de izquierda a derecha y los que suben en orden inverso para mantener los cortes ordenados. El deslizador y el gráfico actualizan el perfil en vivo y guardan al finalizar el gesto o al salir. El gráfico reutiliza el trazado y la cuadrícula.
- En `MediaEqProfileTest`, 100 cambios de una sola frecuencia con ocho bandas y ganancia estable generan 100 llamadas a los setters simulados, frente a 900 con la escritura completa anterior. Se excluye la inicialización. Esto mide llamadas, no CPU, latencia, consumo de batería ni calidad acústica. También se comprueban cambios de perfil con una semilla fija y los límites intermedios de frecuencia y ganancia.
- Pasaron las **42 pruebas locales** del árbol publicado, sin omisiones. Se reproduce con el comando de la sección Pulso ARM64 anterior. Incluyen migración de «Mi sonido», nombres duplicados, confirmación de sobrescritura, 500 Hz a 0 dB, vista de 260 dp, cruce diagonal y deshacer, reactivación de sesiones conocidas, pausa y falta de ID. `MediaEqCrossPanelTest` ejercita el estado del editor y los antiguos controles rápidos, sin montar el servicio IME completo.
- Como comprobación local adicional se usó un arnés temporal de Compose y Robolectric API 34. Cuatro casos con el reproductor y el contenedor simulados cubrieron la flecha, la función que atiende Atrás y su reapertura, la ventana flotante y la entrada directa. Una quinta comprobación renderizó seis bandas a 380 × 288 dp. La imagen del cuerpo del gráfico coincidió byte a byte antes y después de optimizarlo. Estas cinco comprobaciones no están en la suite de CI. Queda por validar el gesto real del sistema.

### Entrega y continuación

[GitHub Actions 52279733450](https://github.com/Aless-sz/WM/actions/runs/52279733450) terminó correctamente en `34cb666a`. El registro de la tarea confirma 42 pruebas aprobadas y las dos compilaciones `assembleIntlDebug` con `-Pwmkb.versionCode=54`. Tras descargar ambos archivos se comprobaron los SHA-256 de ZIP y APK, código 540, ABI única `arm64-v8a`, alineación de 16 KB, integridad, manifiesto, clases del EQ y estado de firma.

| Artefacto de Actions | Paquete | Uso |
| --- | --- | --- |
| [WM-EQ-Pulso-Curva-540-arm64.apk](https://github.com/Aless-sz/WM/actions/runs/52279733450/artifacts/18044612227) | `com.wasimaster.wmkeyboard.eqpulso.curva` | Prueba instalable aparte. Firma v2 temporal del ejecutor. Se selecciona como «WM EQ Pulso Curva». |
| [WM-EQ-Pulso-540-arm64-unsigned.apk](https://github.com/Aless-sz/WM/actions/runs/52279733450/artifacts/18045675503) | `com.wasimaster.wmkeyboard.eqpulso` | Sin firma. Requiere la clave habitual de Pulso fuera del repositorio para actualizar. |

SHA-256 de los APK extraídos

- Curva — `0f6e7a606f8d0df42acf9470909e4c856b1d2d038963a97ba15ed0efed2e22ea`
- Pulso sin firma — `758f375277f2ab04c825453de197440f17bebc781639c6988e319028d2b6e3f8`

Los artefactos de Actions tienen una retención de 14 días. Para reproducir Curva se añaden `-Pwmkb.pulsoLab=true -Pwmkb.pulsoCurve=true`. Para el paquete original se usan `-Pwmkb.pulso=true -Pwmkb.pulsoUnsigned=true`. La firma temporal de Curva no permite actualizar Lab ni Pulso. Una segunda compilación de Curva en otro ejecutor puede tener otro certificado.

### Prueba pendiente en el RedMagic

1. Probar la flecha y el gesto del sistema en Multimedia → EQ → reproductor → atajos. Verificar por separado Herramientas → EQ, teclado estrecho, ventana flotante y regreso de Ajustes. Revisar que Play, pausa y cambio de pista sigan operativos al volver.
2. Probar una canción que ya sonaba antes de abrir WM, apagar y reactivar el EQ sin pausar una sesión conocida y quitar y reabrir la tarea con la música en curso. Repetir con Spotify y otro reproductor local. Registrar por separado título detectado, ID de sesión compatible y efecto audible. Sin un ID de música válido WM no debe indicar que el efecto está conectado.
3. Arrastrar de 160 Hz hacia arriba y a la derecha cruzando otra banda, deshacer y reabrir. Comprobar que cerrar el teclado mantenga el efecto y que apagarlo lo retire. Comparar a volumen moderado y constante por Bluetooth, cable y parlante. Medir fluidez y batería en reposo y durante la edición. No se probaron el teléfono, las salidas físicas ni la actualización con la firma privada.

## WM Keyboard EQ 550 · 28 de diciembre de 2026

Continuar en `qa/pulso-arm64`. [Implementación del panel flotante](https://github.com/Aless-sz/WM/commit/457a49343b3c0f96f8ff211e2d7b8a296dd7ef0e) y [compilación para uso diario](https://github.com/Aless-sz/WM/commit/a2f7323bb3349791aa06a68d9f0c5c73b9074826). El nombre visible en el lanzador y en la lista de teclados es **WM Keyboard EQ**. Se conserva el identificador de Pulso `com.wasimaster.wmkeyboard.eqpulso`.

### Ventana flotante

- Herramientas → EQ → icono flotante abre el editor independiente. Reutiliza la ventana nativa de WM para mover, ajustar tamaño, plegar, enviar al borde, variar transparencia, regresar al teclado y cerrar, según la configuración de gestos y permisos.
- Multimedia → icono de deslizadores alterna entre reproductor y EQ en la misma vista. En Multimedia flotante el acceso aparece sobre el reproductor, incluso sin barra de título. La flecha del editor regresa a la canción. Al plegar y restaurar el reproductor flotante se conserva su vista.
- Desde el editor anidado en el teclado, el botón de ventana apunta a EQ. Solo se vuelve al reproductor cuando WM detecta la ventana de EQ. Si falta el permiso para superponerse, el editor sigue disponible. Se respeta la regla de WM para recuperar una ventana independiente ya existente.
- El modo Bandas/Gráfico se mantiene en memoria durante el proceso. Los tres accesos usan `MediaEqKeyboard` y el mismo estado de audio. Cerrar el panel no ordena parar el servicio. El interruptor de encendido sigue siendo independiente de la visibilidad.

### Verificación

- Localmente pasaron 42 casos de EQ y 24 de `FloatingButtonModelTest`. La prueba de registro comprueba que EQ y Multimedia tengan entradas distintas, que el menú las conserve y que la acción de mantener pulsado pueda abrir EQ. Se excluyó la compilación del motor Rust del host para esta suite de configuración, que no la necesita.
- Ocho casos adicionales en un arnés temporal de Compose y Robolectric API 34 ejecutaron las funciones del editor con el contenedor y el reproductor simulados. Se cubrieron el regreso al reproductor, cierre directo, reapertura, selección de destino, falta de confirmación del permiso, plegado/restauración y ausencia de un segundo botón de cierre en EQ independiente. El arnés no forma parte de las suites de GitHub.
- En el RedMagic faltan la instalación sobre Pulso 520, el permiso de superposición, los gestos y redimensionado reales, el toque del gráfico con la ventana móvil y la comparación de batería y audio por Bluetooth, cable y parlante. Repetir con Spotify y otro reproductor las tres rutas descritas en Curva 540. Estas pruebas no se sustituyen con eventos simulados.

### Entrega firmada y próximas compilaciones

[GitHub Actions 52363937857](https://github.com/Aless-sz/WM/actions/runs/52363937857) finalizó con éxito. Se verificaron 42 pruebas del EQ y se ejecutó `FloatingButtonModelTest`. La compilación `assembleIntlFast` usa las bibliotecas de producción y desactiva la depuración sin aplicar R8. El artefacto público de Actions **está sin firmar**. El APK instalable se firmó en privado después de verificar el commit, el hash del ZIP, el archivo extraído y el certificado de referencia de Pulso 520.

| Verificación | Resultado |
| --- | --- |
| Archivo entregado | `WM-Keyboard-EQ-550-arm64.apk`, 263 409 176 bytes |
| Variante y versión | `intlFast` · 0.6.9rc1 · código 550 · solo arm64-v8a |
| SHA-256 sin firma | `8e06fc28dd89d10d89e86904e045d6130b371a955e8aeb9e274453fd95d6e679` |
| SHA-256 firmado | `e95e32d3b7eef1348e187d5cd74225dade474eceeee15c99d75299dc3d433940` |
| Certificado SHA-256 de Pulso 520 y 550 | `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a` |
| Comprobaciones del APK | Firma v2 y v3, un firmante, alineación ZIP de 16 KB, integridad, etiqueta de app e IME, servicio de teclado, panel y clases de EQ |

La versión 550 tiene el mismo paquete y certificado que la 520 y un código superior. No se instaló sobre el teléfono. Curva 540 y Lab 530 tienen otros identificadores y certificados y sus preferencias no migran automáticamente. No desinstalar ni borrar datos durante la comprobación. Guardar o anotar las bandas antes de retirar versiones de prueba.

En adelante usar una base mayor que 55 en `-Pwmkb.versionCode` y actualizar las comprobaciones del flujo de Actions. Mantener `-Pwmkb.pulso=true -Pwmkb.pulsoUnsigned=true` en CI y usar `:app:assembleIntlFast`. La firma se realiza fuera de GitHub. Verificar paquete, código, huella y firma de la entrega final. No guardar credenciales, material privado ni binarios en Git.

### Continuidad del repositorio

[Archivado verificado](https://github.com/Aless-sz/WM/actions/runs/52363432445). Las ramas que se conservan son `Main-WM`, `WM-ES`, `WM-Testing`, `WM-iOS` y `qa/pulso-arm64`. Las seis ramas retiradas pueden recuperarse con etiquetas `archive/2026-12-28/<nombre anterior>`. Se comprobaron los IDs de cada commit antes y después de retirarlas. El flujo temporal de archivado ya fue eliminado. Se conservó intacta `WM-Testing`, cuyo historial actual contiene el prototipo de EQ. Las dos ramas retiradas de QA de WM-ES modificaban únicamente flujos de compilación, recuperables desde las etiquetas.

- `WM-Aless` · `8fec63065cfb`
- `qa/pulso-multiple-controller-recovery` · `d3af2b77f457`
- `qa/pulso-preset-safety` · `2332997754a2`
- `qa/pulso-settings-list` · `4c81feae8086`
- `qa/wm-es-520-release-lux` · `865575f065bb`
- `qa/wm-es-signature-520` · `46e733b67a66`

### Siguiente actualización solicitada · pendiente

En Configuración → Ecualizador multimedia integrar **Bandas** y **Gráfico** con el editor compartido del teclado. Debe ser un gráfico interactivo completo con arrastre horizontal logarítmico en Hz y vertical en dB, guías, selección, cruce de bandas y deshacer. Mantener la entrada precisa de números, las bandas verticales, el estado de sesión, apertura del teclado, guardado con nombre, validación de duplicados y confirmación de sobrescritura. Conservar los colores y animaciones del tema. No duplicar el perfil ni iniciar otro motor de audio.

Probar que el arrastre vertical de un punto no desplaza la página de Ajustes, que el resto de la pantalla se puede desplazar normalmente, que la vista estrecha no recorta acciones y que un cambio persiste al alternar Ajustes, teclado, Multimedia y ventana flotante. Comprobar el caso de 500 Hz a 0 dB, alternar Bandas/Gráfico y volver a abrir el preset tras reiniciar. Esta mejora queda fuera de la 550.

**Vistas previas de ayuda.** Dentro de `MediaEqSettingsGroup` (`app/.../media/MusicAppsScreen.kt`) seguir los patrones de `FloatingButtonPreview` y `LongWordsPreview` de WM. Mostrar dos ejemplos visuales con el tema activo, la misma banda inicial de 500 Hz a 0 dB y una frase breve sobre el gesto. En Bandas se puede subir el deslizador hasta +2 dB. En Gráfico se puede desplazar el punto hasta 850 Hz y +2 dB. Indicar en texto frecuencia y ganancia, con una alternativa sin movimiento y descripciones accesibles. La demostración debe conservarse separada del estado real. Probar que abrirla, tocar el ejemplo y cerrarla no enciende el EQ ni cambia el perfil, los presets o la sesión. Evitar animaciones en bucle fuera de pantalla.

**Ventana de ayuda animada solicitada.** Usar el botón «?» de WM junto al selector de modo. Abrir el diálogo de ayuda del modo activo con la miniatura animada encima del texto y los controles Repetir y Aceptar. Referencias verificadas en `app/.../MainActivity.kt` (`InfoButton`, `InfoDialog`) y `HelpVisualUi.kt` (`HelpVisualSlot`). La animación debe mostrar el recorrido del dedo, el deslizador o el punto siguiendo el gesto y la lectura de Hz y dB actualizándose. Reproducir solo mientras el diálogo está visible, detener al cerrarlo, volver con Atrás y respetar animaciones desactivadas. En ese caso mostrar antes y después estáticos. Comprobar TalkBack y pantallas pequeñas.

Otras ideas para evaluar con el usuario, todavía sin implementar ni aprobar, son recordar la vista entre reinicios, una comparación momentánea antes/después y perfiles por salida. Antes de asociar perfiles automáticamente comprobar la identificación real de las salidas y cómo se recupera el perfil anterior.

## WM Keyboard EQ 560 · desarrollo desde la 550

Punto de recuperación de la rama `qa/pulso-arm64`. La referencia instalada sigue siendo la 550 de `a2f7323bb3`. El commit de recuperación es una instantánea de trabajo, sin autorización para sustituir el paquete ni su certificado. Continuar desde la entrada más reciente de esta bitácora. Mantener intactas las demás ramas.

### Diagnóstico y cambios

- Se reportaron microcortes también con el EQ apagado. En la 550 las notificaciones de reproducción podían repetir consultas a los controladores en el hilo principal. El mismo hilo creaba, escribía y liberaba DynamicsProcessing. El escritor ya evitaba repetir bandas idénticas. Estas observaciones no demuestran el origen del corte.
- La 560 agrupa avisos de reproducción durante 60 ms. Las consultas a Android y las operaciones del efecto salen del hilo de interfaz. Una cola serial conserva la última curva solicitada, distingue la reutilización del mismo ID tras un cierre y libera los efectos al apagar. Al cambiar la cantidad de bandas se necesita otra configuración nativa. Si Android la rechaza se evita insistir en cada movimiento. Cambiar la cantidad, reactivar el EQ o recibir una nueva sesión permite un nuevo intento.
- Diagnóstico de audio voluntario y local. Hasta 64 eventos en RAM, con tiempos relativos y sin metadatos de canciones, texto, nombres de aplicaciones ni IDs. Desactivarlo borra el registro. Para comparar una incidencia anotar si coincidió con una creación o retirada del efecto y repetir con el EQ apagado.
- El editor en Configuración reutiliza las bandas verticales y el gráfico. Límites de 3, 6, 8 (compatibilidad), 10, 15 o 20 bandas y ±6, 10, 12, 15 o 20 dB. La aceptación real depende de la implementación del dispositivo. Compensación automática del pico y atenuación de entrada de hasta 20 dB adicionales. A/B conserva las dos curvas con el mismo ajuste de entrada. Intercambio de presets con nombre mediante archivos JSON. La vista de ayuda está aislada del estado de audio.
- [EqBand de Android](https://developer.android.com/reference/android/media/audiofx/DynamicsProcessing.EqBand) aplica cortes superiores sucesivos y ganancia. No ofrece Q independiente. No se simula Q. Mantener por ahora la selección manual de presets por salida. Un dispositivo conectado no identifica de manera fiable la ruta activa de otra aplicación.
- Actualizador dedicado a las etiquetas `wm-eq-<código>` de Aless-sz/WM con archivo `WM-Keyboard-EQ-<código>-arm64.apk` y `SHA256SUMS`. Usar las notas en español de `release-notes/wm-eq-560.md`. La primera actualización desde 550 debe instalarse manualmente encima. El actualizador de 550 todavía consultaba el proyecto original.
- Recursos → Indicadores flotantes, también desde la herramienta Recursos del teclado. Configuración individual y mediciones bajo demanda. Android puede ocultar sensores, contadores generales y por núcleo. Hz de pantalla y FPS de WM son lecturas distintas. Los FPS de otras aplicaciones no se ofrecen. Comparar las lecturas del teléfono solo en hardware.

### Verificación de esta instantánea y continuación

- Una primera compilación local encontró una expresión nullable del editor, corregida. Después pasaron 48 pruebas de EQ en JVM y Robolectric, incluidas seis del motor con efectos simulados, y 24 de FloatingButtonModelTest. La ampliación posterior de la suite, el panel de indicadores, la edición completa y el empaquetado requieren comprobación. La selección del actualizador y políticas relacionadas pasaron 91 pruebas JVM aisladas, con comprobación de ABI sobre la 550.
- Antes de iniciar otra compilación comprobar las últimas ejecuciones de Pulso en GitHub Actions y la última entrada de este documento. Base 56 en `-Pwmkb.versionCode`, tarea `:app:assembleIntlFast`, con `-Pwmkb.pulso=true -Pwmkb.pulsoUnsigned=true`. Verificar el SHA del artefacto descargado antes de firmar fuera de GitHub con el mismo certificado privado. Comparar paquete, ABI, huella, código, integridad y alineación con la 550. No publicar un archivo sin firma.
- Prueba real pendiente en RedMagic 11 Pro con Android 16. Usar Spotify y otro reproductor por separado, con música previa sin anuncio, reactivación de una sesión conocida, pausa y reanudación, cambio de pista, retirada de la tarea, apertura y cierre del teclado y de las ventanas, y cambio entre Bluetooth, cable y parlante. Verificar conservación de temas, preferencias, Mi sonido y presets al actualizar. No hay dispositivo conectado a este entorno.
- Referencia del usuario en la 550, en MB según WM y Android respectivamente. EQ apagado 259/256, activo 260/259 y con ventana 267/263. Pico transitorio de 316 que bajó a 267. Un proceso, cuatro servicios apagado y cinco activo. La batería marcaba 37 °C. Tiempo de CPU de 3 min 34 s en 36 min 16 s, sin modelos cargados. La otra app Monitor sistema mostró 121 MB, un proceso y cero servicios visibles. Comparar con la misma carga, salida, volumen, duración y temperatura inicial, alternando primero los indicadores y después el EQ. Registrar varias muestras y el reposo posterior. No se puede atribuir la memoria de un proceso entero a un único componente.

### Verificación de la 560 · 29 de diciembre de 2026

[Código de compilación 5e6665b](https://github.com/Aless-sz/WM/commit/5e6665bb6dbb4dc288b5821534e58bf6bf96cc51) · [GitHub Actions 52507623946](https://github.com/Aless-sz/WM/actions/runs/52507623946).

- Compilación local completa de Kotlin para `IntlFast` con código base 56. Pasaron 55 casos de EQ y 24 de herramientas flotantes. Se incluyeron ayuda sin modificar el perfil, arrastre del gráfico dentro de Ajustes, deshacer, edición concurrente, comparación A/B, rechazo de archivos de presets incorrectos o conflictivos, 20 bandas a −20 dB y borrado del diagnóstico.
- Pruebas de apoyo en arneses locales temporales. 91 casos JVM del actualizador y sus políticas, 15 sobre recursos y configuración de indicadores. La comprobación con la APK 550 aceptó su SHA-256 correcto y rechazó tamaño o huella de archivo distintos. La interfaz Android de instalación y la actualización real con datos no se ejercitaron.
- Ocho casos de navegación de Multimedia y EQ con contenedor y reproductor simulados. Cuatro del monitor en Robolectric API 34, con proveedor de modelos simulado. Se comprobaron los valores apagados, permiso denegado, restablecimiento, FPS externos ausentes, apagado del servicio sin indicadores, dibujo de las cuatro formas y tres estilos, con datos y sin ellos. Dos vistas de prueba renderizaron los controles en modo oscuro con datos ficticios. Son pruebas de componentes, no mediciones en el RedMagic.
- El monitor es opcional y usa un único servicio para todas las ventanas. Se conservan aspecto y posición. Tras terminar el proceso hay que volver a activar los indicadores. El historial conserva 120 lecturas por indicador en memoria y permite exportación voluntaria en CSV. La latencia mide procesamiento en WM, no el tiempo de respuesta de la pantalla. El uso de CPU de WM toma un núcleo como 100 %. El aviso visual de temperatura requiere una lectura válida. Los valores para CPU y GPU se limitan a sensores identificables que el sistema permita leer. La potencia es una estimación de todo el teléfono. No hay dependencia de Shizuku o root.
- En hardware falta comprobar la ruta real de música y las sesiones que cada reproductor decide anunciar. No se garantiza detección previa sin ID, ni se infiere que escuchar tirones con el EQ apagado pruebe o descarte un problema de WM. Siguen pendientes consumo, fluidez y batería reales, TalkBack, permisos de superposición y el comportamiento en pantalla completa de cada fabricante.

### Entrega publicada y siguiente punto de partida

- [WM Keyboard EQ 560 para ARM64](https://github.com/Aless-sz/WM/releases/tag/wm-eq-560) y [verificación de la publicación](https://github.com/Aless-sz/WM/actions/runs/52511048499). La etiqueta apunta exactamente al commit de compilación. Las otras ramas permanecen intactas.
- La ejecución de compilación verificó las 55 pruebas de EQ, el registro de herramientas flotantes y el empaquetado. Se cotejaron el ZIP de Actions y la APK sin firmar con sus sumas de origen. SHA-256 sin firmar `2aa36a532e04b3cc287ffeae2d4fdcc6b67b8bdddd3e8cac7c3f675743a3e8ea`. Usar únicamente la descarga firmada.
- [WM-Keyboard-EQ-560-arm64.apk](https://github.com/Aless-sz/WM/releases/download/wm-eq-560/WM-Keyboard-EQ-560-arm64.apk) ocupa 263 269 719 bytes. SHA-256 final `618911df61ff1a25435426b7ccfc80372690302b456f6f81b55339790bc211ce`. [SHA256SUMS](https://github.com/Aless-sz/WM/releases/download/wm-eq-560/SHA256SUMS).
- Paquete `com.wasimaster.wmkeyboard.eqpulso`, versión 0.6.9rc1, código 560, ABI única arm64-v8a, no depurable. Firma APK v2 y v3 con un único certificado, la misma huella SHA-256 de Pulso que la 550. Alineación 16 KiB, integridad ZIP, etiquetas del lanzador y del IME, componentes y clases DEX verificados. Sin nuevas declaraciones de permisos frente a la 550. Se comparó el texto de novedades incluido en la APK con el de la publicación. Se corrigió «Código» en los recursos españoles de esta edición. No se ha auditado la totalidad de las traducciones del proyecto original.
- La firma se realizó fuera de GitHub, preservando la alineación. La tarea temporal de publicación recibió solo el bloque público de firma y relleno. Se exigió que la APK resultante coincidiera byte por byte mediante SHA-256 con la firmada fuera del repositorio. Se verificaron el certificado y el paquete y se volvió a descargar la publicación para comprobar el archivo y su checksum. Se retiró la tarea temporal. No hay que repetir la compilación de la 560.
- Para pasar desde la 550, instalar la APK de la publicación directamente sobre la edición EQ. No desinstalar ni borrar datos. El permiso de instalación lo solicita la aplicación desde la que se abra el archivo. A partir de la 560, probar el actualizador dedicado con una versión posterior. La 560 debe ignorar su propia publicación.
- Siguiente versión a partir de la base 57, código 570. Actualizar comprobaciones y nombres en el flujo, añadir `release-notes/wm-eq-570.md` y usar la etiqueta específica `wm-eq-570`. No reutilizar una firma de archivo anterior. Antes de cambiar el audio, recoger la matriz de pruebas de hardware de esta bitácora y el diagnóstico voluntario, separando título visible, efecto conectado y resultado audible.

## 561 · Punto de recuperación desde 687bdfdf32

- Esta edición sustituye la propuesta de saltar a 570. La única salida de EQ usa el código completo de Android, con `-Pwmkb.versionCode=56 -Pwmkb.pulsoCode=561 -Pwmkb.pulso=true -Pwmkb.pulsoUnsigned=true` y `:app:assembleIntlFast`. La versión visible conserva la base original, 0.6.9rc1-EQ.2. No usar el último dígito para deducir la arquitectura. El actualizador compara el código completo y comprueba el contenido ARM64, la suma y el certificado. Para las siguientes ediciones aumentar el código y actualizar las notas y el flujo.
- En la 560 el usuario oye el efecto en Spotify y reporta que YouTube y Morphe reproducen sin una sesión compatible. Un controlador con reproducción activa no proporciona necesariamente un ID de audio. Ahora se aceptan también los anuncios de video y se priorizan las sesiones del reproductor activo. Al no poder usar una sesión, se intenta una única mezcla global. Android [considera obsoleta la sesión 0 para efectos de inserción](https://developer.android.com/reference/android/media/audiofx/AudioEffect). Puede fallar, no oírse en una salida o afectar otros sonidos. La indicación «global solicitado» y el valor −3 de diagnóstico no cuentan como una sesión individual ni certifican el efecto audible. No hay captura de audio ni permisos nuevos. Al apagar se liberan los efectos.
- En Recursos el editor mantenía una copia de las coordenadas al entrar. El borrador por indicador ahora conserva el último arrastre, permite probar cambios sobre la ventana y revierte al cancelar. El anclaje actúa al soltar. La 560 tomaba el máximo de todos los nombres que empezaban por CPU o GPU. La 561 filtra nombres de sensores y usa la mediana en miligrados convertidos a °C. Falta comprobar qué zonas expone el RedMagic, incluida la discrepancia de 105 °C. No se corrige el valor a mano.
- Indicadores flotantes en la caja de herramientas. Permite fijarlo, abrir Recursos, cambiar la selección y ocultarla o recuperarla con la acción de pulsación larga predeterminada. Se conserva el servicio de Recursos, desactivado de inicio. Al ocultar se detiene la medición y la selección queda en memoria.
- Pruebas locales antes de empaquetar. Pasaron 92 casos aislados de actualización y políticas, incluyendo 560 → 561 y rechazo de la misma versión, y ABI de las APK 550 y 560. Pasaron 26 de herramientas y una primera ronda de 64 de EQ. En un arnés local de Recursos con Robolectric pasaron 35 casos de lógica e integración, incluidos guardar, cancelar, permisos, arrastre y restauración desde el teclado. El arnés sustituye la lista de modelos residentes por una vacía. Falta la verificación final con las pruebas añadidas de video e indicador global.
- Para reanudar, comprobar la última ejecución de Pulso y la etiqueta wm-eq-561 antes de iniciar otra compilación. No publicar el artefacto de CI sin firmar. Validar el paquete, la versión, la firma permanente de la 560, ABI y notas. En el teléfono comparar la misma pista con y sin ecualización, primero Spotify, luego YouTube y Morphe, alternando los reproductores sin cerrarlos. Repetir por cable, Bluetooth y parlante. Probar pausa, cambio de canción y cierre de teclado y ventanas. Los microcortes también se reportaron con el EQ apagado, sin causa determinada.

### Recuperación de CI y revisión de audio (561)

- Base exacta `5ee9e98738ab2f577c7c55aa99fc29151ec93d94`. [Run 52662420629](https://github.com/Aless-sz/WM/actions/runs/52662420629) falló antes de obtener un APK por HTTP 429 de Maven Central al resolver `org.robolectric:nativeruntime-dist-compat:1.0.19`. No fue un fallo de una aserción. El entorno local había completado la compilación Kotlin de la app IntlFast y un arnés de regresión de 103 casos (65 del EQ y 38 de Recursos), sin errores. Los últimos dos de Recursos renderizan e interactúan con el panel del teclado de 285 y 392 dp. Son pruebas simuladas.
- Se corrigió la preparación de CI. Se almacenan POM y JAR del módulo nativo de pruebas en un repositorio Maven local, restringido exclusivamente a esa versión mediante una propiedad de QA. Se verifican los SHA-256 de todos los componentes antes de probar, incluso en caché. Se utiliza el espejo de Maven Central y un intento alternativo acotado. No se cambian las dependencias de producción ni se saltan pruebas.
- Pausar un reproductor con una sesión explícita podía liberar el efecto y activar el global sin necesidad. Ahora se retiene el mismo token e ID si el controlador sigue presente, pausado y confirma el mismo ID. Se admite además una sesión explícita con atributo de uso multimedia y tipo de contenido desconocido. Al conectar/desconectar una salida se habilita un reintento de efectos rechazados, sin reconstruir los sanos por ese solo evento. Se comprueba que WM todavía controla el efecto al reaplicar. La conexión de un dispositivo no demuestra cuál es la salida utilizada por otro proceso.
- Verificación de la corrección mediante JDK/SDK local y el repositorio de QA verificado. Pasaron los 67 casos del EQ, sin omisiones ni fallos, incluidos los nuevos de pausa con ID conservado y cambio de dispositivos. Siguen vigentes las verificaciones locales anteriores de herramientas, actualizador y Recursos. Pendiente la ejecución de CI de este commit, firma, APK y comprobación en el RedMagic. No se puede confirmar todavía procesamiento global, control de todos los reproductores, ni ausencia de microcortes.

### Candidata 561 firmada · 30 de diciembre de 2026

- Fuente de la APK `4591cdd1d2cb4249133c81ca9d27747442557187`. El [run 52840587658](https://github.com/Aless-sz/WM/actions/runs/52840587658) permaneció en cola sin runner ni artefacto. Se completó el mismo commit localmente con JDK 21, SDK Android 37 y Gradle 9.8.2 en modo offline, con los parámetros de esta bitácora. `:app:assembleIntlFast` terminó BUILD SUCCESSFUL en 6 min 18 s (579 tareas). El árbol Git estaba limpio antes y después del empaquetado.
- Candidata entregada en privado en forma de una única APK `WM-Keyboard-EQ-561-arm64.apk`, de 263 302 487 bytes. SHA-256 final `bbd6439dff1d19f00e1bb4a9bfe49fefccd8660b894d6cb27a16266e5f69b220`. SHA-256 del insumo sin firma `100cca20bff2fdf89bb298d90aa9bdd988707d2cc4abafd894af684f00c5ba17`. No se publicó una release 561 mientras el run de GitHub seguía en cola. No distribuir otra APK del mismo código con checksum distinto.
- Verificado con aapt, apksigner, zipalign y lectura de ZIP/ELF/DEX. Paquete `com.wasimaster.wmkeyboard.eqpulso`, código 561, versión 0.6.9rc1-EQ.2, siete bibliotecas ELF AArch64, 14 DEX, sin marca depurable, alineación 16 KiB y mismas declaraciones de permisos que la 560. Notas incluidas idénticas a las del repositorio. Componentes de teclado, EQ y del monitor presentes. Firma v2/v3 con un firmante y huella SHA-256 `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a`, igual a la 560 verificada. Clave privada conservada fuera de GitHub.
- Resultados locales. 67 pruebas del EQ del commit de compilación, con dependencias verificadas y sin errores/omisiones. 26 de herramientas y 38 de Recursos de la revisión anterior, sin cambios posteriores en esos componentes. 92 de actualización/política repetidas después de firmar y comprobación adicional del payload ARM64. La 560 admite 561 por código, paquete y certificado. Falta la instalación física encima de la 560 y confirmar la conservación de datos.
- Para hardware: usar una sola salida a la vez. Con Spotify ya reproduciendo, encender EQ, mover una banda (recomendado atenuar medios), apagar/encender sin interrumpir, pausar/reanudar, cambiar pista y cerrar teclado/flotante. Repetir con YouTube normal y Morphe sin reiniciar cada reproductor. Registrar si hay sesión directa, global solicitado o no disponible y si se oye cambio. Repetir en BT, cable y parlante. Probar indicadores y perfiles guardados tras actualizar. Ningún test local midió audio audible, batería o temperatura real en el RedMagic.

### Candidata 562 · Presets, práctica y modo global · 30 de diciembre de 2026

Base verificada 561, documentación `66a26f59223de65d71346cb615a555b4d1e4b522`. Fuente del cambio [0031cbcc5568ea24afea724ea62ed3944b56f958](https://github.com/Aless-sz/WM/commit/0031cbcc5568ea24afea724ea62ed3944b56f958) en `qa/pulso-arm64`. Se eligió compilación local offline y se omitió CI duplicada. Sin cambios en Main, ES ni iOS.

- La 561 escribía el acceso rápido «Mi sonido» desde el teclado. El editor compartido por teclado y flotante ahora captura la curva al pulsar Guardar preset. Incluye teclado local para nombres, ñ, acentos, símbolos y números. No usa el campo de texto de la aplicación anfitriona. Hasta 24 presets de hasta 40 unidades UTF-16 en la biblioteca existente. Los duplicados requieren confirmar. Si otra ventana cambia ese preset antes de confirmar, la operación se rechaza. La entrada seleccionada aparece primero en la fila desplazable. Se conserva el favorito antiguo y la migración de la biblioteca.
- Configuración muestra el modo, el número de bandas y el rango efectivo del editor. Los límites se distribuyen en varias filas. Se añadió reinicio de preamplificación y práctica interactiva desde «?» en bandas y gráfico. El ejemplo usa estado local y respeta la reducción de movimiento.
- Auto conserva la prioridad de la sesión directa y la solicitud global anterior si hace falta. Sesión excluye la mezcla. Global libera los efectos directos, solicita DynamicsProcessing sobre la mezcla y, si falla, intenta Equalizer de bandas fijas. Al salir del modo se libera el efecto alternativo. No se ejecutan ambos motores a la vez en la lógica probada. No se pide DUMP ni se añade un sondeo periódico. La notificación cambia con el estado.
- El segundo motor proyecta la curva sobre centros fijos, aplica compensación y preamplificación como atenuación en cada banda y respeta el rango del fabricante. El resultado es aproximado. Algunos puntos pueden no tener un centro asignado. La [sesión global 0 está obsoleta en Android](https://developer.android.com/reference/android/media/audiofx/AudioEffect). La notificación del reproductor no garantiza un ID de audio utilizable. El estado global nunca cuenta como sesión directa y tampoco certifica el procesamiento de la señal.

#### Pruebas de la 562

- Primera pasada local con 72 pruebas de EQ y 26 de herramientas. En el arnés de capturas faltaba importar el icono de ayuda de WM. Se incorporó al arnés temporal con su constructor. La prueba adicional de guardado a 285 × 229 dp falló al intentar volver a los presets. Se movió Guardar junto al nombre y se repartió la fila inferior. Tras el cambio pasaron las 115 pruebas de la ejecución combinada sin fallos ni omisiones. Incluye 74 de EQ, 38 de Recursos y 3 de renderizado con gestos de prueba. Las 26 de herramientas se ejecutaron por separado.
- JUnit y Robolectric, API 34 simulada. Creación de varios nombres, confirmación y cancelación de duplicados, rechazo de edición obsoleta, intercambio con Configuración, ayuda sin modificar la curva real, elección de ruta, rechazo y reconexión tras cambio de dispositivo, prioridad y liberación de efectos con dobles, compensación y límites. El arnés aparte usó componentes de Recursos con modelos simulados. Las imágenes son vistas de Compose con datos de ejemplo. No se midieron latencia, batería, memoria ni audio del teléfono.
- Gradle offline con JDK 21, Android SDK 37 y los parámetros de la 561 sustituyendo `-Pwmkb.pulsoCode=562`. Compilación `:app:assembleIntlFast` correcta en 3 min 26 s, 579 tareas. Para la verificación reproducible del EQ usar los parámetros del workflow de esta rama. El arnés adicional de imágenes, Recursos y pruebas del actualizador se ejecutó localmente fuera del árbol Git.
- 93 pruebas del actualizador y selección de ediciones aprobadas, incluida 561 → 562 ARM64 y rechazo de x86 y reinstalación. Verificado binario con apksigner v2 y v3, mismo firmante de 561, un certificado SHA-256 `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a`. Aapt confirmó `com.wasimaster.wmkeyboard.eqpulso`, código 562, versión 0.6.9rc1-EQ.3, mismo conjunto de permisos y sin indicador depurable. Comprobados 7 ELF ARM64, 14 DEX, zipalign de 16 KiB y notas en español idénticas a las del repositorio.
- Se entregó en privado una sola candidata `WM-Keyboard-EQ-562-arm64.apk` de 263 363 927 bytes, SHA-256 `7f1b578107ff08cc41fb2892c728adcc45f14ee79cff41234db4f6e1badf26f1`. SHA-256 del APK sin firmar `ecc8ad199cbc17d894ea928b789dc4cdf24ed9d7412ca7e83a9e9ac773b0f912`. Clave fuera de GitHub. Sin release pública de la candidata.

#### Continuación en el RedMagic

1. Actualizar sobre 561 sin borrar datos. Comprobar Mi sonido, biblioteca anterior, idioma y tema. Crear dos nombres desde teclado y flotante. Abrirlos en Configuración y verificar que cancelar un reemplazo deja intacto el preset anterior.
2. Comparar Auto, Sesión y Global con el EQ encendido. Usar Spotify, YouTube y Morphe por separado, cada uno ya reproduciendo antes de activar. Probar una atenuación de medios a volumen moderado. Apagar y volver a activar el EQ sin pausar. Probar también pausa/reanudación, reapertura de WM, cierre del teclado y del flotante.
3. Repetir por Bluetooth, cable y altavoz. Registrar estado y cambio audible por separado. Si se rechaza Global, volver a Auto. Verificar que el efecto se retire al apagar, que no se duplique y que no deje cambios en otro ecualizador. Medir tirones, CPU, batería y RAM en condiciones comparables a 550. Ninguna de estas comprobaciones físicas está certificada aquí.

### 563 · Mezcla global y permiso de audio en Android 12+

- Código `3e5c5cc1d35860f602c4aa2395c0522b8c3b057e` sobre `ced142008a`, rama `qa/pulso-arm64`. La candidata anterior es 562, código fuente `0031cbcc55`. Las capturas de Android 16 muestran Morphe reproduciendo, Global rechazado y Auto esperando sesión. Spotify había funcionado por sesión. Un control de reproducción visible no aporta por sí solo el ID de efecto.
- Se confirmó con `aapt dump permissions` sobre la APK firmada 562 que la declaración de `MODIFY_AUDIO_SETTINGS` terminaba en API 30. [AudioFlinger de Android 16](https://android.googlesource.com/platform/frameworks/av/+/refs/heads/android16-qpr1-release/services/audioflinger/AudioFlinger.cpp#4344) comprueba el [permiso normal de audio](https://developer.android.com/reference/android/Manifest.permission#MODIFY_AUDIO_SETTINGS) para la mezcla de salida. Esto explica un bloqueo concreto en la base de Android, sin identificar todas las causas posibles en el firmware del teléfono.
- En 563 solo Pulso quita ese límite con un manifiesto adicional. El workflow comprueba la declaración final. Global arranca sin esperar un ID y los anuncios de sesión ya no disparan actualizaciones del motor global. Se conservan las rutas explícitas guardadas, con Global como opción inicial cuando no se guardó ninguna. Sigue siendo necesario activar el interruptor. Si el dispositivo rechaza DynamicsProcessing se intenta el ecualizador de bandas fijas en Global. Se conserva Auto para priorizar una sesión compatible.
- En Sesión y Auto los anuncios de apertura sin tipo se interpretan como música según [AudioEffect](https://developer.android.com/reference/android/media/audiofx/AudioEffect#EXTRA_CONTENT_TYPE). Se siguen descartando los valores mal formados, juegos y voz. El diagnóstico local opcional muestra el permiso y registra la fase y categoría del fallo, sin guardar la excepción, títulos o identificadores.
- Referencias consultadas sobre compatibilidad de [Poweramp](https://forum.powerampapp.com/peq-kb/en_us/faq/equalizer-doesnt-work-r10/) y [Wavelet](https://pittvandewitt.github.io/Wavelet/Settings/). El procesamiento de la mezcla depende del sistema y de la salida. La detección avanzada de sesiones es otra estrategia y puede necesitar permisos adicionales. Esta candidata no incorpora DUMP, captura de audio, ADB, Shizuku, root ni sondeos periódicos.

#### Verificación de la 563

- Pruebas locales con Gradle offline y JDK 21. Pasaron 77 pruebas del EQ y 26 de FloatingButtonModel, sin omisiones. Se incluyeron rotación de sesiones y salidas con un único efecto global simulado, preferencias guardadas, anuncios sin tipo, diagnóstico limitado a 64 entradas, y regresiones de presets, interfaz, apagado y reconexión. Robolectric usa API 34 y efectos simulados. Los resultados no prueban procesamiento acústico.
- El primer proceso de Gradle se cerró durante la combinación de DEX. El reintento local offline de `:app:assembleIntlFast` con `--no-daemon --max-workers=1 -Dorg.gradle.jvmargs="-Xmx3900m -XX:ActiveProcessorCount=2"`, código 563 y los demás parámetros de Pulso finalizó en 5 min 20 s. No se lanzó CI adicional.
- Se aprobaron 94 pruebas JUnit del actualizador en el arnés local, incluida la selección 562 → 563 con datos simulados. Se comprobó la arquitectura sobre los archivos reales. `aapt` confirmó el mismo paquete `com.wasimaster.wmkeyboard.eqpulso`, versión 0.6.9rc1-EQ.4, código 563, ARM64 exclusivamente y compilación no depurable. Al comparar permisos con 562 solo cambia el límite de API para MODIFY_AUDIO_SETTINGS. Notas en español idénticas al repositorio. Comprobados 14 DEX, 7 ELF ARM64, integridad ZIP y alineación de 16 KiB.
- Candidata privada `WM-Keyboard-EQ-563-arm64.apk`, 263 380 311 bytes. SHA-256 `9082ea45333f92cdc748206a328c276a88fe18da9693ddfe61fb6fdad710383c`. Antes de firmar `8ea63405261f496d07fa1bbe0e56aee87ea855582b5880dd9e301bcf99e79a95`. Firma v2 y v3 verificada con apksigner. El mismo certificado SHA-256 en 562 y 563, `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a`. Clave fuera del repositorio. Sin publicación en Releases.

#### Continuación física pendiente

1. Actualizar sobre 562 sin desinstalar y comprobar presets y preferencias. Si se guardó Auto o Sesión, elegir Global en Configuración. Comprobar el permiso en Diagnóstico local del EQ.
2. Reproducir por separado Morphe, YouTube y Spotify. Con volumen moderado probar la preamplificación a −10 dB, alternar el interruptor sin pausar y restaurar el valor anterior. Comparar por altavoz, cable y Bluetooth. Anotar el estado del motor y el resultado audible por separado. Repetir pausa, cambio de pista, cierre del panel y cambio de salida. Si hay un fallo, activar el diagnóstico antes de apagar y volver a activar el EQ, anotar la etapa y categoría, y desactivar el registro.
3. Si la mezcla falla con permiso concedido, distinguir rechazo del motor y ruta que omite el efecto. Conservar Auto o Sesión como alternativa. Quedan por medir los microcortes, batería, CPU y memoria. No se verificó una instalación ni reproducción en el RedMagic en esta ejecución.

### 564 · Selección por aplicación en Sesión

Base `6ee215549c`. Código `3e32a497afe1ef87d8bd61a598e5e63b10793270`, rama `qa/pulso-arm64`.

#### Evidencia y alcance

- El usuario informó en su RedMagic 11 Pro que el audio de YouTube cambia con Global en 563, mientras Sesión indica que no hay una sesión compatible. En Auto mostró una solicitud global aceptada. No se identificó la salida utilizada ni se comprobó por separado cada variante de YouTube. Es una observación del usuario sobre 563.
- [AudioEffect](https://developer.android.com/reference/android/media/audiofx/AudioEffect) aplica un efecto al conjunto de reproductores de una sesión. El efecto sobre mezcla global no ofrece exclusión por paquete. [AudioService](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/android16-qpr1-release/services/core/java/com/android/server/audio/AudioService.java#14772) diferencia a clientes privilegiados. La [copia pública de la configuración de reproducción](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/media/java/android/media/AudioPlaybackConfiguration.java#437) oculta UID y sesión. Una notificación o un token de control por sí solos no permiten aislar el audio.
- [Poweramp](https://forum.powerampapp.com/peq-kb/en_us/faq/what-players-are-supported-what-if-player-doesnt-support-equalization-r6/) ofrece seguimiento avanzado con permisos extra. Su [modo Native DSP experimental](https://forum.powerampapp.com/files/file/109-powerampequalizer-build-1038-uniapk/) usa Shizuku. [Wavelet](https://pittvandewitt.github.io/Wavelet/Settings/) documenta la detección avanzada con DUMP. El selector de WM no requiere esos permisos ni captura audio. La API de [captura de reproducción](https://developer.android.com/media/platform/av-capture) permite filtrar una copia, no retirar una fuente del efecto global.
- [Media3 1.9.0](https://developer.android.com/jetpack/androidx/releases/media3#1.9.0) añadió la comunicación de cambios de ID de audio. Se revisó el [controlador heredado](https://github.com/androidx/media/blob/release/libraries/session/src/main/java/androidx/media3/session/MediaControllerImplLegacy.java), que puede dejarlo sin definir. No hay evidencia de que esta instalación de YouTube o Morphe entregue ese dato con Media3. Queda pendiente comprobarlo antes de integrar esa dependencia. [Solicitud de soporte en Morphe](https://github.com/MorpheApp/morphe-patches/issues/3545).
- Antes de modificar el producto se ejecutó una prueba JVM con la lógica de sesiones y reconciliación de 563, filtro experimental por paquete y efectos simulados. El filtro dirigido a sesiones funcionó. Con la selección vacía Auto intentó usar ID 0. Por ello la selección se habilita únicamente en Sesión, que no recurre a Global.

#### Cambios y pruebas

- Configuración → Ecualizador multimedia → Sesión → Solo apps elegidas. Opción desactivada de fábrica. Lista de paquetes de las sesiones anunciadas y las selecciones guardadas. No se consulta el inventario de aplicaciones ni se guardan IDs de audio. Si el nombre de la aplicación no está disponible se usa el identificador del paquete. Las preferencias son locales.
- La selección vacía deja el EQ en espera. Cambiar de ruta conserva la lista y muestra una advertencia en Auto y Global. Se reutilizan el servicio, la cola y los observadores anteriores. Se conserva el límite de cuatro sesiones conocidas y una sugerencia de ID de controlador a la vez. Si hay varias sugerencias compatibles se prefiere la de una app seleccionada. La identificación depende de la información de la sesión, no constituye una garantía de seguridad ni separa fuentes que comparten un ID.
- La primera compilación local encontró una discrepancia de tipos al enlazar controlador y sesión. Tras corregirla, Gradle offline aprobó 80 pruebas de EQ y 26 de FloatingButtonModel sin omisiones. Incluyen controladores concurrentes, exclusión, lista vacía, reciclaje de ID tras cierre, persistencia de la selección, cambio a Global y retorno. Motor con dobles y pantalla de configuración simulada con Compose y Robolectric API 34. No se conectó un teléfono.
- Compilación local offline de `:app:assembleIntlFast` con los parámetros de 563 y `-Pwmkb.pulsoCode=564`. JDK 21, un trabajador, 7 min 31 s. Sin CI adicional. Pasaron 95 pruebas JUnit del actualizador en el arnés local, incluida la selección de 564 sobre 563 ARM64 con datos simulados. Total de 201 pruebas automatizadas.
- Candidata privada `WM-Keyboard-EQ-564-arm64.apk`, 263 368 023 bytes, versión `0.6.9rc1-EQ.5`, paquete `com.wasimaster.wmkeyboard.eqpulso`. SHA-256 `c7ff0b908bf7641e793a09dd3571a1fff5101ffb32c4e23c7a7f9bc8a8dc343a`. Antes de firmar `d412b610b4bee7d8edeee1c1f03076695d6d27a5838dea58a451f7766549f15d`. Verificación de las dos APK firmadas con aapt y apksigner, mismos permisos y certificado de 563. Firma v2 y v3, 7 ELF ARM64, 14 DEX, notas en español, ZIP y alineación de 16 KiB correctos. Sin clave en el repositorio ni publicación en Releases.

#### Comprobación física pendiente

1. Actualizar sobre 563 sin desinstalar. Comprobar modo previo, temas y presets. Activar Sesión y Solo apps elegidas, reproducir Spotify y marcarlo. Si no comunica una sesión, registrar ese resultado por separado.
2. Con Spotify y PUBG reproduciendo a la vez, bajar temporalmente la preamplificación a −10 dB a volumen moderado. Debe disminuir la música mientras los sonidos del juego mantienen su nivel. Desmarcar Spotify y comprobar que el EQ espera y se recupera la música original. Volver a marcarlo y restaurar la preamplificación previa.
3. Repetir tras pausa, reapertura, cambios de pista y salida por altavoz, cable y Bluetooth. Verificar aparte YouTube y Morphe en Global y Sesión. Registrar si aparece sesión y si cambia el sonido por separado. Falta medir consumo, latencia y microcortes.

### Ajuste puntual de rango (31 dic)

- Solicitud de Aless: permitir bandas desde 20 Hz (incluida 31 Hz), manteniendo el máximo de 16.000 Hz, los límites de ganancia, los tres puntos originales y los presets. Se sincronizan validación, normalización, escala gráfica y textos ES/EN. No cambia el motor, selección de apps, Shizuku, paquete, ni firma.
- Añadida regresión de validación 19/20/31/16.001 Hz y persistencia de bandas bajas; actualizada la cobertura de arrastre y normalización. Pendientes ejecución de pruebas del commit, integración en una candidata posterior con mayor versionCode, y comprobación física: DynamicsProcessing usa cortes superiores de banda, no centros de filtros paramétricos; el efecto real depende del dispositivo. No distribuir una segunda APK firmada con código 564.

### Candidata 565: solo ampliación del rango

El run 53005656242 compiló las pruebas pero falló en dos aserciones de MediaEqSessionsTest que todavía exigían el mínimo de 40 Hz y el punto medio de 800 Hz. Se actualizan las aserciones al contrato de 20 Hz y se conserva la prueba de rechazo por debajo del mínimo. Nueva candidata ARM64 565 (EQ.6), con notas y prueba de transición 564→565; no incluye el trabajo de detección Shizuku previsto para otra candidata. Pendientes CI, firma privada y validación física. No tocar Main, ES ni iOS.

#### Verificación y entrega 565 · 31 dic
- Fuente exacta 60835b7e16242be2f00186bf1eb5ca68affdb658. [CI 53006958887](https://github.com/Aless-sz/WM/actions/runs/53006958887) finalizó correctamente: 81 pruebas de EQ verificadas sin fallos ni omisiones, prueba de registro de indicadores flotantes aprobada y :app:assembleIntlFast en 19 min 24 s. La prueba de transición del actualizador fue añadida al código pero no se ejecutó específicamente en ese workflow.
- Artefacto sin firmar 18349090801: SHA-256 del APK 72b627157775774b9278d603751cac4ba8c924ed4dde08008ce7811204f2522a, comprobado contra SHA256SUMS. Firmado fuera de GitHub con la clave permanente, apksig 8.9.0; v2/v3 verificados, certificado SHA-256 14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a. APK entregada de forma privada: WM-Keyboard-EQ-565-arm64.apk, 263368023 bytes, SHA-256 53f3ab515a18cb314fb3d28557f388b12e7c19ba6e89f8cd72c267c37c188abc. Sin publicación de release ni copias de la clave en el repositorio.
- Comprobación independiente del manifiesto: com.wasimaster.wmkeyboard.eqpulso, código 565, versión 0.6.9rc1-EQ.6; integridad ZIP y hash de cada entrada idéntico al APK sin firma, 7 ELF AArch64 con alineación de 16 KiB para bibliotecas almacenadas. Mismo certificado que 564. Actualización física y cambio audible de las bandas de 20–31 Hz aún no verificados en RedMagic. El próximo desarrollo debe usar un código mayor que 565.

#### Confirmación del usuario · 31 dic
- Aless confirmó a las 18:51 (Chile) que la candidata 565 funcionó. Se registra como prueba favorable del usuario en su RedMagic, sin atribuirle comprobaciones específicas de todas las frecuencias, rutas de audio, selección por aplicaciones o Shizuku que no se detallaron. La 565 es la referencia entregada y aceptada para continuar; las siguientes candidatas deben usar código 566 o superior, mantener paquete y firma permanente, y partir de la rama actual. No se debe revertir el mínimo de 20 Hz ni reusar el código 565.

### 566 · Presets, modos de audio y burbujas

Base 565 aceptada en 553fe3268a. Primera integración [d63f609ed5](https://github.com/Aless-sz/WM/commit/d63f609ed5c272a8b414ae16b3dade6d05d62c3f). El anclaje se incorporó en [6a660cb705](https://github.com/Aless-sz/WM/commit/6a660cb7050216a63075fec59b5d2825ff384885) y las validaciones de datos en [20198a9486](https://github.com/Aless-sz/WM/commit/20198a94862723a1f8f7032e14130e6aa0412957). La fuente final con historial desplegable es [e677e755e1](https://github.com/Aless-sz/WM/commit/e677e755e1a16cb36a8f9c861991c45fbebbb559). Solo qa/pulso-arm64. Compilación local sin duplicar Actions.

- Al editar un preset propio, Actualizar confirma el nombre en el teclado y flotante. Guardar preset permite actualizar o crear una copia. Configuración agrupa cambios sin guardar, actualización y restauración. La confirmación caduca si cambian la curva, el preset o el lado A/B. A y B mantienen selecciones independientes. Se retira el botón rápido Mi sonido, sin borrar presets ni el favorito anterior. Si el favorito es distinto, se recupera en Configuración.
- Adaptar bandas muestra una simulación local antes de aplicar. Usa el modelo de cortes superiores de WM, no una medición acústica. Divide los intervalos logarítmicos más amplios con ganancia heredada. Al reducir, agrupa intervalos contiguos minimizando el error cuadrático ponderado en escala logarítmica con dB enteros. Se conservan tres controles rápidos y 20–16.000 Hz. La reducción puede modificar cortes, margen de ganancia y sonido. Máximo de bandas sigue siendo un límite. No se reescribe ningún preset por adaptar la curva.
- El modo sobre las bandas abre el selector. Global evita observar controles multimedia y sus metadatos. En Auto se priorizan sesiones normales y puede usarse la mezcla. Sesión no intenta la mezcla. Volver a detectar permite reintentar rechazos sin descartar efectos sanos.
- Opcional, desactivado de inicio. En Sesión → Solo apps elegidas → Detección con Shizuku, se necesita la autorización de WM y el interruptor general de Privacidad → Permisos. Se usa el servicio existente sin ruta alternativa a su. Se filtra la sección actual de reproductores antes de cruzar Binder, con límite de tiempo y filas. No se guardan volcados. La lista muestra candidatos visibles para elegir. Solo se suplementan sesiones positivas de medios iniciados con una app identificable del mismo usuario, elegida y no categorizada como juego. Las señales de Android se agrupan sin sondeo periódico. El formato de dumpsys no es una API estable. Si no coincide, continúan las sesiones ordinarias. No hay garantía de aislamiento acústico ni de compatibilidad universal.
- Referencias de formato AOSP: [PlaybackActivityMonitor](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/services/core/java/com/android/server/audio/PlaybackActivityMonitor.java), [AudioPlaybackConfiguration](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/media/java/android/media/AudioPlaybackConfiguration.java) y [AudioAttributes](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/media/java/android/media/AudioAttributes.java).
- Recursos permite mover una burbuja desde su editor, incluso con toques desactivados. La vista previa responde a cambios de configuración sin reenviar el estilo en cada lectura. Se reutiliza la etiqueta, se evita copiar el historial al dibujar la línea y se excluyen las lecturas ausentes de su escala. No se añade ningún servicio.
- La burbuja se desliza al borde más cercano al soltarla. Desde el centro tarda unos 800 ms con la escala de animación normal. El recorrido corto dura menos. Tocar interrumpe el movimiento y arrastrar lo sustituye. Se mantiene el formato de las preferencias anteriores.
- Un toque sobre una burbuja numérica abre el historial hacia dentro en 300 ms y el segundo lo cierra en 200 ms. Al arrastrar se pliega. Las animaciones respetan la configuración de movimiento del sistema. No se capturan toques si se eligió dejarlos pasar. El indicador de estado del EQ y los FPS de otras apps quedan fuera. El dibujo reutiliza hasta 40 muestras consecutivas por orden de lectura. Su escala es relativa y los huecos separan las lecturas ausentes. No agrega consultas ni guarda datos nuevos.
- Se descartan valores imposibles. El monitor conserva los signos de la corriente y el uso de más de un núcleo de WM. Se evita mostrar una muestra ficticia mientras llega el dato. El consumo real sigue pendiente de medición.
- Pruebas locales sin fallos. Gradle ejecutó 89 de EQ y 26 de FloatingButtonModelTest. Los arneses aislados ejecutaron 22 de monitor/recursos, 8 de MonitorSessionTest en Robolectric y 97 del actualizador (incluido 565→566 ARM64). Usan dependencias auxiliares simuladas en el monitor y BuildConfig de prueba en el actualizador. Se comprobó el filtro de texto con datos sintéticos, incluyendo exclusión del histórico. No se ejecutó Shizuku en un teléfono.

- Comprobaciones adicionales con Robolectric, SDK 34 y datos simulados. Se revisaron las cuatro formas pequeñas y ambos lados de la pantalla con el renderizador de Android. Se probaron toques seguidos, cancelación al arrastrar, restauración de coordenadas, los dos sentidos del anclaje y su pausa al tocar. Desde el centro, al avanzar el reloj del animador hasta 400 ms, recorrió el 75 % de la distancia. A 800 ms alcanzó el destino. Son pruebas del animador y del dibujo, sin medir fluidez en hardware real.

#### Continuación en RedMagic

1. Actualizar sobre 565 sin desinstalar. Revisar que se conserven temas, presets, filtros de aplicaciones y posiciones de burbujas. Editar una banda del preset propio, actualizar, volver a cargar, probar una copia y alternar A/B entre teclado, Configuración y ventana flotante.
2. Comparar Spotify, YouTube y Morphe con el EQ apagado, Auto, Global y Sesión. En Sesión, probar Solo apps elegidas primero sin Shizuku y después con autorización, con música y un juego simultáneo. Dejar el juego sin seleccionar. Revisar que al retirar el permiso desaparezcan los candidatos adicionales. Una sesión detectada no confirma audio procesado.
3. Comprobar cambios de canción, salida Bluetooth, cable, altavoz, reconexión, apagado/encendido del EQ y reapertura del teclado. Anotar si se oyen microcortes bajo condiciones comparables.
4. Tocar RAM, CPU y GPU desde ambos bordes según sensores disponibles. Probar varios gráficos, interrupción del arrastre, rotación y pantalla apagada. Comparar CPU, RAM, batería, temperatura y fluidez con el mismo reproductor y la misma duración. La referencia 550 es preliminar y no aísla el coste del EQ.

#### Referencia anterior a instalar 566

En las dos capturas de las 19:32 señaladas por Aless, Recursos mostró 314 MB de memoria proporcional del proceso principal (PSS), dos indicadores visibles y ningún modelo cargado. Android mostró 308 MB, un proceso y seis servicios de WM. La diferencia de 6 MB equivale aproximadamente al 2 %. Las dos apps mostraron 58 % de RAM general y 39 °C en la batería. Son observaciones puntuales en pantallas distintas. No establecen el coste de las burbujas ni una fuga.

Para comparar, mantener fijo el reproductor, la salida de audio y el estado del EQ. Usar la misma fuente de memoria y la misma pantalla tras el mismo tiempo de estabilización. Alternar sin indicadores, con RAM y batería, con sus gráficos abiertos y de nuevo sin indicadores. Repetir varias veces. Separar la prueba de coincidencia con el monitor externo de la prueba de consumo con ese monitor cerrado.

#### Verificación de la candidata 566

- Compilación local offline de :app:assembleIntlFast en e677e755e1, versión 0.6.9rc1-EQ.7 (566), com.wasimaster.wmkeyboard.eqpulso, solo arm64-v8a. Las notas incluidas coinciden con release-notes/wm-eq-566.md. Los permisos coinciden con 565. Se comprobó en DEX la presencia de las rutas nuevas del EQ y las animaciones.
- 242 pruebas automatizadas en los grupos enumerados arriba, más cinco comprobaciones externas de dibujo, animación e interacción en Robolectric. La prueba de rotación alternó 1236 × 2700 y 2700 × 1236 tres veces con cuatro burbujas separadas y gráficos abiertos. Al girar se plegaron y al volver todas recuperaron sus coordenadas originales. No hay redistribución automática de burbujas demasiado próximas entre sí. Pendiente validar en el dispositivo, con recortes, gestos y rotación durante el arrastre.
- APK privada WM-Keyboard-EQ-566-arm64.apk de 263621975 bytes. SHA-256 `bfba60b6a9d94c682d92cc92f650b4d252db5497c69ca1da5841fe70316bfa96`. Verificación de firma v2 y v3, zipalign -c -P 16 4, integridad ZIP y comparación de las 5458 entradas antes y después de firmar. El certificado de 565 y 566 coincide, SHA-256 `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a`.
- Compatibilidad de actualización verificada por metadatos y pruebas del actualizador. No se instaló en hardware. No se publicó como versión estable ni se subió material privado al repositorio. El próximo paso es el ensayo 565 → 566 descrito arriba.

### 567 · Auditoría de paridad de ajustes (31 dic)

Aless pidió cotejar todas las configuraciones de WM-ES con Pulso, recuperar las que falten y retirar únicamente Subir/Bajar del editor de burbujas. Se compararon las ramas de origen y se registró el inventario y la ruta de migración en [WM-EQ-SETTINGS-PARITY.md](WM-EQ-SETTINGS-PARITY.md). La diferencia del pantallazo corresponde a una preferencia de visibilidad predeterminada: Teclas alternativas no faltaba en el motor. Se porta la visibilidad predeterminada de ES, el ajuste de chips junto a iconos del portapapeles y el acceso de Barra a Sugerencias, con traducciones y pruebas. Esto no es paridad completa con el WM-ES 0.6.9; Animaciones y otras funciones son posteriores a la base rc1 y requieren integración y QA independientes. Se conserva la base 566, no se toca el DSP ni los permisos, y la candidata lleva código 567. Pendiente CI, firma privada y prueba física.


#### Cierre de verificación 567 (31 dic 2026, 22:55 Chile)

- Teamily Agent confirmó de forma independiente la diferencia de visibilidad y rutas; la propuesta grande de traducción se reserva para otra revisión por inconsistencia de la ayuda con el valor predeterminado nuevo. Véase la auditoría de paridad.
- CI [53067963932](https://github.com/Aless-sz/WM/actions/runs/53067963932), fuente exacta `96caf28929903b62a6a487f1149a24ba09eddebd`: 89 pruebas EQ y 68 pruebas de app, además de las tres regresiones de paridad y 26 de herramientas flotantes. Todas las puertas de prueba y compilación aprobadas. Los fallos anteriores (estado composable, tarea Gradle incorrecta y alias XML legítimo en lector de pruebas) y sus soluciones están documentados en la auditoría. No se omitieron las pruebas fallidas.
- Artefacto 18374541111, 263615563 bytes; SHA-256 del ZIP CI `c2d2000aa1d49e3fa54317630b98f6921d21f9736929a7c180ad7e56e6fa0a29`. APK unsigned SHA-256 `6de9de0b25651f977465ce1cdcf078b2ae0d5c280e00ac1e9b7b3ec442c60cea`.
- APK final privada `WM-Keyboard-EQ-567-arm64.apk`, 263626071 bytes, SHA-256 `d5f90c1e26d184172e09a044456a5c69f0eb4b0be6b502981e0ac4c604440111`. Firma Android v2/v3 confirmada con certificado permanente Pulso, idéntico a 566 (`14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a`). Paquete `com.wasimaster.wmkeyboard.eqpulso`, code 567, `0.6.9rc1-EQ.8`, 7 ELF AArch64, alineación 16 KiB de bibliotecas y 5458 entradas ZIP idénticas por hash antes/después de firma; manifiesto revisado. Entregada al propietario en su biblioteca privada, sin publicar binario firmado ni material de firma.
- Pendiente: actualización física 566 → 567, revisión visual real de menús y arrastre/rotación; no hay captura de dispositivo verificada. No se declara paridad total con ES: futuras integraciones de base y traducciones necesitan revisión, no son parte de 567. No se modificó ES, Main ni iOS.

### 568 · Panel compacto, presets y recuperación de indicadores · 1 ene 2027

Punto de partida verificado en `qa/pulso-arm64`, commit `6667299fce7de8779abd8a51394e9579b0df6214`. Se revisaron esta bitácora, el inventario de paridad y la APK privada 567 de Dot Lux (SHA-256 `d5f90c1e26d184172e09a044456a5c69f0eb4b0be6b502981e0ac4c604440111`). El código de 568 está en `c9d6729eb0e9d0f75edf628a982b715efc323f44`. Solo se trabajó en Pulso.

- El panel de bandas y gráfico del teclado y de la ventana flotante deja de mostrar la fila horizontal de botones. «Presets ▾» reúne los perfiles, creación y actualización, agregar y adaptar bandas y comparación A/B. El modo de audio sigue al alcance junto al estado. Se revisó una captura de Compose de 380 × 244 dp y se ajustó el ancho mínimo según el tamaño del texto para que entren seis bandas con la escala predeterminada. Se mantiene el desplazamiento para curvas más densas.
- «Eliminar» aparece al lado de cada preset guardado en este menú y en Configuración → «Elegir o eliminar preset». Se pide confirmación por nombre y se compara la entrada completa con la guardada bajo el bloqueo de escritura. Si otra ventana ha modificado sus bandas, se informa y se cancela el borrado. No se escribe en la curva en uso ni se borra el antiguo favorito. Solo se quita la selección cuando se elimina el preset seleccionado. Guardar una lista vacía evita repetir la migración.
- Se corrigió el contraste del panel de audio cuando el teclado hereda texto negro sobre fondo oscuro. Se fijó la fila de modo y Volver al desplazarse por las apps. No se modificó el procesamiento de audio ni se supone que detectar un reproductor pruebe un efecto audible.
- Posible causa del fallo de burbujas al desbloquear: Android puede notificar USER_PRESENT mientras la pantalla de bloqueo aún figura activa. La comprobación única podía dejarlas ocultas. MonitorWakeGate vuelve a consultar el estado con seis esperas de 100, 200, 400, 800, 1500 y 2000 ms como máximo tras SCREEN_ON o USER_PRESENT. Al volver a apagar la pantalla o destruir el servicio se cancelan los reintentos. No hay sondeo permanente durante el bloqueo. Se respetan permisos, indicadores activos, posiciones y desactivación manual. Requiere que el proceso y el servicio sigan vivos. No se intenta revivir una detención forzada.
- Se portaron tres preferencias de WM-ES con su comportamiento y traducciones. Véase [el inventario de paridad](WM-EQ-SETTINGS-PARITY.md) para el método, los 29 literales de preferencias que siguen siendo exclusivos de ES y la ruta de animaciones pendiente.

#### Pruebas locales y límites

- Gradle offline con JUnit y Robolectric. Las 95 pruebas seleccionadas de la app pasaron (15 del modelo y 11 de sesión del monitor, 33 de enlaces, 14 del actualizador y 22 de capitalización en dictado). La simulación cubrió tres ciclos de bloqueo, cancelación al volver a bloquear y ocho horas de reloj virtual con un minuto adicional de pantalla encendida aún bloqueada antes del desbloqueo. El caso valida la lógica de reintento y restauración, sin reproducir el gestor de energía del fabricante.
- Pasaron 37 pruebas de ajustes y herramientas, 3 de separadores de palabras y 91 del EQ, incluidas las nuevas pruebas de contraste, cambio entre paneles, cancelar, rechazar borrados desactualizados, borrar el último preset y releer la biblioteca. La prueba de Volver se ajustó para comprobar su visibilidad sin intentar desplazar la cabecera fija. La última ejecución de EQ incluye el menú compacto, posterior a las 95 pruebas de app.
- El conjunto completo de IME no pudo resolverse offline por dependencias de prueba sin caché. Se ejecutaron por separado las 6 pruebas de ToolboxAddCell con Kotlin/JUnit contra clases debug reales de IME. No se cuenta como suite completa. Se renderizaron tres estados del panel con Compose y Robolectric API 34 en modo gráfico nativo, con ejemplos locales. No son capturas de un teléfono.
- Pendiente en RedMagic 11 Pro con Android 16: actualización real sobre 567 sin perder datos, probar huella y PIN tras bloqueo breve y prolongado, rotación, ocultación en pantalla completa y posible terminación del servicio por el fabricante. Verificar los presets en teclado, ventana y Configuración, gestos de arrastre, escritura, dictado, consumo y audio en Spotify, YouTube y Morphe con altavoz, cable y Bluetooth. No se dispone aquí del teléfono ni se dan por resueltos los microcortes.

#### Candidata privada verificada

- Compilación local sin red con `:app:assembleIntlFast` en 9 min 6 s, sin ejecutar GitHub Actions ni publicar en Releases. Se verificó el contenido de las notas incluidas frente a `release-notes/wm-eq-568.md`. En DEX se verificó la presencia de MonitorWakeGate, PresetMenu, deleteConfirmed, RouteChoices, EqSessionProbe, StripButtons y WordParts.
- Se ejecutaron 99 pruebas del actualizador en un arnés JVM con BuildConfig de prueba configurado para Pulso 568. Incluyen las 14 de PulsoReleases ya ejecutadas en la app. El detector ARM64 aceptó la 567 y la nueva compilación. Se comprobó por separado el ABI final. No se probó la instalación sobre un dispositivo.
- `WM-Keyboard-EQ-568-arm64.apk`, 263781719 bytes, SHA-256 `d63b738b9079b045ff26c116833e029f681dae2888858d4c0036c6259198fa4e`. Versión `0.6.9rc1-EQ.9`, código 568. Paquete `com.wasimaster.wmkeyboard.eqpulso`, solo `arm64-v8a`, mínimo 24 y objetivo 36. Mismos permisos y mismas siete bibliotecas nativas que la 567. Archivo ZIP íntegro, alineación de 16 KiB comprobada con zipalign y contenido de aplicación coincidente antes y después de firmar.
- apksigner validó v2 y v3. Certificado SHA-256 `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a` idéntico al de la entrega 567. Se guardó una sola candidata privada para instalar encima de la 567. No desinstalar ni borrar datos.

#### Verificación independiente en GitHub Actions

Después de la entrega local se pidió contrastar la generación de otra APK. El commit `e0f9aebb8766c126fd51776d3a4e52406af4bf2b` amplió las rutas de activación del flujo para lenguaje y voz. La aplicación, los módulos y las notas no cambiaron respecto de `c9d6729eb0`.

- [Ejecución 53081981599](https://github.com/Aless-sz/WM/actions/runs/53081981599) completada con éxito, trabajo 164373634027. Los registros confirman 91 pruebas de EQ y 95 de app. También pasaron la verificación de ajustes y lenguaje, la compilación ARM64, las comprobaciones de paquete, versión, ABI, permiso de audio, nombre español, notas, integridad ZIP y ausencia de firma.
- [Artefacto de CI 18380690155](https://github.com/Aless-sz/WM/actions/runs/53081981599/artifacts/18380690155), retención configurada de 14 días. El ZIP contiene SHA256SUMS y `WM-Keyboard-EQ-568-arm64-unsigned.apk`. El registro de Actions indica SHA-256 de la APK sin firmar `b99b8099485c5f572110f154759caad4753194521e7efcdad6247ba5fb004e45`. GitHub informa SHA-256 del ZIP `e2abc1eb206c03f2a2157834716fa6cf6e5c8519ae54260ae9f822dd80dd1aea`.
- El hash de la APK sin firmar de CI difiere del de la compilación local antes de firmar (`e3b30b3a8bd2d2cae99c8510870a9b1dd33602f36db16063f3eee012e17b1ad8`). No se verificó reproducibilidad byte a byte. El artefacto del servidor queda para comprobación y no se puede instalar directamente. La única candidata instalable sigue siendo la entrega privada firmada. La clave no se envió a GitHub.

#### Publicación firmada 568 · 1 ene 2027

Se descargó y verificó el artefacto de CI. Frente al APK firmado local, cambiaban los CRC de la revisión de Git, baseline.prof y classes13.dex. Se preparó una diferencia zstd a partir de los APK públicos, sin enviar la clave. La reconstrucción local coincidió byte a byte con el APK firmado de la entrega privada.

El primer intento (53087414292) recibió HTTP 403 al crear la publicación sobre el commit de compilación. El [segundo intento](https://github.com/Aless-sz/WM/actions/runs/53087501167) etiquetó el commit de publicación `cd120cc2ce1d0dcb9f8f0ce499a7956566595e5b`, con el mismo código de aplicación de `c9d6729eb0`. Se verificaron firma, certificado, paquete, ABI, alineación y SHA-256. Se publicó [wm-eq-568](https://github.com/Aless-sz/WM/releases/tag/wm-eq-568) con el APK firmado y SHA256SUMS. El trabajo descargó ambos archivos y confirmó la suma de la candidata local `d63b738b9079b045ff26c116833e029f681dae2888858d4c0036c6259198fa4e`. Se retiran el flujo de un solo uso y la diferencia temporal. Sigue pendiente la instalación física.

### 569 · Paleta de indicadores y comparación de RAM · 1 ene 2027

Código de producto `cde128e6936c1cc5fad46f9a9ef48fbaae6815a1` en `qa/pulso-arm64`, sobre `a854013442`. Esta candidata conserva la edición EQ Pulso. Validación inicial local. El flujo de verificación de la rama se actualizó para 569. El resumen de cada ejecución satisfactoria identifica la revisión de Git, los recuentos de pruebas y el artefacto de compilación.

- En Recursos → Indicadores flotantes, cada indicador abre una sola paleta. Reúne tonos del fondo si están disponibles, rueda, brillo, entrada hexadecimal y comparación del color anterior y nuevo. Se puede volver al color del tema con Auto. El selector conserva su comportamiento habitual fuera de los indicadores. La opacidad sigue en el control de transparencia. Se mantienen las claves de configuración y los ordinales anteriores.
- Recursos → Comparar RAM muestra la estimación pública de Android, el total accesible, la capacidad anunciada si está disponible y el aviso de memoria baja. RAM conserva el cálculo de la 568, `100 × (totalMem − availMem) / totalMem`. DISP. es una burbuja independiente y opcional en GiB. Ambas usan la misma muestra al coincidir, con reutilización durante 450 ms. No se consulta el shell en el bucle de medición.
- Con las funciones avanzadas ya habilitadas y Shizuku autorizado, un toque en Comparar con Shizuku pide un resumen de memoria de Android. Se filtran cinco cifras antes de enviar el resultado a la aplicación. El cálculo descuenta del total los procesos en caché, la caché del kernel y la memoria libre. Se comprueba la suma. Si el formato no coincide o falla el acceso, se informa de la falta de desglose. No se solicita root. La lectura pública y el desglose se toman de forma consecutiva.
- Referencias del dispositivo, con redondeo y desfase posibles. A las 01:44, WM indicaba 58–59 %, el motor REDMAGIC 35,52 % y Ajustes 5,9 GB en uso sobre unos 16 GB. A las 05:54, WM indicaba 56 %, el motor 40,74 % y Ajustes 7,3 GB en uso, coherentes con 4,1 de sistema más 3,2 de aplicaciones. Los porcentajes de Ajustes calculados con esos valores aproximados son 36,9 % y 45,6 %. No se conoce la fórmula del fabricante. No se aplica ningún desplazamiento fijo.
- Referencia técnica de [ActivityManager.MemoryInfo](https://developer.android.com/reference/android/app/ActivityManager.MemoryInfo). La RAM accesible y la capacidad comercial pueden diferir. La estimación disponible puede incluir memoria recuperable.

#### Comprobaciones de 569

Gradle local sin conexión, `:app:testIntlDebugUnitTest`. Pasaron 118 pruebas de 9 suites sin fallos, errores ni omisiones. Se revisaron los XML de resultados. MonitorModel 15, MonitorSession 12, KeyboardIndicators 2, PhoneRam 5, ResourceProbe 7, ColorPickerHex 7, PulsoReleases 15, SettingsDeepLink 33 y VoiceCasing 22. La prueba con Robolectric API 34 simula cambios en el total disponible y comprueba que las dos lecturas expiran juntas. El filtro de shell se comprobó con tres entradas sintéticas en el anfitrión. Los fixtures numéricos son ilustrativos. Las pruebas del campo hexadecimal no ejercitan gestos ni el aspecto del diálogo completo.

El verificador JVM adicional del actualizador pasó 100 pruebas, con algunas compartidas con la suite de app. Reconoció la ABI de 568 y 569. Compilación local `:app:assembleIntlFast` satisfactoria. La 569 tiene el mismo paquete, firmante y permisos que la 568 y aumenta el código de versión. Se verificaron firma v2 y v3, una única ABI arm64-v8a, alineación de 16 KiB, integridad ZIP, clases del monitor, manifiesto, notas y siete bibliotecas nativas con los mismos CRC que en 568. Las 5.458 entradas de la APK firmada coinciden con la compilación local sin firma. Estas comprobaciones no sustituyen una instalación física.

- `com.wasimaster.wmkeyboard.eqpulso` · `0.6.9rc1-EQ.10` · código 569.
- SHA-256 del certificado público `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a`.
- SHA-256 local antes de firmar `d75cfeba764e51ceffd3c4a983ee4fa8b0811abd465fda35258189c92062066f`.
- SHA-256 de `WM-Keyboard-EQ-569-arm64.apk` firmada, 263.585.111 bytes, `87d8fb1b2db3fc37d39b1db5b4d74c0b8b34242957d37198aa0d6e62fff66299`.

Pendiente en el REDMAGIC 11 Pro. Instalar encima de 568, comprobar preferencias y presets, elegir un tono y probar Aplicar, Auto y Cancelar, girar, bloquear y desbloquear. Contrastar las dos lecturas de RAM con Ajustes bajo cargas distintas y comprobar el formato real que devuelve Shizuku si está disponible. No se ha probado esta candidata con audio real, juegos o periféricos.

#### Siguiente actualización · Atrás desde las herramientas del teclado

Solicitud recibida durante la compilación de 569. La flecha de búsqueda web en `KeyboardScreen.kt` llama a `onPanelChange(PanelMode.WEB_SEARCH)`. En `WMKeyboardService.kt`, al volver a seleccionar el panel actual se pasa a `PanelMode.NONE`. El ajuste `toolbox.backLowersKeys` de Apariencia solo regula si primero se bajan las teclas de edición.

Pendiente de implementación. Registrar el origen al entrar desde `TOOLBOX` para que, una vez cerradas las capas internas de una herramienta, Atrás vuelva al menú en su misma posición. Desde un acceso directo se debe seguir volviendo a las teclas. En vistas internas, retroceder un nivel cada vez, por ejemplo de un resultado interno a Buscar y de Buscar a Apps antes de volver a escribir. Verificar la flecha y Atrás de Android, búsqueda, carpetas, EQ, paneles flotantes, campos de edición y cambio de aplicación. Por decisión de Aless, tocar el campo de la aplicación, mover el cursor o seleccionar texto no deben ser nuevos disparadores de cierre. No conservar datos del campo anterior. Esta candidata todavía tiene la navegación de 568.

#### Continuidad entre entornos y agentes

Aless pide mantener GitHub como referencia en cada entrega de Pulso. Al retomar, leer este archivo y `docs/WM-EQ-SETTINGS-PARITY.md`, comprobar el último commit y los runs posteriores de `qa/pulso-arm64`. Trabajar en esa rama sin modificar las demás ediciones. Antes de actualizar la referencia, verificar que no se haya movido. Al cerrar una etapa, dejar el código, los cambios en pruebas o compilación, los resultados, los pendientes y las rutas de descarga verificadas en GitHub. Registrar aquí cada entrega y cualquier interrupción relevante.

El flujo `.github/workflows/pulso-source-verification.yml` identifica las versiones de Gradle, las propiedades de Pulso y los filtros de pruebas. Una compilación de Actions sin firma es una entrada de verificación, no el archivo que se instala. Solo el entorno autorizado para la firma permanente puede producir la actualización. Nunca subir al repositorio o a los registros la clave privada, la contraseña o sus copias. Para entregar el APK desde Releases, verificar el paquete, la arquitectura y el certificado, y cotejar la descarga contra el SHA-256 local firmado. Si falta la firma, detener la entrega y dejar constancia.

#### 569 · Temperatura de GPU sin lectura en REDMAGIC 11 Pro · pendiente

Captura del 1 ene 2027 a las 06:42. En Recursos, «Temperatura GPU» está activada. La burbuja muestra «—» y la fila indica «Sin datos · Sensor restringido o sin actividad». En la misma pantalla, la CPU marca 40 °C y la batería 37 °C. El mensaje no permite determinar la causa.

Pendiente de comprobar en el teléfono en reposo y durante un juego. Comparar con Monitor al mismo tiempo y verificar qué sensor de GPU puede leer WM. Mantener «—» si no hay una lectura válida. No sustituirla por la temperatura de CPU o batería. Solo se registra la incidencia.

#### 569 · Comparar RAM en REDMAGIC 11 Pro · primera lectura física

Captura del 1 ene 2027 a las 06:44. La lectura pública de WM muestra 66,20 % (9,85 GiB), 5,03 GiB disponibles, 14,88 GiB accesibles y 14,90 GiB de capacidad anunciada (aproximadamente 16 GB decimales). No hay aviso de memoria baja. La burbuja de 66 % coincide con el redondeo del panel. La GPU sigue mostrando «—».

Se ve el botón «Comparar con Shizuku», sin resultado del desglose en la captura. Queda pendiente contrastar ese resultado con Ajustes y el motor REDMAGIC bajo una carga similar. La coincidencia entre el panel y la burbuja solo confirma el redondeo en esta muestra.

#### 569 · Comparar con Shizuku en REDMAGIC 11 Pro · desglose sin verificar

En la captura de las 06:45 del 1 ene 2027, tras tocar «Comparar con Shizuku», WM informa «No se pudo verificar el desglose de Android. La burbuja conserva su medición habitual». El panel muestra la lectura pública de 66,17 % (9,84 GiB), 5,03 GiB disponibles y 14,88 GiB accesibles. La burbuja sigue en 66 %. Falta una lectura avanzada válida para contrastar con REDMAGIC.

Pendiente de diagnóstico. La captura no permite identificar si falló el acceso al servicio, la ejecución del comando, el filtro de formato o la validación de los totales. Distinguir esas etapas en la próxima revisión sin registrar nombres de procesos ni volcados completos. Mantener la lectura pública si falla el desglose. La GPU sigue sin lectura, sin evidencia de una causa común.

#### Propuesta · Ajustes rápidos de cada indicador desde el teclado

Referencia del 1 ene 2027 a las 06:47. En la 569, `KeyboardIndicators.Panel` asigna a toda la tarjeta la acción de encender o apagar. Aless propone poder configurar las burbujas desde este panel. Pendiente de diseño e implementación.

- Propuesta de interacción para evitar más botones en la cuadrícula. Tocar el nombre abre los ajustes rápidos dentro del teclado. El interruptor conserva la acción de activar o desactivar. Dar a las dos acciones zonas táctiles y etiquetas accesibles independientes.
- Priorizar tamaño, transparencia, paleta, visualización (valor, gráfico o arco cuando corresponda) e intervalo de actualización. Conservar el engranaje para los ajustes completos y las acciones generales de visibilidad y detención.
- Reutilizar la configuración de Recursos. Previsualizar los cambios en la burbuja activa, respetar la posición tras arrastrarla y mantener los indicadores ocultos o apagados en ese estado. Al volver, regresar a la misma posición de la lista de indicadores. Comprobar Aplicar y Cancelar, orientación horizontal y sincronización con Recursos.

## Próxima candidata 570 · decisiones de diseño del 1 ene 2027

Aless pide por ahora registrar estos acuerdos. La 569 permanece sin cambios de código. La implementación y las pruebas quedan pendientes.

### Renovación del EQ del teclado y de Configuración

- Mantener la identidad visual de WM, el tema actual y los controles esenciales. Priorizar el espacio de las bandas y reducir el exceso de botones. Conservar los modos de audio y la configuración existente, incluidos los presets guardados.
- Al seleccionar una cantidad de bandas, añadir o quitar las bandas automáticamente, con frecuencias distribuidas de forma logarítmica. Adaptar la curva existente al cambiar la cantidad, procurando conservar la respuesta sonora. El control de cantidad debe resultar compacto. Precisar la ubicación de esta acción durante el diseño, especialmente en Bandas. En Gráfico se conserva el lápiz de edición existente.
- Bandas verticales con ganancia de un decimal e incrementos de 0,1 dB. Comprobar la precisión del modelo, almacenamiento, importación/exportación, presets y motor de audio, y la resolución real admitida por el efecto del dispositivo. No prometer una precisión que el motor no pueda aplicar. Las frecuencias deben verse uniformes, sin el subrayado observado bajo 90 Hz, y mantener su edición.
- Gráfico con curva continua, sin las líneas horizontales y verticales de la cuadrícula. Conservar los puntos editables y el lápiz actual. Se puede utilizar un relleno degradado discreto bajo la curva. Mantener legibilidad de frecuencias y ganancias.
- Movimiento de bandas y curva siguiendo el dedo de inmediato, con la fluidez de desplazamiento característica de WM. Animar cambios de preset, aparición o eliminación de bandas y cambios en los controles con transiciones breves y naturales. Respetar la frecuencia de pantalla disponible, incluidos los 144 Hz del dispositivo cuando proceda. No introducir retraso de arrastre, deriva del valor al soltar ni aplicaciones de audio redundantes. Separar la respuesta visual de las escrituras al efecto para evitar microcortes.
- Presets mediante un acordeón desplegable hacia abajo dentro del propio EQ. Mostrar los presets guardados, resaltar el activo y cerrar la lista al seleccionar uno, manteniendo la vista. Colocar controles compactos de Renombrar y Eliminar al lado de Presets cuando corresponda. Confirmar eliminación.
- Junto a Presets, un botón contextual con transición fluida. Guardar para una curva nueva, con nombre editable, o Actualizar cuando se haya modificado el preset seleccionado. Al tocar Actualizar, mostrar Confirmar y exigir un segundo toque explícito para sobrescribir ese mismo preset. Sin cambios, retirar el botón de actualización suavemente. Evitar sobrescrituras por cambio de selección o estado desactualizado. Mantener la opción de guardar una copia con otro nombre.
- Compartir curva, selección, cambios pendientes y persistencia entre teclado, Configuración y EQ flotante. En pantallas pequeñas, comprobar que el acordeón y los botones no oculten las bandas de forma inutilizable. Verificar el diseño y las transiciones con pruebas y en el REDMAGIC. No afirmar fluidez, frecuencia de renderizado ni resultado acústico antes de probarlos.

### Indicadores y navegación

- Completar ajustes rápidos en el menú de indicadores del teclado según la propuesta anterior, incluyendo forma. Añadir alertas de temperatura configurables por indicador de batería, CPU y GPU, con estados visuales y colores diferenciables. No alertar por un valor ausente o inválido. Evitar avisos molestos y trabajo periódico adicional. Aless eligió únicamente las alertas de temperatura entre las propuestas nuevas. Descartar nuevos perfiles Gaming/Normal, bloqueo de posición, toques transparentes, modo ahorro, historial de mínimos/máximos/promedio, restablecimiento de posición y configuración conjunta como ampliaciones de esta ronda. Conservar funciones existentes.
- Continúan pendientes la GPU sin lectura y el desglose de RAM vía Shizuku. Diagnosticar antes de cambiar la medición y conservar la alternativa pública de Android.
- Atrás debe recorrer la navegación anterior dentro de las herramientas del teclado, manteniendo el menú si se entró por Apps. Desde un acceso directo, regresar a las teclas. Aless descartó explícitamente cerrar la herramienta al tocar el campo de escritura o mover el cursor.
- Priorizar estabilidad, consumo, compatibilidad y una interfaz limpia. Conservar paquete y firma permanente de Pulso. Antes de generar otra APK, revisar el estado de la rama, la bitácora y la paridad de ajustes. No tocar Main, ES oficial ni iOS. Registrar pruebas reales y pendientes en GitHub.

### 570 · Precisión al adaptar el número de bandas

Aplicar la adaptación a cualquier combinación de cantidades de bandas admitidas por WM, tanto al aumentar como al reducir. El paso de 5 a 8 es solo un ejemplo. Conservar lo mejor posible la respuesta original en todo el espectro. Los pasos de 0,1 dB del editor por sí solos no garantizan que el sonido se conserve.

Propuesta pendiente de implementación y prueba. Conservar la curva de referencia sin redondeos intermedios. Si el motor permite añadir filtros neutros sin modificar los existentes, evaluar esa opción primero. Si se redistribuyen las frecuencias, estimar las ganancias sobre un eje logarítmico y ajustar el conjunto según la respuesta combinada de los filtros cuando se conozca. Aplicar los límites y la resolución del motor al final y comprobar el resultado efectivo. Evitar acumular errores al alternar el número de bandas sin editar.

Probar todas las parejas de cantidades admitidas en ambos sentidos, incluidos mínimo y máximo, y recorridos de ida y vuelta como 5 → 8 → 5 con curvas planas, graves, picos y recortes estrechos. Comparar el error medio absoluto y máximo en dB sobre una malla logarítmica, incluyendo los centros originales. Distinguir curva calculada, valores admitidos por Android y resultado físico. No sobrescribir el preset original sin confirmación.

Alcance aclarado por Aless: cualquier cambio de bandas. Incluir cambios de cantidad, altas y bajas individuales, redistribución y edición de frecuencia o ganancia en Bandas y Gráfico. Conservar la precisión interna en todos los casos. Al adaptar la distribución, minimizar la desviación respecto de la curva de referencia. En una edición manual, respetar el valor elegido y actualizar la curva de referencia sin compensar en sentido contrario el cambio de sonido solicitado. Probar operaciones individuales y secuencias mixtas.

### 570 · Recuperación al desbloquear · en desarrollo
Aless informó que tras unas dos horas bloqueado tuvo que desactivar y reactivar las burbujas. La 569 conservaba la selección activa solo en memoria y rechazaba los reinicios de servicio sin intent. En QA se añade recuperación del último conjunto confirmado al reiniciar Android el servicio en primer plano. Ocultar, detener o perder permiso debe impedir la restauración. No se inicia tras reiniciar el teléfono. Falta ejecutar la prueba de reinicio simulado y verificar el bloqueo prolongado en el dispositivo, incluido el caso en que el fabricante impida el reinicio del servicio.

### 570 · Punto de recuperación en QA · 1 ene 2027

Aless autorizó implementar los acuerdos. Integrados el acordeón y el lápiz de presets, confirmación de reemplazo, decimales en la curva, adaptación 3–20 con referencia de sesión, navegación al menú de origen y ajustes rápidos con avisos de temperatura. Se añaden fuentes GPU con identificación explícita y lectura más tolerante del resumen de RAM. Continúa la validación. La primera ejecución local de las 12 suites EQ registró 95 pruebas correctas. Aún sin APK verificada. Probar en el REDMAGIC el desbloqueo tras dos horas, tanto con el candado de Recientes como sin él. No asumir que Android relanzará un servicio detenido por el fabricante.

### 570 · Segunda integración

Se añade control directo de cantidad en el acordeón y en Configuración, sin impedir altas manuales al alcanzar el límite antiguo. Separa la interpolación visual de la ganancia aplicada. El código de navegación real compilado superó las cinco pruebas JUnit. Dos pruebas del filtro de RAM compiladas con Gradle y ejecutadas con JUnit pasaron en Linux. No se dispuso de todas las dependencias del entorno de pruebas de IME sin conexión, por lo que se incluyen ambas tareas completas en Actions. Se incorpora un caso del actualizador 569 → 570. Verificar esta revisión antes de entregar.

### 570 · Recuperación del 1 de enero de 2027

La ejecución 53160226071 se detuvo al exigir que Agregar banda se bloqueara con ocho bandas. El editor ya permite altas hasta veinte. Se amplía la prueba de interfaz para añadir una novena banda a 777 Hz, verificar su ganancia y comprobar el bloqueo al llegar a veinte. Se conserva la verificación de frecuencia duplicada. En la ronda local anterior pasaron 126 pruebas de app, incluidas la recuperación simulada del servicio y la selección de 570 desde 569. La tarea Gradle del módulo shell no resolvió collection-jvm 1.4.2 sin conexión. Sus dos pruebas compiladas pasaron mediante JUnit.

### 570 · Validación de la candidata ARM64 del 1 de enero de 2027

La fuente de la APK es [a011900598](https://github.com/Aless-sz/WM/commit/a011900598c991b4838704446f28a7ac34aad6a0), rama `qa/pulso-arm64`. El punto de control posterior solo incluye documentación y pruebas. La compilación local usa `:app:assembleIntlFast`, sin conexión, con los mismos parámetros de Pulso que la [ejecución 53196054293](https://github.com/Aless-sz/WM/actions/runs/53196054293). La firma se aplica en privado.

#### Pruebas reproducibles de curvas

- Se ejecutaron los dos casos nuevos de `MediaEqCompatibilityTest` con JUnit 4.13.2 contra las clases de lanzamiento. La primera prueba genera 1.800 perfiles con el formato entero de la 569, incluidas bandas rápidas reubicadas, y comprueba que la 570 los lee y guarda sin cambios. No se usaron datos personales.
- La segunda prueba cubre 648 conversiones entre 3 y 20 bandas para dos familias de curvas. Se compara el nivel del editor en una malla logarítmica de 257 puntos más las frecuencias originales, sin duplicados. Las 342 conversiones a igual o mayor cantidad conservaron todos los niveles muestreados. Para cada perfil se promedian los errores absolutos de sus 153 reducciones.

| Curva | Media de las reducciones | Máximo puntual | Media al pasar de 8 a 5 |
| --- | ---: | ---: | ---: |
| Suave, amplitud de 3,5 dB | 0,490 dB | 4,6 dB | 0,259 dB |
| Alternada entre ±5,7 dB | 2,455 dB | 8,9 dB | 2,137 dB |

Estos resultados describen el modelo por tramos antes del procesamiento de Android. La reducción puede perder picos. Para conservar una curva compleja, guardar el preset antes de reducir. Volver a la cantidad inicial en la misma sesión y sin editar recupera la curva de referencia.

#### Firma y comprobaciones locales

- Variante `intlFast` sin depuración, `com.wasimaster.wmkeyboard.eqpulso`, código 570, versión `0.6.9rc1-EQ.11`. ABI exclusiva `arm64-v8a`. Se conservan paquete y certificado documentados para 569. Sin cambios en los manifiestos fuente ni en la configuración Gradle de la app respecto a 569.
- Firma v2 y v3 con un solo firmante. SHA-256 del certificado `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a`. Alineación de 16 KiB, ZIP y notas de 570 comprobados. Se revisaron el servicio IME, el ecualizador, el monitor y las clases de navegación. Las 5.458 entradas se compararon byte a byte antes y después de firmar. Hay 14 archivos DEX y 7 bibliotecas nativas.
- SHA-256 local sin firma `912bd0b5f8fc313419f8febee5526d0c5f708ee928e996f1046837c914322891`.
- Entrega privada en la conversación de Aless, `WM-Keyboard-EQ-570-arm64.apk`, 263.683.415 bytes. SHA-256 firmado `ef7a40352e8163712f228e0b935fd705796e189d04093ceff87f634d14ad6ba3`. No se creó una publicación de GitHub. El artefacto sin firma de Actions no sirve para instalar.
- Con las clases compiladas para la candidata pasaron 5 pruebas de navegación, 2 de procesamiento de RAM y 101 del actualizador, incluida la selección de 570 desde 569. El propio verificador de Pulso reconoció la ABI y el código del archivo firmado. Parte de estas suites se solapa con las de Actions.
- Actions aprobó las etapas de EQ, ajustes e idioma, navegación, RAM y las pruebas de app, incluidos indicadores y actualizador. Al cerrar la entrega privada seguía el empaquetado independiente sin firma en el servidor. Consultar la ejecución enlazada para su estado final.

#### Pendiente en REDMAGIC 11 Pro

Instalar encima de 569 sin desinstalar. Revisar los presets existentes antes de guardar cambios. Probar el lápiz, el alta de una novena banda y el retorno a Apps. Activar indicadores, bloquear durante dos horas y comprobar si reaparecen al desbloquear sin abrir Recursos. Las pruebas simuladas de recuperación llaman a `recover()` y no garantizan que el fabricante reinicie el servicio. Al revisar el código se identificó un caso límite pendiente de reproducir. Si Detener llega a un proceso nuevo con el contexto de sesión aún nulo, la selección puede permanecer guardada aunque el servicio se detiene con `START_NOT_STICKY`. Comprobar también Ocultar, Detener y la retirada del permiso de superposición. Pendientes la lectura física de GPU y RAM con Shizuku, la respuesta acústica real y la fluidez en el dispositivo.

### 571 · Corrección de bandas y ayuda en cero · 1 de enero de 2027

Aless informó que Plano dejaba ganancias en bandas adicionales, que la primera frecuencia podía saltar de 31 a 1.000 Hz y que era difícil centrar el deslizador. Se reprodujeron los dos primeros fallos con el modelo de la 570. En una curva de 31, 63, 125, 250, 1000, 2000, 4000 y 16000 Hz, Plano se mostraba activo aun con +4 dB en 31 Hz. Con todas a cero, reducir a 5 comenzaba en 250 Hz y reducir a 4 comenzaba en 1000 Hz.

- Plano, Graves y Suave ahora aplican los rangos de los tres controles rápidos a todas las bandas. La detección del preset compara la curva completa. No se cambia la biblioteca de presets ni se modifica el preamplificador.
- Al reducir se mantiene el primer corte de graves y se favorece una separación logarítmica entre soluciones de igual error. Si una curva anterior empieza por encima de 160 Hz, el próximo cambio de cantidad añade 31 Hz con la misma ganancia inicial. Se mantiene la referencia sin acumular redondeos. La fila vuelve al inicio al cambiar el número de controles.
- La zona táctil de 0 dB equivale al 5 % del límite positivo con mínimo de 0,35 dB. Para salir se necesita 1,6 veces esa distancia. Al entrar se solicita una pulsación háptica de Android. Tocar la ganancia sobre una barra restablece solo esa banda. El editor y los botones de ajuste fino del gráfico permiten ±0,1 dB.
- Pasaron 33 pruebas JUnit sobre las clases de lanzamiento de core/content, con 1.800 perfiles enteros de compatibilidad. La curva de ejemplo comienza en 31 Hz con 4, 5 y 10 bandas. Reducir sigue siendo una aproximación. Conservar la primera banda puede costar detalle en otras frecuencias. No son mediciones de audio real.

Pendientes en este punto de control los ensayos de interfaz, la firma y la verificación de la APK 571. En el REDMAGIC comprobar la intensidad de la vibración, el arrastre y la lectura de presets al instalar sobre la 570.

### 572 · Rendimiento de Pulso · 1 de enero de 2027

Al retomar se recuperó la fuente 571 desde 6a1be6977f. Antes de la interrupción la 571 compiló y se firmó, pero no quedó una copia disponible para entregar. Se avanza directamente a 572 para conservar la identidad de esa compilación. Se puede pasar de 570 a 572 sin instalar la 571.

- El gráfico reutiliza etiquetas y el estilo de línea. El arrastre vertical evita recalcular Hz y se crea un punto solo al cambiar el valor. La adaptación de cantidades calcula una vez el logaritmo de cada extremo por reducción. Se añadió una prueba con ganancias diferentes para 8 → 5 → 10 → 8, incluida la coincidencia entre la vista previa, la curva activa y las preferencias.
- Los indicadores numéricos conservan las muestras sin invalidar la vista cuando color, alerta, configuración y texto siguen iguales y el historial está cerrado. El historial visible y los modos de gráfico y arco se siguen actualizando. La consulta del permiso acompaña al muestreo en el hilo de trabajo. Se mantienen los intervalos elegidos. El análisis de CPU lee solo los contadores necesarios y la lista de historial se copia una vez sin modificar la instantánea anterior.
- Pasaron 26 pruebas locales de MonitorModel y PhoneRam. Microprueba en OpenJDK 21 de escritorio, con ocho núcleos simulados y una fila de totales, lista de 120 muestras, 800 iteraciones de calentamiento y 5 lotes de 2000. En el lote de tiempo mediano las asignaciones por consulta de CPU total pasaron de 16.472 a 1.448 bytes. Al incorporar una muestra pasaron de 1.536 a 520 bytes. Esto solo mide esas operaciones de la JVM. Faltan mediciones de consumo, memoria y fluidez reales en Android.
- Aless confirmó que funciona la burbuja de GPU. En las capturas se ve 43 °C a las 20:59 y 47 °C a las 23:26. En la segunda la CPU indica 48 °C. No se identificó cuál de las dos fuentes de GPU proporcionó la lectura. Se conserva la ruta de sensores sin cambios. La primera captura muestra una diferencia de 5,99 puntos de memoria entre la burbuja (50 %) y REDMAGIC (44,01 %). La batería coincide en 40 °C. La burbuja usa totalMem y availMem. No se aplica una corrección fija ni se supone cómo calcula REDMAGIC su porcentaje.

Quedan por verificar la interfaz, la APK firmada y el comportamiento físico de 572. No publicar la clave ni artefactos de firma. Para repetir localmente usar las opciones de la tarea de 572 en el flujo de verificación de Pulso.

#### 572 · APK privada verificada el 1 de enero de 2027

Fuente [f55565914b](https://github.com/Aless-sz/WM/commit/f55565914b52667e99d966be7053a471fbcf8202). La revisión posterior solo añade el caso de redibujado y este registro. Compilación local sin conexión de `:app:assembleIntlFast` en 9 min 10 s. No se ejecutó otra compilación en Actions ni se creó una publicación.

- 105 pruebas de EQ en 14 suites de Gradle, incluidos los casos Robolectric, sin fallos, errores ni omisiones. Comprobados Plano, Graves, Suave, restablecer una banda, arrastres, vibración solicitada una vez por entrada en cero y ajuste fino. Las 33 comprobaciones parciales anteriores están incluidas en las 105.
- El caso 8 → 5 → 10 → 8 comparó la vista previa, la curva aplicada por la app y los datos guardados. En el ejemplo de la prueba, a 5 se obtienen 31, 125, 1000, 4000 y 16000 Hz con +3,2, +1,8, −0,7, +1 y +2 dB respectivamente. Se contrastó con las 20 particiones que mantienen ambos extremos. La diferencia absoluta media ponderada fue de 0,29 dB y la máxima de 0,7 dB solo para este ejemplo. A 10 se conservaron los niveles de la referencia en cada Hz entero de 20 a 16000. Al regresar a 8 en la misma sesión sin editar se recuperó la curva inicial exacta.
- 47 pruebas JUnit de indicadores, RAM y recursos sobre las clases compiladas, incluidos los casos Android simulados de bloqueo, recuperación y actualización de alerta aunque no cambie el texto redondeado. Las 26 comprobaciones parciales previas están incluidas. 103 pruebas JUnit del actualizador, incluidas las rutas 570 y 571 a 572. Se confirmó la ABI del archivo firmado mediante el propio verificador.
- Paquete `com.wasimaster.wmkeyboard.eqpulso`, código 572, versión `0.6.9rc1-EQ.13`, ABI única arm64-v8a, no depurable. Firma v2 y v3 con el certificado de Pulso de la 570. SHA-256 del certificado `14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a`. Se comprobaron manifiesto, notas, alineación de 16 KiB, integridad y contenido de las 5458 entradas, 14 DEX y 7 bibliotecas nativas.
- SHA-256 sin firmar `32f683326bb12dd8728c8ca59a94ab1e99c64e4290a94dafd8614049290a5853`. APK firmada guardada en privado para Aless como `WM-Keyboard-EQ-572-arm64.apk`, 263.687.511 bytes. SHA-256 `32d4350313412efcdd73a02ec0f06482d5aed452ec8104475e2b8d1dbe362c8c`. No recompilar para distribuir bajo el mismo código.

Pendiente en el teléfono instalar sobre 570, probar la sensación del centro, los tonos de alerta, la fluidez, audio real y la recuperación tras bloqueo largo. No se aplicó una corrección artificial de RAM.

## Pulso 573 · RAM sin Shizuku · 2 de enero de 2027

Base 3f6ae9573e454a005ecc30c32311cec10df78751, rama qa/pulso-arm64. En la captura del Motor del sistema, RAM mostró 50 % y REDMAGIC 44,01 %. Son 5,99 puntos entre los valores visibles. El redondeo y el momento de muestreo limitan la comparación. La fórmula del fabricante sigue sin confirmarse. No aplicar una resta fija ni inferir el consumo del teclado de estos porcentajes.

- RAM mantiene el porcentaje sobre la memoria accesible de Android con totalMem y availMem. DISP. sigue mostrando la disponible. Comparar RAM evita reutilizar la muestra de hasta 450 ms de las burbujas y consulta ambas fuentes consecutivamente fuera del hilo de interfaz.
- RAM Linux (RAM L) es una burbuja independiente, desactivada inicialmente. Solo se lee /proc/meminfo al solicitar la comparación o al vencer el intervalo de esa burbuja visible. Se calcula 100 × (MemTotal − MemAvailable) / MemTotal. MemFree y Cached se muestran por separado si están disponibles. No se vuelve a descontar la caché. Falta de acceso o datos inválidos dejan la lectura sin valor. Sin cambios de permisos, root, datos por aplicación ni accesos de red para esta medición.
- Shizuku sigue siendo opcional. Solo el botón de comparación avanzada autorizado solicita el resumen de procesos en caché. Su fallo no altera los otros resultados. No se ha probado el servicio en este dispositivo.
- Referencias de implementación en [Android MemoryInfo](https://developer.android.com/reference/android/app/ActivityManager.MemoryInfo), [política de Android 16](https://android.googlesource.com/platform/system/sepolicy/+/android16-qpr1-release/private/app.te) y [MemAvailable en Linux](https://docs.kernel.org/filesystems/proc.html). La política del fabricante puede variar.
- Pruebas iniciales en JVM, 30 de PhoneRam y MonitorModel correctas y 100 muestras locales de Linux válidas. La prueba que reproduce ambos porcentajes usa entradas sintéticas. No identifica el cálculo del fabricante.
- Pendiente en el REDMAGIC con Shizuku apagado, activar RAM y RAM Linux, abrir el Motor del sistema y contrastar las tres cifras en reposo y tras abrir aplicaciones. En Recursos → Comparar RAM revisar también el detalle y Actualizar. Confirmar que tras apagar la pantalla no hay sondeo de las burbujas y que al desbloquear vuelven a funcionar.

### Verificación y entrega privada de la 573

- Código 923678f607b61ce197f4887a88bd93c33d8547f3. Compilación local :app:assembleIntlFast correcta con Gradle 9.8.2 y JDK 21, sin instalar NDK ni CMake. Se usaron las bibliotecas nativas del proyecto. Android Code Studio en el teléfono no se ha probado para compilar esta rama.
- Se ejecutó JUnit directamente sobre las clases de la compilación. Corregida la configuración local de pruebas para evitar conflictos de dependencias, incluir los recursos de prueba y usar el SDK fuera de Robolectric, pasaron 55 pruebas de recursos e indicadores (incluyen las 30 iniciales) y 125 del actualizador. Otra prueba local con Robolectric API 34 y el núcleo Linux del entorno comprobó RAM, RAM L y DISP. juntas sin Shizuku. Con 8 GiB simulados y 4 GiB disponibles dio 50 %, y la consulta manual nueva con 2 GiB disponibles dio 75 %. No es una medición del REDMAGIC.
- WM-Keyboard-EQ-573-arm64.apk, 263.687.511 bytes, com.wasimaster.wmkeyboard.eqpulso 573 (0.6.9rc1-EQ.14). Firma v2 y v3 con certificado SHA-256 14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a. Verificados el paquete, las notas, los componentes, el código nuevo en DEX, la integridad ZIP, alineación de 16 KiB y ABI única arm64-v8a también mediante PulsoReleases.isArm64.
- SHA-256 sin firmar 72fbf7bd47475e5d75e9bfc898c66d64c5f723819e4fbcf0ded30aee5461fccf. SHA-256 firmado c774bd632376e3f58702dc325fca9ea5bcfb7c625621f841bc8db995305f0412. Archivo privado guardado para Aless. No distribuir otra compilación con este mismo código. Instalación y comparación física pendientes.

## Pulso 574 · Una burbuja RAM, medición en 10 s y décimas de dB

Base 914ac27c6e en qa/pulso-arm64. Al reanudar, el entorno local tenía 561, sin registro recuperable de una compilación terminada de 574. Se actualizó al último registro remoto de la 573 y se recuperó el trabajo interrumpido sobre esa base. Sin cambios en otras ramas.

- En el REDMAGIC el 2 de enero de 2027 a las 01:06 ambas burbujas mostraron 58 % y el sistema 44,84 %. A las 01:07 ambas fuentes indicaron 58,87 %, con 8,76 GiB en uso y 6,12 disponibles de 14,88. No mezclar las dos muestras. La diferencia visible anterior de 5,99 puntos pasó a 13,16. Cambiar el denominador de 14,88 a 14,90 GiB con los mismos 8,76 GiB daría 58,79 %. No explica el desfase.
- El modo de programación de memoria describe gestión de recursos. No se encontró una fórmula confirmada por el fabricante. El [diagnóstico de AOSP](https://android.googlesource.com/platform/frameworks/base/+/master/services/core/java/com/android/server/am/ActivityManagerService.java#12767) incluye cachés de procesos y del kernel además de la RAM libre. No atribuir ese cálculo a REDMAGIC. [Android](https://developer.android.com/reference/android/app/ActivityManager#getProcessMemoryInfo(int%5B%5D)) limita los datos por proceso de otros UID. No descontar dos veces la caché.
- Se retira RAM L del teclado, ajustes y muestreo. Al recuperar el servicio se conserva RAM y, si solo estaba activa RAM L, se usa RAM con su configuración previa o se hereda el estilo de RAM L si no había uno guardado. DISP. sigue independiente. En Recursos → Comparar RAM, Medir en 10 s permite cambiar al panel de sistema sin cerrar el cuadro. Una sola muestra local con hora y contadores agregados, sin sondeo permanente ni Shizuku. Los contadores pueden solaparse. Las dos fuentes se consultan en secuencia. Si se destruye el cuadro se cancela. El sistema puede retrasar la lectura en segundo plano.
- EQ 573 retenía el centro hasta 0,48–1,60 dB según el rango. Ahora se entra en cero a 0,04 dB y se sale a 0,08 dB, con retención de 0,06 dB respecto de las demás décimas. Función compartida en barras y gráfico. No cambian el formato de presets ni el rango. El gráfico también permite iniciar un movimiento más fino.
- 106 pruebas Gradle de EQ en 14 suites sin fallos, errores ni omisiones. Barridos ascendentes y descendentes con ambos signos para ±6, ±10, ±12, ±15 y ±20 dB. Prueba de gesto con ida y vuelta por cada décima de 0,1 a 0,5, ruido de ±0,07 y una solicitud de vibración por entrada. Pendientes al guardar este punto la validación de la app, la firma y la prueba táctil real.

### Pulso 574 · Verificación y entrega privada

Código 29dc7d45b6bb32e7e864db3684f22ffeafd09b0d. Una compilación local assembleIntlFast correcta y un único APK firmado. 292 pruebas aprobadas en total, 106 del EQ, 60 de recursos e indicadores y 126 del actualizador. Para la app se usó JUnit directamente con las clases compiladas, Robolectric API 34 y el SDK de compilación. Se probaron ambas burbujas previamente activas, solo RAM L, permiso revocado, cancelación, lectura manual y temporizada, y rutas de actualización 570–573 a 574.

Prueba adicional fuera de JUnit con el código compilado, fuente Android simulada y /proc/meminfo del entorno Linux. Una lectura a los 10 001 ms, seis contadores opcionales y cero lecturas tras cancelar antes del vencimiento. No equivale a verificar el planificador del REDMAGIC.

- WM-Keyboard-EQ-574-arm64.apk, 263 703 895 bytes. com.wasimaster.wmkeyboard.eqpulso 574 (0.6.9rc1-EQ.15), solo arm64-v8a, no depurable. Verificados los componentes del manifiesto, las notas, alineación 16 KiB, ZIP, 14 DEX y siete bibliotecas. Confirmada la ABI también con PulsoReleases.isArm64.
- Firma v2/v3. Certificado SHA-256 idéntico al de 573, 14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a. SHA-256 sin firma 411bb905b45069e882c54c71a5cbb21de8fa1253fc97bd1dee31622e18eeb4b2. SHA-256 firmado 21a7f36a1dd18ffde239288a9a1ef7657ff436418d6b335f230447a708d085ec. Guardado en privado. No sustituir por otra compilación del mismo código.
- Pendientes en el REDMAGIC la actualización efectiva sobre 573, la sensación del arrastre y vibración al pasar por cero, y comprobar que el temporizador se ejecuta a tiempo al cambiar a Motor del sistema desde Recientes. Contrastar varias muestras y sus horas con la pantalla del fabricante, sin asumir que las dos aplicaciones actualizan al mismo instante.
