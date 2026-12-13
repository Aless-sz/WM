# WM Keyboard Android → WM-Aless iOS: mapa de brechas

Corte 13 dic. 2026: Android original [`8fec6306`][android], exclusivamente lectura; iOS: [base verificada `16d5de7`][ios] más las deltas con evidencia al pie. No es un informe de equivalencia píxel a píxel, ni de disponibilidad por país. Se cotejan las 18 entradas de inicio, 198 patrones públicos de navegación y los 115 identificadores de herramienta del catálogo `ToolbarTool`, más el comportamiento de superficies prioritarias. Que Android enumere una ruta o herramienta no implica que siempre esté disponible: el original filtra extensiones desactivadas, profundidad, estado y contexto. El anexo agrupa rutas y herramientas, no declara revisada cada combinación de opciones de sus subpantallas.

**Parcial** = existe una parte de la función; **portable** = adaptación razonable con datos ficticios, API pública y permisos actuales (a veces solo en la app); **revisión** = faltan pruebas, consentimiento o decisión de datos/dependencias; **no directo** = condición del anfitrión/sistema o permiso expresamente fuera de alcance. Para evidencia y orden de pruebas: [matriz iOS](IOS_VALIDATION_MATRIX.md), [paridad visual](VISUAL_PARITY.md), [revisión estática](UI_STATIC_REVIEW.md). El último verde Linux no equivale a Xcode ni a interacción en un 14 Pro.

## 1. Correspondencia por familias y oportunidades

