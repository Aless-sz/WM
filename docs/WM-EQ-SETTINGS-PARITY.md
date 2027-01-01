# Auditoría de ajustes de WM-ES frente a EQ Pulso 566 (31 dic 2026)

## Base de comparación

- WM-ES: `4cd589f8e12297cafaa384187a432fbac1cea69a`, edición 0.6.9.
- Pulso 566: `9bf35d03c5007afd9dc057be145fe4f76878200c` (código de producto compilado en e677e755e1).
- Ancestro común `8fec63065cfb119b59cfb3848b82443821103695`; ES trae 234 commits y Pulso 64 desde ese ancestro. La diferencia directa es de 2.421 archivos (no solo ajustes). Las mejoras de EQ, recursos y Shizuku viven en Pulso; no se copia la rama ES entera.
- Comparación estática de las rutas de SettingsRoutes.kt, registros composable de MainActivity.kt, identificadores R.string y CommonR.string de SettingsSearch.kt, y claves DataStore tipadas literales de SettingsRepository.kt. Las rutas son patrones, los identificadores pueden ser títulos, ayudas, enlaces o subtítulos, y una clave de preferencia no equivale a una función. Esto no sustituye usar cada pantalla en Android ni cubre preferencias de archivos/almacenes externos o registros generados.
- Rutas direccionables: 199 ES, 198 Pulso 566; solo falta `appearance/animations`. Teclas alternativas (`keypress/alternates`) existe en ambas.
- Índice de búsqueda: 3.810 identificadores de cadenas distintos en ES, 3.708 en EQ; 105 exclusivos de ES, tres exclusivos de EQ (acciones de importar archivo/paquete/carpeta de sonidos, que el ES nuevo reorganiza).
- Preferencias DataStore literales: 1.763 ES, 1.730 EQ, 33 solo ES. No se encontró una clave literal del repositorio exclusiva de EQ; sus preferencias propias se guardan en módulos/almacenes distintos. No confundir estos conteos con número de controles.

## Restaurado en 567

