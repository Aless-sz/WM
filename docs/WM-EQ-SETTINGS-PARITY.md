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