| Familia | Android fijado | iOS a este corte | Diferencia portable y puerta de aceptación |
| --- | --- | --- | --- |
| Inicio, categorías, búsqueda | [RootEntries][roots]: profundidad Simple/Estándar/Avanzada y rutas de bundles | [WMSettingsHome][home] agrupa rutas con búsqueda local por etiqueta/palabras clave y enlaza a prueba/activación | P1: etiquetas coherentes, búsqueda no promete opciones ausentes, ayuda contextual por pantalla. El botón del sistema debe seguir siendo ajeno a la app. |
| Letras, símbolos, dígitos, ancho | [BuiltInLayouts][built] y [HiddenRowHolds][holds] | LatAm + QWERTY inglés y AZERTY francés; español tiene asset original; capas de símbolos/números/alternativos y globo iOS. Parte validada solo en revisión histórica | P0: validar escritura, ñ, mayúsculas, globo, símbolos y fila numérica. P1: cotejar peso de cada tecla y signos visibles en el original. Extender teclados sin un diccionario correspondiente exige pruebas independientes, no copiar disponibilidad Android. |
| Tipografía y caracteres secundarios | [KeyboardScreen][keys] 23sp letra, 15,6sp modo, 8,5sp pistas, 9,5dp caja de icono; esquina, escala y offset configurables | Aproximación 23/16/8,5 pt, opción de letra grande, mostrar/ocultar pista, y seis posiciones × tres tamaños dentro de la extensión. Glifos de alternativos nominales 18 pt tras revisión previa | P1: normalizar medidas con viewport 393 pt nominales, cotejar alineación y truncamiento AA/VoiceOver. Validar pistas ajustables con glifos anchos; offset continuo y por tecla no portados. Fuentes de Android/iOS no se declaran idénticas. |
| Dimensiones y una mano | [SettingsRoutes][routes] tamaño por variante, gaps, paneles, una mano, filas laterales; [AppearanceLayoutScreens][layout] | Altura general/compacta, separación y márgenes acotados. Una mano estudiada, sin implementación. No split/floating/persistent Android | P1: comparar alto/márgenes reales, girar con teclado activo. P2: formato local de una mano si cabe en área de extensión; no se mueve la ventana del anfitrión. |
| Popup y pulsación | [AlternatesPopup][alts]: hold y steer, modo clásico, alineación, columnas, padding, escala, mosaicos y movimiento | Hold y desplazamiento, filas/columnas calculadas, selector accesible, preferencias discretas de tiempo, cierre/cancelación y protección del retorno de foco. Columnas por tecla de borrador solo app | P1: comparación de primera celda/mirror y claro/AMOLED, cancelación por giro/cambio de campo. P2: modo y padding visuales acotados; no ejecutar acciones avanzadas del original por tratarse de un alternativo. |
| Barra circular e iconos | [Toolbar][toolbar], [Toolbox][toolbox], [catálogo 115][toolids] | Barra principal de emojis/flechas/símbolos y controles obligatorios; fila secundaria opt-in de cuatro destinos, carpeta acotada, drag/alternativa accesible, 13 imágenes Material suministradas | P1: capturar iconos visibles, contraste, gaps, degradación cuando hay poco ancho, pivotes/Reduce Motion. P1: mostrar herramientas al ocultar fila (sonda 31). P2: presets declarativos de orden/espaciado y más carpetas solo con herramientas implementadas. |
| Sugerencias/chips | [LatinSuggestionChips][suggest]: ajustes tipográficos, chips de corrección y de herramientas/contexto | Tres corpus locales; completados/corrección manual y glide por toque; chip AMOLED legado, no equivalencia de estado, fuentes o sug. inteligentes | P0: campos ordinarios vs URL/correo/seguro, foco y selección; sonda 32 debe retirar resultado viejo. P1: separación/tinta a 393 pt, máximo acceso al texto ya aprobado. No portar chips de OTP/copias, contacto o portapapeles. |
| Escritura/corrección | [SettingsRoutes][routes] predicción, siguientes palabras, aprendizaje, blacklist, hardware, autopilot, Octopus, chips y códigos | Corrección independiente, opt-in y conservadora; contexto derecho desconocido no implica fin del texto, sin aprendizaje del campo ni predicción siguiente. Precomposición aislada solo Linux | P0: no alterar datos cuando el contexto es raro o cambia de campo. P2: progreso con corpus fijo y casos ficticios; no sustituir políticas por “reconstruir” el documento ni ampliar el alcance en campos seguros. |
| Gestos/trackpad/glide | [SettingsRoutes][routes] glide/checkup, espacio y flicks | Glide español por selección explícita (solo local), arrastre de espacio/cursor, gesto de ocultar y barra descendente configurables, guardas de movimiento/cancelación | P0: conservar motor y no reutilizar workspace con datos. P1: probar ciclo de giro, gesto interceptado, foco y cancelación en UIKit. P2: flick local acotado con tabla de acciones inocuas y equivalente AX, nunca introducir acciones de sistema. |
| Temas, contraste, roles | [ThemeSpec][theme] define roles independientes, temas, superficies, material, estados; [apariencia][layout] | Presets, HSV/RGB/hex/21 muestras, formas, radios, borde, presión, AMOLED de sugerencias/alternativos; código v1 local, v2 en vista app sin aplicar | P1: capturas AMOLED/sugerencias/popup e iconos, contraste in situ, no cambiar v1. P2: mejor editor/vista previa en app, selector por rol/material no sensible y diagnosticado; fondos personalizados solo con permiso explícito en el futuro. |
| Transiciones/paneles | [PanelMotion][motion] animación de entrada/salida, capas y pivote | Apertura con máscara/pivote y salida con capa neutra, respeta Reduce Motion según estado comprobado por código | P1: probar interrupción, giro, warning de memoria, retorno de foco AX y ausencia de superficie saliente real. No conservar snapshot del campo ni pantalla. |
| Layout/keymap/gestos en editores | [SettingsRoutes][routes], [LayoutEditorScreens][keyeditor] | Borradores LatAm persistentes, alternativos, columnas por tecla, pesos/orden de la base, flechas y arrastre; nunca se activan | P1: volver a abrir, edición multicapa, límites y cancelación. P2: preview de ancho, opción de restaurar por rol, editor declarativo; no trasladar acciones, JSON ejecutable ni reglas arbitrarias. |
| Emoji/kaomoji/stickers | [SettingsRoutes][routes] categorías, orden, palabras clave, mezclas, kaomoji, packs, editor de stickers | Categorías y buscador local de emoji; no GIF, stickers ni sugerencias de medios, no historial de uso | P1: verificar búsqueda/variantes y cerrar sin afectar host. P2 estudiada: favoritos manuales primero, luego kaomoji estático con recurso licenciado. No tomar fotos ni integrar servidores/cuentas para packs. |
| Herramientas locales | [Toolbox][toolbox], [UnitConvert][units], [catálogo][toolids] | Calculadora/cursor/símbolos en extensión; calculadora, conversor 14 categorías/107 unidades e inspector Unicode en app; diccionario/atajos por consentimiento en los dos ámbitos | P1: si se añade un acceso, que sea real, situado e incluya cancelación. P2: conversor sin estado compartido, timestamp, Fancy/Unicode, repetir texto acotado o mapa de símbolos en app; no insertar al previsualizar ni usar fecha/ubicación correlacionadas. |
| Archivo personal, backup, notas/vault | [SettingsRoutes][routes] backup/manifiestos, sync, notas/todo/storage, diccionario, expander | Almacenes de diccionario/atajos separados; v1 código local manual y archivo JSON visual app-only. No se migran atlas/claves/cuentas ni preferencias cruzadas | P1: instrucciones honestas y restauración/cancelación verificadas. P2: notas o presets app-only con diseño de retención, no replicar entrada ni secretos. No compartir sandbox o restablecer configuración del teclado desde la app. |
| Accesibilidad/privacidad | [RootEntries][roots] mantiene privacidad aun sin bundles; [SettingsRoutes][routes] accesibilidad, privacidad/permisos, AppLock, estadísticas | VoiceOver/Reduce Motion por API pública, visual de la app separado, RequestsOpenAccess=false; controles locales y restricciones por campo | P0: separar contraseña, URL y correo. P1: foco, hit targets, Dynamic Type, contraste, reducción de movimiento y cancelación. No trasladar telemetría, automatización global, overlays o bloqueo de apps. |
| IA y traducción | [SettingsRoutes][routes] proveedores, acciones, tono, historial, memoria, herramientas, MCP y asistencia; [AI roadmap](AI_ROADMAP.md) distingue motor y rutas | Políticas puras de admisión/sesión/liberación; piloto CPU anterior sin modelo. Sin proveedor, inferencia, red, datos de host, memoria de chat o tool calls | P1: asegurar rechazo de tickets viejos, presión y liberación por mismo responsable en pruebas de estados existentes, sin sumar capitas innecesarias. P2 futuro: catálogo local descriptivo/deshabilitado, sin iniciar descargas; archivos, inferencia, servidores y modelos necesitan revisión y autorización expresa. |
| Recursos externos y sistema | [catálogo][toolids], [SettingsRoutes][routes]: voz, portapapeles, cámara, sensores, música, KDE, archivos, plugins, notificaciones, floating/system actions | Sin equivalencia directa o fuera de alcance; respetar globo/teclado seguro del sistema | No replicar Full Access, acciones globales, clipboard, launchers arbitrarios, datos de otras apps, inyección ni código de terceros. Evaluar solo app contenedora con consentimiento específico si se solicita; no añadir iconos de espera. |