| Categoría | Hallazgo y corrección |
| -- | -- |
| Inicio y todas las páginas | Se portó el valor predeterminado de visibilidad de ajustes ocultos de ES / upstream `e57ebfaa3` (#1769). La clave `settings_hidden_rows` conserva cualquier selección explícita, incluido false. No se altera el nivel ni se activa otro ajuste. |
| Pulsación de tecla | La ruta Teclas alternativas ya existía y es ADVANCED. No se replica ni se altera el motor de pulsación larga. Con el valor predeterminado nuevo, Estándar muestra «1 ajuste más» que la despliega. En Todo ya era visible. Si la invisibilidad se guardó explícitamente, Acerca de → Aplicación → Mostrar dónde están ocultos los ajustes permite cambiarla. |
| Portapapeles → Chips | Portado el ajuste real #1848 de `d736520a5` (preferencia `clipboard_entity_icons_keep_chips`, ajuste en la pantalla, búsqueda, icono, ayuda traducida, persistencia y predicado consumido por el panel). Solo actúa con detección habilitada; por defecto continúa apagado. Buscar y plegar el historial conservan sus reglas. |
| Apariencia → Barra de herramientas | Portado el acceso de `8f67c1046` (#413) a Escritura → Sugerencias con el resaltado de la fila y entrada de búsqueda. No se altera el teclado, el orden de herramientas ni las preferencias. |
| Recursos propios de EQ | Quita únicamente Subir/Bajar; deja Izquierda/Derecha y arrastre real, conservar/guardar/cancelar posición, paso de toques y gráficos. Se indica que para mover verticalmente cuando el paso de toques está activo se debe desactivarlo temporalmente. |

## Inventario de diferencias restantes (no migradas en 567)

Las 33 claves exclusivas detectadas en ES, más referencias de búsqueda cuya clave se define fuera de ese archivo o no es una preferencia, apuntan a estas siguientes etapas. La columna de commits es una guía de procedencia, no una afirmación de que se pueda aplicar una sola revisión sin sus dependencias. El ajuste de chips de arriba elimina una de las 33 diferencias.

| Familia | Ajustes o claves nuevas en ES | Ruta de migración |
| -- | -- | -- |
| Escritura / capitales | `auto_capitalize_word_parts`; mantener Mayús tras enviar | `959bb4717`, `091bbf40b`; revisar todas las rutas de InputConnection, VoiceCasing y pruebas de Mayús, preservar excepciones de campos sensibles. |
| Escritura / deslizamiento | dos pulgares solo palabras conocidas; `divided_flick_keys`; borrar con un dedo | `9c7defd41`; revisar GestureSettings, DuetWord, KeyboardScreen y entradas de gestos. Los nuevos rótulos no implican que el motor previo los soporte. |
| Escritura / hardware | `hw_physical_layout` | `5220465fa`, `ce89ac298`; catálogo, AltGr y tecla muerta; validar layouts externos. |
| Pulsación de tecla / distribución | `corner_hint_source`, `fill_rows`, `letters_rows_on_symbols` | `13a0c81e0`, `4d22cc9a7`, `46bf5260c`; compilador de layouts, editor, KeyboardScreen y panel; no copiar controles sin motor. |
| Apariencia / animaciones | única pantalla ausente: animaciones de sugerencias, teclas, fuerza, ventana emergente, apertura, capas, paneles y velocidad | `e44ba7302` toca 35 archivos: AnimationSettings, BoardAnimations, AnimationPoses/Tiles, KbTheme, KeyboardScreen, WMKeyboardService, SettingsUi, ThemeScreens, ruta, búsqueda, pruebas; merge de base con QA visual en vez de reemplazos aislados. |
| Barra / herramientas / flotante | `tools_keep_in_app`, `toolbox_add_cell`, `toolbox_strip_row`, `floating_button_stay_away`; arrastrar botones de sugerencias | `0a924b560`, `4e99229aa`, `fbc3fcdf2`; revisar ciclo de vida y permisos, conservar ventanas propias de EQ. |
| Idiomas | `secondary_languages_only`, `khipro_semicolon` | `68170ffd4`, revisar packs y SuggestionEngine; pruebas por idioma. |
| Voz / voz asistente | `voice_hold_engine`, `voice_offline_engine`, `voice_incognito_on_device`, `voice_clip_s`, `ai_assistant_voice` | `63bdb275f`, `0f14a434b`, `241b19247`; rutas de audio y privacidad, motores, límites y pruebas offline. |
| Portapapeles | `clipboard_entity_icons_keep_chips` (restaurado) | `d736520a5`. |
| Reloj | formatos propios, formato y distancia relativa | `7bd9faf19`; ClockFormatEditor y códecs de formato. |
| Calendario | `calendar_month_titles`, importar/exportar ICS | `5968ea355`, `ef9b27052`; CalendarBackend, formatos y permisos. |
| Lanzador | `launcher_app_notes` | `b2280e0fb`; AppCatalog, CaptureField, estado y copia selectiva. |
| Escritura a mano | `handwriting_onyx_pen`, `handwriting_full_screen_bar_x`, `handwriting_full_screen_bar_y` | revisar backend de tablet/lápiz y el nuevo SDK, variantes soportadas y estado de pantalla. |
| QR | `qr_scan_keep` | `c92e9e62d`; no añadir un historial de QR sin revisar límites y flags sensibles. |
| Corrector | `spell_checker_all_languages`, `spell_checker_engines_first`, `spell_checker_min_word_length` | `0c63d90fb`, `2ec949c97`; actualiza servicio de Android y proveedores. |
| Navegador / ahorro de datos | `browser_keep_history`, `browser_tall`, `browser_text_zoom`, `browser_open_search_results`, `browser_bookmarks`, `data_saver_browser`; borrar datos, motor de búsqueda | `bbb21516e`, `309deab71`; navegador completo (no existe BrowserToolSettings en 566); WebView, red y seguridad. |
| Privacidad / notificaciones | bloqueo de herramientas; icono de mensajes | `4f63dd9ef`, revisar AppLockTargets, AppToast y reglas de bloqueo; no modificar seguridad solo por paridad de botones. |
| Sonido / háptica | importación reorganizada en ES (acción y descripción), funcionalidades de importación por archivo/pack/carpeta existentes en EQ | `f60919165`, no eliminar capacidades ni simular compatibilidad del catálogo. |

Las familias compartidas en el nivel de rutas también abarcan temas, fuentes, iconos, filas, modos, diccionarios, emojis, vocabulario, notas, tareas, IA, complementos, extensiones, copias y sincronización, red, permisos, accesibilidad, herramientas y about. La comparación de los índices no demuestra igualdad de sus implementaciones internas, animaciones, valores predeterminados, permisos, recursos locales ni estilos. Queda una integración deliberada sobre una base WM-ES más nueva después de validar los cambios propios de EQ.

## Observación de las copias de seguridad

Las preferencias `key_sound`, `key_sound_style`, `key_sound_volume`, `key_sound_custom_id`, `key_sound_pack_id` y `key_sound_pack_by_layout` sí se exportan por el mapa tipado DataStore de SettingsBackup.kt. ConfigBackup.Section no contiene una sección SOUND o SOUND_PACKS ni en ES ni en 566. Los archivos importados de pulsación y los paquetes viven en almacenes de audio privados, no en el mapa JSON. Una instalación limpia puede recuperar referencias sin los archivos físicos; una actualización sobre la misma instalación debería conservarlos. No se inventan archivos ni se cambia el esquema de copias en 567. La migración debe preservar IDs, validar tipos y tamaños, evitar rutas arbitrarias y añadir una sección explícita opcional de exportación/restauración con pruebas de redondeo. Un backup que nunca llevó esos bytes no permite recuperarlos.

## Pruebas y entrega

- Antes de empaquetar: verificar referencias y preferencias nuevas, 3 estados del nivel de ajustes, round-trip de preferencias booleanas y la condición combinada de chips, regresión de arrastre/ajustes de Recursos, enlace a sugerencias y selección de actualizador 566→567 ARM64. La prueba estática de rutas no equivale a interacción en dispositivo.
- CI prepara APK no firmada; debe conservar `com.wasimaster.wmkeyboard.eqpulso`, solo arm64-v8a, code567 / EQ.8, base 0.6.9rc1 y conservar la firma de Pulso fuera del repositorio. No se declara ninguna prueba de CI ni firma como terminada en esta nota de implementación.
- QA real pendiente: actualizar desde 566 sin desinstalar; verificar configuraciones actuales, abrir Pulsación de tecla y desplegar «1 ajuste más»; comprobar la apertura de Teclas alternativas, teclado y pulsación larga; probar el modo explícitamente oculto y Todo; activar/desactivar iconos, chips y la detección del portapapeles con texto de prueba no sensible; abrir enlace de Sugerencias; mover verticalmente las burbujas, cambiar lado, guardar/cancelar, alternar paso de toques; verificar EQ en los modos y salidas ya probados.

## Resultado de CI (31 dic, hora de Chile)

- Teamily confirmó de manera independiente la causa de Teclas alternativas (valor predeterminado de visibilidad) y la ubicación exacta de los controles Subir/Bajar. Su propuesta posterior de traducción masiva identificó 3.378 claves candidatas con texto inglés compartido y coincidencia de marcadores; se difiere para otra revisión. No se aplicó su ayuda de visibilidad porque decía erróneamente que el ajuste queda apagado de forma predeterminada. La 567 contiene ayuda española específica y el comportamiento correcto, además de los ajustes funcionales de Portapapeles y Sugerencias.
- Run [53058012583](https://github.com/Aless-sz/WM/actions/runs/53058012583): 89 pruebas EQ pasaron, pero el compilador de Compose rechazó leer settings.watch desde el bloque no componible de registro de filas. Corregido en `a9dc4bcef34ab2c9fccf7fca7ebd62bc73ff9576`, leyendo el estado en el ámbito componible sin cambiar los valores predeterminados.
- Run [53060416388](https://github.com/Aless-sz/WM/actions/runs/53060416388): código de producto compilado correctamente; la tarea de pruebas host testIntlFastUnitTest no existe, por lo que la subida estaba correctamente bloqueada. Se corrigió el flujo a testIntlDebugUnitTest, antes de empaquetar, conservando los cuatro grupos de pruebas; se omitieron únicamente tareas nativas de host que esas pruebas no usan.
- Runs [53063419366](https://github.com/Aless-sz/WM/actions/runs/53063419366) y [53065846549](https://github.com/Aless-sz/WM/actions/runs/53065846549): 65 pruebas de app, 59 aprobadas y 6 bloqueadas al inicializar el índice de ajustes. El diagnóstico confirmó el alias legítimo de recursos app/common `common_special_access_install_updates_body`, mismo ID 2131822889 y mismo nombre, rechazado por una comprobación del arnés XML. Se permitió únicamente la repetición del mismo nombre, manteniendo el rechazo de nombres distintos con igual ID y leyendo el overlay Pulso con su precedencia. Se añadieron pruebas de alias, colisión real, idioma de overlay y búsqueda de las dos funciones recuperadas.
- Run final [53067963932](https://github.com/Aless-sz/WM/actions/runs/53067963932), fuente exacta `96caf28929903b62a6a487f1149a24ba09eddebd`: **89 pruebas de EQ y 68 pruebas de app aprobadas**, sin fallos ni omisiones; también pasaron las suites de registro de herramientas flotantes y paridad de ajustes. Compilación :app:assembleIntlFast en 15 min 34 s. Comprobados manifiesto (paquete Pulso, code567, 0.6.9rc1-EQ.8), carga nativa ARM64 exclusiva, etiqueta española, permiso de audio y ausencia de depuración; notas coincidentes, ZIP íntegro y APK no firmada. Artefacto 18374541111, SHA-256 APK no firmada `6de9de0b25651f977465ce1cdcf078b2ae0d5c280e00ac1e9b7b3ec442c60cea`; todavía no validada firma ni instalación física en esta nota. La clave de firma permanece fuera de GitHub.
- No se utilizaron capturas inventadas. El entorno local de auditoría no disponía de un Android SDK/emulador ni teléfono conectado; las pruebas instrumentales JVM no sustituyen comprobar pantalla y audio en el RedMagic.

### Siguiente etapa

El análisis de archivos desde el ancestro común muestra 2.346 rutas de archivo modificadas por ES y 105 por Pulso 566, con solo 30 rutas de archivo que ambos modificaron. No equivale a 30 conflictos garantizados; son 30 superficies que requieren inspección manual, entre ellas WMKeyboardService, KeyboardScreen, SettingsRepository, MainActivity, manifest/build.gradle, actualizador, herramientas flotantes y multimedia. La paridad completa requiere una integración de base WM-ES 0.6.9 en una rama aislada, no copiar botones sin sus motores; demostrar conservación de EQ, Shizuku optativo, firma, datos, copia de seguridad, ajustes y pruebas reales. 567 queda como candidata estrecha y verificable.

## Revisión 568 · 1 de enero de 2027

Se tomó la entrega 567 de `6667299fce7de8779abd8a51394e9579b0df6214`. La referencia de WM-ES sigue en `4cd589f8e12297cafaa384187a432fbac1cea69a`. Se compararon los literales de rutas, las referencias de cadenas de búsqueda y las claves de DataStore en ambos árboles. Se comprobó que ninguno de estos tres conjuntos pierde entradas de la 567.

| Medida estática | WM-ES | 567 | 568 | Solo en ES frente a 568 |
| --- | ---: | ---: | ---: | ---: |
| Rutas de SettingsRoutes | 199 | 198 | 198 | 1 |
| Identificadores de SettingsSearch | 3810 | 3712 | 3718 | 97 |
| Claves tipadas literales en SettingsRepository | 1763 | 1731 | 1734 | 29 |

Los identificadores incluyen subtítulos. Las cifras no cuentan funcionalidades ni demuestran equivalencia visual. La única ruta nueva pendiente sigue siendo `appearance/animations`. Se mantienen los ajustes de chips, visibilidad y sugerencias de Dot Lux y la retirada de Subir/Bajar de las burbujas.

### Cambios selectivos de WM-ES

- De `0a924b560` se incorporaron `toolbox_add_cell` y `toolbox_strip_row` con sus controles, búsquedas, persistencia y comportamiento del teclado. Por defecto se conserva el botón + cuando quedan herramientas disponibles y se oculta la fila opcional. El arrastre admite herramientas integradas y botones propios, conserva los botones ocultos y permite ordenar ambos lados de las sugerencias.
- De `959bb4717` se incorporó `auto_capitalize_word_parts` con el reconocimiento de separadores y el uso en pulsación y dictado. Está desactivado de inicio y depende de iniciar cada palabra con mayúscula. La lectura adicional de los dos caracteres anteriores se evita si el campo es de contraseña, dirección, URL o filtro. Se revisaron las rutas de dictado que vuelven a aplicar mayúsculas al corregir texto.
- Se adaptaron las entradas de búsqueda a los archivos de Pulso, los diez textos nuevos al español y la lectura del estado de mayúsculas al ámbito componible. No se importaron los recursos completos de ES ni su configuración de empaquetado.

### Pendientes

Quedan las familias del inventario anterior salvo los cambios expresos de 567 y 568. En particular, no se ha portado el sistema general de animaciones, la opción de mantener Mayús tras enviar, la gestión de herramientas dentro de la app ni la separación del botón flotante de otras ventanas. Los archivos de sonido importados siguen sin formar parte de la copia JSON. La siguiente integración debe conservar los cambios propios de EQ, las restricciones de campos privados y los ajustes existentes, y medir el comportamiento en hardware antes de afirmar paridad.

## Revisión 570 · 1 de enero de 2027

En la QA de Pulso siguen pasando las 37 pruebas seleccionadas de Ajustes (registro, herramientas flotantes y preferencias) y las tres de partes de palabras. Atrás conserva el origen de Apps, carpeta y desplazamiento. Abrir un acceso directo sigue permitiendo volver a las teclas. No se cambió la reacción al tocar el campo de texto. Las animaciones de EQ son locales. Siguen pendientes los componentes generales de WM-ES enumerados en la revisión anterior.