### Delta de implementación · pistas y alternativos

- [Pistas de tecla](../Keyboard/WMKeyboardDimensions.swift): seis anclajes inspirados en [`HintCorner`][hint-android] y tres tamaños (7/8,5/10 pt) que preservan arriba-derecha y 8,5 pt como valores iniciales. Es una selección acotada, no el slider continuo ni el offset por tecla de Android. Si la pista decorativa choca con el glifo principal, se oculta sin cambiar la entrada ni quitar acceso al menú. La app solo explica la ruta; persiste dentro de la extensión. [14 comprobaciones geométricas aprobadas en Ubuntu](https://github.com/Aless-sz/WM/actions/runs/49096132151/job/151023427686); falta comparar tema claro/AMOLED, teclas angostas y 14 Pro real.
- [Alternativos nativos](../Keyboard/WMAlternatesPopup.swift): se rechazan acciones de un popup descartado; un cierre explícito desde AX puede devolver el foco a la tecla original solo si todavía pertenece al teclado visible. El cambio de campo, giro o presión no fuerza foco. Pendientes las pruebas manuales con VoiceOver/Switch Control y comparación con Android.
- **Cola portable, no implementada:** favoritos de emoji primero (estrella explícita en el selector de variantes de [Android][emoji-star]; en iOS, fijar/quitar sin insertar ni registrar frecuencia; IDs canónicos, límite, persistir solo en el sandbox; validar variante de piel/género, corrupción de archivo y menú reciclado). Después [kaomoji][kaomoji] (Android combina 312 caras en 18 etiquetas con historial; empezar por catálogo estático con procedencia/licencia verificada, sin historial, clipboard ni consultas guardadas; probar inserción explícita, wrapping, giro, cancelación y AX). [Fancy][fancy] solo como entrada manual → vista previa → inserción explícita, con presupuesto de longitud y casos ñ, acentos combinados y ZWJ, sin engancharse a composición/predicción ni leer el documento. [Una mano][onehand] requiere ensayo primero de geometría dentro de la extensión en ambos lados y orientaciones, globo/salida y riel accesibles, fallback si no caben, y coordenadas nuevas para glide; no mueve la ventana de iOS. No portar shrink exacto 30–90 % sin comprobar hit targets en 14 Pro y SE3.

### Ajustes: 18 rutas del inicio frente a dueño efectivo

| Rutas Android | Dueño efectivo y coherencia |
| --- | --- |
| `languages`, `typing`, `keypress` | App enseña a abrir el panel/teclado; elegir idioma, corrección, sugerencias, gestos, timing y pistas es tarea de la extensión. No mostrar conmutadores app que aparenten guardar en el teclado. |
| `appearance`, `layout`, `rows` | App: su propio tema/contraste, importación visual de la app, borradores y vista RGBA; extensión: tema activo/v1, altura, numeración/filas y barras. La ayuda debe distinguir borrar borrador, restablecer tema propio y cambiar teclado. |
| `emoji`, `tools`, `expander` | App enlaza al teclado para emoji; herramientas locales de ambos ámbitos no son una lista sincronizada. Atajos/diccionario separados. No confundir búsqueda visual de la app con el campo de otro host. |
| `accessibility`, `privacy`, `about` | App explica controles/aprobaciones y presenta sus opciones visuales. Extensión tiene estilo propio y responde a APIs de accesibilidad del sistema; “modo seguro” depende también de iOS/host. |
| `backup`, `advanced`, `extensions` | Solo transferencias visuales voluntarias y controles acotados. No equivalencia de sincronización, add-ons, permisos o cargador. Sin destino «pulsar para activar» ficticio. |
| `voice`, `clipboard`, `ai` | No exponer repetidores Android bajo etiquetas ambiguas. Voz/portapapeles sin permisos; IA no operativa. El diccionario personal no es una memoria de IA. |

### Secuencia de integración antes de más superficies

1. **P0, bloqueo real:** Mac/runner autorizado disponible y build de contenedor + extensión, instalación y sonda mínima. Si falla activación, las pruebas de sugerencias o cambio de campo quedan **no alcanzadas**; no atribuir el fallo a función específica. Separar simulado vs teléfono real.
2. **P0, retención y selección:** comparaciones independientes de texto normal, contraseña, URL y correo, cada host ficticio con resultado/rasgos claros. Cambio de documento, selección y cursor no debe mostrar/restaurar resultados; dejar contexto desconocido inertizado. Warning de memoria, giro, cancelación de popup y regreso a panel no deben revivir sesiones; distinguir mocks de memoria real.
3. **P1, fidelidad conjunta:** misma secuencia de teclas, preset claro/AMOLED, escala, idioma y filas en el 14 Pro y Android. Guardar solo evidencia ficticia: bounds reales, iconos, pistas, sugerencias, menú y respuesta con Reduce Motion/VoiceOver. Después validar carpeta/fila secundaria oculta y los controles de cada herramienta solo donde funcionan.
4. **P2, editor local:** elegir el siguiente recorte del anexo si tiene API pública, fixture y paso de aceptación. Evitar acumular abstracciones IA, preferencias sin efecto, funciones que dependen de Full Access o más código glide sin nueva evidencia.

## 2. Registro estructural, cotejado contra el original

### Catálogo de herramientas (115 IDs, sin duplicar)

La clasificación indica tratamiento de alcance, no disponibilidad activa. Undo/selección, dictado, multimedia, texto del anfitrión, sensores y transferencia requieren pruebas y revisión aparte. Haptics/handwriting locales pueden estudiarse sin prometer que una extensión pueda usar los mismos recursos Android.

- **Presente en extensión, equivalente aproximado (14):** `EMOJI`, `SETTINGS`, `THEMES`, `AUTOCORRECT`, `SYMBOLS`, `CALCULATOR`, `SUGGESTION_BAR`, `CURSOR_LEFT`, `CURSOR_RIGHT`, `CURSOR_WORD_LEFT`, `CURSOR_WORD_RIGHT`, `HIDE_KEYBOARD`, `LANGUAGE`, `RESIZE`.
- **Parcial en su propio ámbito, no en el modo Android (7):** `TRACKPAD`, `SNIPPETS`, `DICTIONARY`, `UNIT_CONVERT`, `CUSTOM_LAYOUT`, `INCOGNITO`, `NUMPAD`.
- **Portable local con límites y sin leer datos del anfitrión (18):** `HOMOPHONES`, `PHONETIC_ENGLISH`, `VOCABULARY`, `EMOJI_MIX`, `QR_GEN`, `TEXT_REPEAT`, `TYPING_TEST`, `DEBUG_INFO`, `RESOURCES`, `WM_CHROMA`, `CLOCK`, `TIMESTAMP`, `FANCY`, `POWER_SAVING`, `ONE_HANDED`, `SPLIT`, `MODES`, `MOON_PHASE`.
- **Revisión de datos, licencias, controles del host o permisos; no implementar directo (41):** `QUICK_NOTE`, `NOTES`, `TODO`, `LEARN_FROM_TEXT`, `TEXT_EDIT`, `SELECTION_ACTIONS`, `FIND_REPLACE`, `UNDO`, `REDO`, `CURSOR_UP`, `CURSOR_DOWN`, `CURSOR_HOME`, `CURSOR_END`, `PAGE_UP`, `PAGE_DOWN`, `SELECT_WORD`, `SELECT_LINE`, `SELECT_ALL`, `CLEAR_FIELD`, `SELECT_MODE`, `LEAVE_FIELD`, `READ_BACK`, `SOUND_HAPTICS`, `HANDWRITING`, `CALENDAR`, `PASSWORD_GEN`, `WM_PASS`, `PASSWORD_MANAGER`, `FILES`, `GALLERY`, `STICKER`, `OCR`, `QR_SCAN`, `DOC_SCAN`, `MEDIA_CONTROL`, `LOCATION`, `FLASHLIGHT`, `COMPASS`, `LEVEL`, `CAMERA`, `STATISTICS`.
- **Red, servicios/modelos o transmisión; no autorizados (17):** `WEATHER`, `TRANSLATE`, `GIF`, `WEB_SEARCH`, `IMAGE_SEARCH`, `GRAMMAR`, `WIKIPEDIA`, `CURRENCY`, `SPEED_TEST`, `KDE_CONNECT`, `REMOTE`, `MUSIC_ID`, `HOME_ASSISTANT`, `SEND_FILES`, `AI`, `AI_REPLY`, `VOICE`.
- **Portapapeles, superficie del SO o ejecución externa; sin paridad directa (18):** `CLIPBOARD`, `CLIPBOARD_SEARCH`, `RECENT_COPIES`, `TYPE_CLIPBOARD`, `COPY`, `CUT`, `PASTE`, `PERSISTENT`, `FLOATING`, `PLUGINS`, `APP_LAUNCHER`, `SCREENSHOT`, `SYSTEM_BACK`, `SYSTEM_HOME`, `SYSTEM_RECENTS`, `SYSTEM_NOTIFICATIONS`, `SYSTEM_QUICK_SETTINGS`, `PRIVACY_SHADE`.

### Patrones de pantalla (198, sin duplicar)

Los patrones parametrizados se cuentan una sola vez. Las rutas no enlazables del mapa `excluded` se entienden aparte: no convierten Signal/Telegram, Rboard, la comunidad Clink ni el editor de stickers/fotos en accesos directos autorizados.

<details><summary>Inicio y búsqueda (2)</summary>

Android `SettingsRoutes.kt` L76–L77. Parcial: navegación app.

`home` · `search`.

</details>

<details><summary>Escritura, motor, gestos y timing (22)</summary>

Android `SettingsRoutes.kt` L78–L99. Parcial: sincronización/automatismos de contexto ausentes; gestos acotados.

`typing` · `typing/corrections` · `typing/writing` · `typing/suggestions` · `typing/autopilot` · `typing/octopus` · `typing/chips` · `typing/codes` · `typing/gestures` · `typing/gestures/glide` · `typing/gestures/glide/checkup` · `typing/gestures/spacebar` · `typing/gestures/flicks` · `typing/hardware` · `keypress` · `keypress/haptics` · `keypress/popup` · `keypress/shortcuts` · `keypress/delete` · `keypress/alternates` · `keypress/timing` · `dictionary`.

</details>

<details><summary>Backup y configuración de diccionarios (7)</summary>

Android `SettingsRoutes.kt` L100–L106. Parcial: transferencia visual local, no backup global ni carga de corpus de terceros.

`backup` · `backup/auto` · `backup/sync` · `backup/location/{id}` · `backup/history` · `backup/contents` · `customdictionaries`.

</details>

<details><summary>Media, aprendizaje, atajos e integraciones (19)</summary>

Android `SettingsRoutes.kt` L107–L125. Mixto: emoji/declarativo local portable; historial, dispositivos, archivos y clipboard requieren revisión.

`emojicategories` · `emojiorder/{category}` · `emojiadded` · `emojikeywords` · `blacklist` · `learnedcorrections` · `musicapps` · `launchercombos` · `launcherappicons` · `custom_buttons` · `app_shortcuts` · `kdeconnect/devices` · `send/instances` · `send/history` · `files/servers` · `phoneformats` · `cliprules` · `clipdetects` · `hwshortcuts`.

</details>

<details><summary>Apariencia, layout, iconos y temas (25)</summary>

Android `SettingsRoutes.kt` L126–L150. Parcial: superficie principal y controles acotados, edición de fuentes/assets pendiente o restringida.

`appearance` · `appearance/keys` · `appearance/toolbar` · `appearance/toolbox` · `appearance/toolbox/arrange` · `layout` · `layout/size` · `layout/size/{variant}` · `layout/onehanded` · `layout/panels` · `layout/numberrow` · `layout/arrowrow` · `layout/symbols` · `layout/bottomrow` · `fonts` · `fonts/{script}` · `fonts/axes/{script}/{fontId}` · `icons` · `icons/library` · `themes` · `themes/modes` · `theme_edit/{themeId}` · `theme_assets/{themeId}` · `theme_rules/{themeId}` · `theme_fonts/{themeId}`.

</details>

<details><summary>Fotos, keymaps y medios (13)</summary>

Android `SettingsRoutes.kt` L151–L163. Keymap declarativo solo borrador; fotos y medios fuera del alcance actual.

`photos` · `photo_browse` · `photo_library` · `photo_rotation` · `keymaps` · `sticker_packs` · `signal_stickers` · `whatsapp_stickers` · `telegram_stickers` · `sticker_generator` · `dynamic_stickers` · `dynamic_sticker_pack/{packId}` · `dynamic_sticker_builder/{template}`.

</details>

<details><summary>Vocabulario, notas y utilidades; plugins, repos y editores (32)</summary>

Android `SettingsRoutes.kt` L164–L195. Mixto: utilidades app locales posibles; plugins/servicios bloqueados; no activar keymaps.

`vocab/packs` · `vocab/lists` · `vocab/list/{packId}` · `vocab/review` · `vocab/browse` · `vocab/word/{packId}/{word}` · `clock` · `music/history` · `homeassistant/entities` · `notes` · `notes/edit/{noteId}` · `notes/edit/{noteId}/add/{kind}` · `notes/tags` · `notes/trash` · `todo` · `plugins` · `plugin/{pluginId}` · `plugin_ide` · `plugin_ide/{draftId}` · `addons` · `addon_repo/{repoUrl}` · `addon/{repoUrl}/{addonId}` · `sticker_pack/{packId}` · `sticker_pack/{packId}/add` · `sticker_pack/{packId}/edit/{stickerId}` · `keymap_edit/{layoutId}` · `keymap_json/{layoutId}` · `keymap_rules/{layoutId}` · `panel_edit/{panel}` · `panel_json/{panel}` · `global_row/{row}` · `global_row_json/{row}`.

</details>

<details><summary>Idiomas, emoji, voz, clipboard y expansión (22)</summary>

Android `SettingsRoutes.kt` L196–L217. Parcial: idiomas y emoji, diccionario/atajos explícitos; voz y clipboard no autorizados.

`languages` · `add_language` · `language/{langId}` · `language/{langId}/more` · `language/{langId}/layouts` · `double_pinyin_custom` · `emoji` · `emoji/panel` · `emoji/mixes` · `kaomoji` · `kaomoji/faces` · `kaomoji/tags` · `voice` · `clipboard` · `clipboard/history` · `clipboard/chips` · `clipboard/rules` · `expander` · `expander/folder/{folderId}` · `expander/folder/{folderId}/new` · `expander/edit/{snippetId}` · `expander/text`.

</details>

<details><summary>Herramientas, proveedores, privacidad, sistema y modos (39)</summary>

Android `SettingsRoutes.kt` L218–L256. Mixto: ayuda y herramientas locales; solo conceptos puros de IA. Sistema Android, permisos, red y automatización no paritarios.

`ai` · `tools` · `tool/{toolName}` · `provider/{tool}/{key}` · `accessibility` · `privacy` · `permissions` · `automation` · `network_activity` · `applock` · `datasaver` · `servers` · `notifications` · `selection_macros` · `selection_macros/actions` · `selection_macros/icons` · `selection_macros/ai` · `selection_macros/zones` · `advanced` · `extensions` · `extension/{extension}` · `floating_button` · `share_sheet` · `rows` · `rows/symbol` · `ai_actions` · `ai_reply_tones` · `ai_history` · `ai_memory` · `ai_chat` · `ai_chat/{conversationId}` · `settings_assistant` · `ai_action_edit/{actionId}` · `ai_tools` · `ai_mcp` · `ai_mcp_edit/{serverId}` · `symbol_set_edit/{setId}` · `modes` · `mode_edit/{modeId}`.

</details>

<details><summary>Acerca de, recursos, dashboard y diagnósticos (17)</summary>

Android `SettingsRoutes.kt` L257–L273. Parcial: versión y licencias; no manejar registros sensibles ni métricas reales de escritura.

`about` · `about/top_bar` · `egg_game` · `storage` · `storage/{category}` · `resources` · `provider_credits` · `tool_dashboard` · `tool_dashboard/{tool}` · `debug_info` · `feature_libraries` · `import_hub` · `statistics` · `debug_log` · `licenses` · `supporters` · `license_text/{asset}`.

</details>

[android]: https://github.com/Aless-sz/WM/tree/8fec63065cfb119b59cfb3848b82443821103695
[ios]: https://github.com/Aless-sz/WM/tree/16d5de7f12bc2f2092fc2534f8563a4bc32f495d/ios
[roots]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/RootEntries.kt#L55-L166
[routes]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/SettingsRoutes.kt#L75-L274
[home]: ../App/WMSettingsHome.swift
[built]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/language/src/main/java/com/wasimaster/wmkeyboard/core/layout/BuiltInLayouts.kt#L1421-L1531
[holds]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/HiddenRowHolds.kt#L23-L66
[keys]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L34500-L34565
[alts]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L31898-L32225
[toolbar]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L4420-L4520
[toolbox]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L15081-L15160
[toolids]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L10677-L10793
[suggest]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L7061-L7140
[theme]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L1860-L1887
[layout]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/AppearanceLayoutScreens.kt#L1100-L1172
[keyeditor]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/LayoutEditorScreens.kt#L8764-L8786
[motion]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/PanelMotion.kt#L368-L455
[units]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/tools/src/main/java/com/wasimaster/wmkeyboard/core/tools/UnitConvert.kt#L25-L249

### Avance posterior al inventario

`64405c9` aclara en la app dónde están los controles reales de edición, aplica los radios del v2 únicamente a la muestra, y prepara sondas de integración para presión, giro y cancelación. El [CI Swift](https://github.com/Aless-sz/WM/actions/runs/49093861694/job/151016260511) aprobó 544 comprobaciones en Linux, sin validar UIKit ni convertir una opción documentada en una función disponible. El orden sigue siendo P0 de la [matriz](IOS_VALIDATION_MATRIX.md).

[hint-android]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L34534-L34589
[emoji-star]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L38026-L38055
[kaomoji]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/docs/src/content/docs/emoji/kaomoji.mdx
[fancy]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/docs/src/content/docs/languages/fancy-text.mdx
[onehand]: https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L2987-L3018
