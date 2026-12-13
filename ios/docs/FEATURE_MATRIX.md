# Matriz inicial de paridad Android → iOS

## Estado vigente · 12 de diciembre de 2026

[Swift/Linux: **401/401 en diez suites**](https://github.com/Aless-sz/WM/actions/runs/48961203064/job/150590580730), incluidas 230 política, 38 borradores, 7 capas, 9 carpetas, 10 conversor, 21 IA, 11 v2, 10 RGBA, 17 gesto y 48 precomposición aislada. [Rust: **16/16 con corpus**, C y Swift](https://github.com/Aless-sz/WM/actions/runs/48961075372/job/150590177559), perfil manual aparte. Código/fixtures `09168cc`. Simulador omitido, runner intacto, ARM64 sin ejecutar y Android en `8fec6306`.

La matriz inicial más abajo conserva el historial, no el estado actual. **Simulador histórico** significa que una revisión anterior produjo evidencia real; no certifica el HEAD. **Linux** verifica lógica o fuentes, no UIKit ni una compilación firmada.

| Área | Qué existe y qué se comprobó | Próxima comprobación |
| --- | --- | --- |
| Activación y escritura | Dos inserciones con reapertura en [SE 3](https://github.com/Aless-sz/WM/actions/runs/48471983141) y [14 Pro](https://github.com/Aless-sz/WM/actions/runs/48475831686/job/148911036774), en revisiones anteriores. | Captura mínima del HEAD, primero un SE 3. |
| Visual y temas | Editor RGB/HSV con hex y 21 muestras; alfa solo en vista previa. AMOLED aplica colores independientes a sugerencias y alternativos. Apertura con pivote/máscara y cierre neutro de 140 ms sin retener contenido; arrastre RGB confirma solo al soltar. [Códigos v1 del teclado](ISOLATED_VISUAL_TRANSFER.md): generación, entrada manual, vista previa, confirmación y restauración atómica; no comparten almacenamiento con la app. [Vista previa RGBA v2 en la app](VISUAL_FORMAT_V2.md) de ocho muestras sobre base sólida, contraste del color compuesto; sin aplicar/guardar ni cambiar v1. | Sondas 28–30 preparadas; falta ejecutar UIKit, medir escrituras y capturar AMOLED del 14 Pro. |
| Sugerencias, idiomas y glide | Corpus ES/EN/FR locales; [completado y glide confirmados en una revisión previa](https://github.com/Aless-sz/WM/actions/runs/48420316466/job/148719472819); [inglés y búsqueda emoji](https://github.com/Aless-sz/WM/actions/runs/48482020643/job/148931673032). | No asumir autocorrección positiva: iOS devolvió contexto derecho `nil` y se mantuvo lo escrito. [Precomposición transitoria](TRANSIENT_PRECOMPOSITION.md) solo en fixture Linux sin integración. Probar francés y límites del gesto en UIKit. |
| Personalización de layout | [Editor LatAm en la app](LAYOUT_EDITOR_SCOPE.md): hasta ocho borradores locales, identidad por bytes y versión del asset, recuperación explícita, arrastre/flechas. Números, símbolos y especiales del generador LatAm aceptan alternativos de prueba. | No activa layouts. Pendiente validar UIKit y persistencia multicapa; los cambios de símbolos son transitorios. |
| Herramientas locales y emojis | Calculadora y cursor acotados, catálogo de 3.963 secuencias, búsqueda local sin historial; cuatro herramientas con agarre/flechas, agrupación local en una carpeta; prioridad y acción configurable del gesto descendente. Conversor de ocho categorías solo app. | Validar UIKit/VoiceOver; sin autoscroll, varias carpetas ni barra secundaria. |
| Diccionario personal y atajos | Almacenes aislados en la app y la extensión; consentimiento independiente, edición manual y confirmación para insertar. El token por render y los cambios del anfitrión cancelan acciones obsoletas; para insertar exige una selección explícitamente vacía. No aprende ni se sincroniza. | [Probar edición, cancelación, inserción y borrado en iOS](PERSONAL_LEXICON_SHARING.md). |
| Privacidad | Sin Full Access ni permisos nuevos; auditoría de código y manifiestos distinta de prueba en ejecución. | Contraseña, URL y correo por separado; sin usar texto real ni debilitar las lecturas de contexto. |
| IA y funciones restringidas | Piloto histórico CPU de llama.cpp sin modelo/inferencia; contratos puros de presupuesto, sesión, cancelación, límites de ejecución y reserva hasta acuse, sin backend. | No hay autorización para habilitar red, portapapeles, plugins, modelos ni App Groups. |
| Bloqueo de CI | Dos intentos sin asignación de macOS: [matriz](https://github.com/Aless-sz/WM/actions/runs/48585062992), [SE 3 único](https://github.com/Aless-sz/WM/actions/runs/48597270952). | Mantener las pruebas pendientes. No cambiar de runner ni pagar sin autorización. |

Base Android: 8fec63065cfb119b59cfb3848b82443821103695. Estado de código iOS 0.2; no es una lista de funciones probadas.

## Ajustes: rutas principales del original
Fuente: app/src/main/java/com/wasimaster/wmkeyboard/app/RootEntries.kt (18 rutas), contrastada con los nombres de archivos del mismo directorio y de feature/ime. Inventario de nivel raíz completo; subpantallas y opciones individuales aún requieren inspección.

| Ruta original | Equivalencia propuesta | Prioridad | Estado / evidencia |
| --- | --- | --- | --- |
| languages | Idiomas, layouts, diccionarios locales | P0 | Parcial: JSON es_latam; falta selector y packs. |
| typing | Predicción, autocorrección, puntuación, aprendizaje | P0 | Parcial: WMEditingPolicy; 22 casos aislados. |
| keypress | Variantes, repetición, gestos y respuesta táctil | P0 | Código inicial de menús, animación y ocultar; UIKit no probado. |
| appearance | Temas, colores, formas, fondo, fuentes | P0 | Cuatro acentos, claro/oscuro y dos formas; falta ThemeSpec completo. |
| layout | Dimensiones, distribución, editor, previsualización | P0 | JSON original; falta editor y modos. |
| rows | Filas y barra de herramientas configurables | P1 | Barra básica, sin personalización integral. |
| emoji | Emoji, kaomoji, stickers | P1 | Pendiente; inserción de texto separada de contenido multimedia. |
| voice | Dictado | P2 | Restringido: no micrófono en extensión; evaluar app contenedora y dictado del sistema. |
| clipboard | Copia, pegado, historial | P2 | Bloqueado para captura automática; evaluar acciones explícitas respetuosas de permisos. |
| expander | Fragmentos y expansión local | P1 | Pendiente; sin registrar texto sensible. |
| ai | Asistencia local y proveedores | P2 | Pendiente: memoria, licencias y revisión de seguridad; red no autorizada. |
| tools | Herramientas integradas | P1 | Pendiente: clasificar por módulo y API disponible. |
| extensions | Activación/desactivación de funciones | P1 | Pendiente; no confundir con ejecución de plugins externos. |
| accessibility | VoiceOver, tamaños, contraste, movimiento reducido | P0 | Código reduce animaciones si Reduce Motion; falta evaluación real. |
| privacy | Ajustes de privacidad e incógnito | P0 | RequestsOpenAccess=false; falta auditoría, UI y pruebas. |
| backup | Exportar/importar ajustes | P2 | Pendiente; nunca exportar secretos o texto sensible sin diseño y revisión. |
| advanced | Preferencias avanzadas compatibles | P2 | Pendiente; no trasladar APIs privilegiadas de Android. |
| about | Versión, licencia, ayuda | P1 | Texto inicial con atribución MIT; falta presentación y avisos completos. |

Nota: la tabla contiene 18 rutas, incluidas languages y about; cada una debe desglosarse en subpantallas a partir de SettingsRoutes.kt y archivos asociados. El estado parcial no implica paridad visual ni funcional.

## Motor y herramientas
Fuentes: native/wm-engine/Cargo.toml, build.rs, src/lib.rs, src/predict.rs, src/word_key.rs; listados de core, core/prediction y feature/ime/ime.

| Área | Ruta o componente | Plan | Estado |
| --- | --- | --- | --- |
| Predicción y autocorrección | wm-engine/predict.rs, fuzzy.rs, wmdict.rs, wmng.rs | Puente C/Swift con datos empaquetados y sesión acotada; comparar fixtures | No integrado |
| Unicode y segmentación | word_key.rs, segment.rs, ICU4X | Reusar Rust; probar equivalencia en UTF-8 y UTF-16 | No integrado |
| Deslizamiento | feature/ime/FlickGlide.kt, core/prediction/Glide*; native/wm-engine/src/glide | Auditar cobertura real Rust/Kotlin; trasladar captura de toque a UIKit | Pendiente |
| Recursos del motor | build.rs y data/khipro | Preservar jerarquía de assets; auditar include_bytes/include_str en todo el crate | Pendiente |
| Temas | core/theme/ThemeSpec.kt y ThemeLooks.kt | Mapear ARGB, formas y materiales; mantener compatibilidad JSON progresiva | Pendiente |
| Notas, calendario, cálculo, vocabulario | feature/ime/wmnotes, wmcalendar, calc y app/VocabularyScreens.kt | Port local con persistencia y permisos mínimos | Pendiente |
| IA, traducción, modelos | core/intelligence, native/llamacpp-jni, native/bergamot-jni | Evaluar offline y seguridad por separado; no portar JNI directamente | Bloqueado hasta revisión |
| Plugins, shell, automatización | core/plugins, core/shell, feature/ime/KeyboardAutomation.kt | No ejecutar código descargado ni emular privilegios Android; alternativas declarativas sujetas a revisión | Bloqueado |
| Contraseñas y vault | feature/ime/wmpass, vault, PasswordFieldRequest.kt | No eludir campos seguros; evaluar app contenedora independiente | Bloqueado hasta revisión |
| Integraciones externas | core/kdeconnect, homeassistant, smarthome, send | Evaluar app contenedora, red y permisos con autorización | Pendiente/bloqueado |
| Multimedia, cámara, ubicación, archivos | feature/ime/gallery, docscan, location, files, stickers | Evaluar selección explícita en app contenedora y compatibilidad con extensión | Pendiente |
| Notificaciones, overlay, launcher | app/NotificationSettingsScreen.kt, FloatingButtonScreen.kt, feature/ime/launch | Sin equivalencia directa para acceso a notificaciones de otras apps, overlays o launcher Android | No portar directamente |

## Próxima etapa Rust
No modificar el crate Android. Crear wrapper independiente bajo ios/Engine cuando la compilación base esté validada. Primero comprobar targets aarch64-apple-ios, aarch64-apple-ios-sim y x86_64-apple-ios cuando corresponda. Compilar y probar un contrato mínimo de normalización antes de exponer Predictor; auditar dependencias y recursos, mantener ABI explícita y memoria con ownership definido. Ningún build de Rust para iOS se ha realizado todavía.

### Avance de validación de 0.2

- Escritura: el espacio automático se limita a campos de texto ordinarios sin selección. Con la función apagada, o para letras, no se consulta el texto circundante. Se añadieron seis regresiones de política; su resultado se registra en la bitácora.
- Privacidad y empaquetado: CI verifica `RequestsOpenAccess=false` y el layout es_latam del paquete instalado. El arranque de la app contenedora no demuestra activación del teclado, tráfico cero ni comportamiento dentro de otros hosts.

### Piloto del motor de escritura (sin integración UIKit)

| Función | Estado |
| --- | --- |
| Puente Rust ↔ C | Archivo estático enlazado a un cliente C en Linux; importación Swift en CI, pendiente. |
| Predicción local | Completado de la palabra por prefijo y frecuencia, verificado en corpus pequeño de prueba. No predice la palabra siguiente. |
| Corrección | Ofrece candidatos para un error o acento; respeta las palabras conocidas. No sustituye texto automáticamente. |
| Activación en iOS | Pendiente validar destinos Apple, licencias y memoria, incorporar diccionario y habilitar aceptación explícita en UIKit. |

- Interfaz y accesibilidad: etiquetas en español, estado de mayúsculas y globo en Ajustes cuando el sistema lo exige. Código escrito; VoiceOver, rotación e interacción real aún pendientes.
### Integración de sugerencias españolas

- AOSP español original (Apache-2.0): 50.000 entradas seleccionadas al compilar; no se consulta red en la extensión. Corpus general, no es-419 específico. Sin siguiente palabra, reemplazo automático o aprendizaje.
- Barra de sugerencias local opt-in: completados y propuestas de corrección aplicadas explícitamente. Campos especializados, selección y edición en mitad de palabra no admiten propuestas.
- Pantalla nativa de prueba: texto, email, URL y campo seguro, sin persistencia. Arranque del contenedor anterior verificado en iOS 26.2; comportamiento de esta nueva versión y activación del teclado aún pendientes.

- Apariencia: tres modos (sistema, claro, oscuro), nombres de acento y restablecimiento sin cambiar preferencias de escritura. Conserva el tema explícito anterior; aún no se portan la galería de temas ni los materiales de Android.
- Autocorrector opt-in independiente: una propuesta única del corpus, al final del campo normal y solo por inversión contigua en palabra minúscula de cinco letras o más. Las correcciones dudosas se mantienen manuales. Pendiente medir falsos positivos con un conjunto ciego.

- Validación propia de la extensión: XCTest añade activación por Ajustes y retorno vía globo, escritura por teclas WM, sugerencia/corrección, tema, gesto de ocultar y campos especializados. Aún depende del resultado del runner; no confundir con el smoke del contenedor.

### Checkpoint de privacidad y compatibilidad

- **Verificado:** 52/52 de política anterior, Rust local con diccionario AOSP de 50.000, app iniciada en Intel / iOS 26.2 y panel host normal/seguro/limpiar aprobado; extensión incluida sin acceso completo. En la primera activación el runner no llegó a activar por el hit-test de una fila de Ajustes. No hay captura aprobada del teclado ni gestos verificados al registrar este checkpoint.
- **Escrito, CI pendiente:** acceso al contexto acotado, corrección y sugerencias independientes, XCTest de rotación y corrección sin barra. **IA:** contrato simulado, red y motores desactivados. **ARM64:** prueba de compilación para simulador y dispositivo por separado, sin medición A16.

- **Actualización:** 66/66 en Linux verifican opciones, contexto diferido e IA simulada. Continúan pendientes la evidencia del teclado activado con rotación y la compilación ARM64, que no son parte de esos 66 casos.

### Port visual incremental: controles, texto emoji y gestos

| Área original | Equivalente iOS en este checkpoint | Evidencia / faltante |
| --- | --- | --- |
| Barra de herramientas | Entrada a emoji, cursor, acceso a ajustes y ocultar | Implementado; falta validar en XCTest. No sustituye el globo ni permite reordenar herramientas. |
| Emoji | Diez categorías base, muestra Unicode, ABC/espacio/borrar, sin historial | XCTest preparado con inserción y cambio de categoría; pendientes equivalencia visual, tonos, búsqueda y catálogo completo. GIF/stickers no portados. |
| Gestos | Movimiento horizontal del cursor en espacio, configurable y con API pública | Seis regresiones preparadas y un XCTest de inserción en la nueva posición. Sin selección, aceleración, pad 2D ni glide. |
| Temas | Borde opcional de teclas junto con tema, forma y acento | Código escrito; falta comprobación visual en simulador y VoiceOver. Importación de ThemeSpec, texturas y animaciones originales siguen pendientes. |
| Privacidad / Acerca de | Pantallas nativas en la app, información de aislamiento y atribución | XCTest de navegación preparado. Sin acceso completo, red o duplicación de preferencias entre procesos. |

### Ajustes y verificación de plataforma

- Layout: implementada fila numérica opcional para letras en campo normal. El editor de filas, presets por modo e importación siguen pendientes.
- Barra: implementado interruptor de flechas; se preservan Ajustes, Ocultar y el cambio del sistema. Falta personalización de orden y herramientas originales compatibles.
- Prueba real: iOS listó WM-Aless sin acceso completo en los runs 48403202898 y 48405363720. En el segundo se observó el control del sistema que apunta a WM-Aless; no se verificó que la extensión llegara a mostrarse. El nuevo selector todavía no está validado. El fallo de escritura del panel contenedor es distinto y tiene una prueba independiente.
- ARM64: runner de Apple Silicon cancelado antes de ejecutar. Preparada compilación cruzada en Intel estándar; no equivale a ejecutar o medir en iPhone 14 Pro.

### Galería y configuración de herramientas

| Área | Implementado | Validación / pendiente |
| --- | --- | --- |
| Galería | Original + ocho paletas con semillas de Android. Vista previa UIKit, modo claro/oscuro independiente y selección persistente. | Aún sin prueba visual real. No equivalencia exacta de Compose, edición de colores por rol, texturas ni packs. |
| Barra | Fijar, ocultar y mover Emojis, Flechas y Números/Símbolos. Restablecimiento confirmado, sin mover Ajustes, Ocultar ni el globo. | Validación de orden en Swift y XCTest preparada; falta drag and drop y toolbox completo. |
| Gestos | Ajuste para deslizar hacia abajo y ocultar, separado de deslizar espacio para mover cursor. Botón manual independiente. | Pendiente prueba real del gesto; no hay pad 2D, glide ni asignación por duración y zona. |

### Dimensiones, idioma, caracteres y herramientas (inicial)

- ARM64 antes de este checkpoint: compilación cruzada iOS/simulador y enlace Rust comprobados; no prueba en dispositivo. Swift del checkpoint previo: 80/80. El panel de la app pasó escritura ficticia y navegación; el selector corregido del teclado sigue pendiente.
- Apariencia y dimensiones: tres radios, borde y animación en editor básico; tres alturas adaptadas, separación y margen lateral acotados. Sin editor de geometría libre, fondos ni importación. UIKit pendiente.
- Escritura: ajustes de corrección, sugerencias, espacio y gestos agrupados; todavía no hay aprendizaje persistente.
- Idiomas y caracteres: AZERTY francés original con pulsaciones largas, euro y página de símbolos extendida; Rust y diccionario solo en español. Sin tecla muerta, layouts de usuario ni varios diccionarios.
- Herramientas: calculadora básica local en la app, no dentro de la extensión. Pendientes las herramientas avanzadas compatibles.
- Glide: [diseño de puente y pruebas](GLIDE_ROADMAP.md), no implementado ni probado.

### Evidencia real y primer puente glide

- Extensión seleccionada y ñ escrita con su tecla real: run 48410082243. Captura real entregada. El mismo XCTest falló en la sugerencia de «graci»; no da por comprobada la predicción ni otras interacciones posteriores.
- Glide: ABI Rust/C y cliente Swift listos para CI de trayectorias ficticias, límites, Unicode y cancelación lógica; todavía no se conecta gesto ni UI.
- Tema: opción de letras más grandes en teclas imprimibles, independiente de borde, forma y animación; falta comprobación UIKit.
- IA: ruta app-only evaluada; no motor real, modelo, red, permisos adicionales ni pruebas en A16.

### Piloto de gestos e iconos

- Glide: conectado como opción experimental apagada de fábrica, con gesto de un dedo en español normal y aceptación explícita. Motor sintético comprobado, toque real y memoria de iPhone pendientes.
- Iconos: Ajustes, emojis, flechas, ocultar, mayúsculas, borrar e Intro adaptados con equivalentes SF Symbols y nombre accesible. No reutilizan fuentes externas. Falta comparación visual de este cambio con Android.
- Evidencias: la escritura real de ñ del run 48410082243 ya fue entregada. Un run posterior no seleccionó la extensión; el resultado del sufijo seguro de predicción y la prueba de autocorrección siguen pendientes.

### Verificación aislada y port incremental

- Validación: casos de XCTest separados para selección, predicción, autocorrección, glide y las interacciones visuales restantes. Primera escritura ya comprobada en un run previo. No están todavía confirmadas las tres funciones de escritura nuevas por esta suite.
- Editor: opción de contraste reforzado para teclas imprimibles y espacio, no una certificación WCAG ni un importador de temas.
- Idiomas: se añade inglés QWERTY con alternates del Android original. Español sigue siendo el único con diccionario y funciones léxicas; francés e inglés son layouts.
- Herramientas de la app: inspector Unicode de texto explícito, prueba de caracteres compuestos y topes, sin exportación automática ni sugerencias de Unicode dentro del teclado.
- Motor de IA: dependencias y restricciones [documentadas](AI_ROADMAP.md), sin binarios/modelos incorporados ni red.

### 2026-12-09 · Resultados de CI: 111 pruebas Swift y regresión de predicción

- [Swift 48416050654](https://github.com/Aless-sz/WM/actions/runs/48416050654/job/148704301578): 111/111. [Simulador 48412844042](https://github.com/Aless-sz/WM/actions/runs/48412844042/job/148692813818): 2/2 pruebas de app, escritura básica de la extensión, pero la sugerencia «gracias» no apareció al teclear «graci». No se da por validado el ajuste posterior, ni la autocorrección ni glide. Los casos aislados de `d6a4ff8` siguen en verificación.
- [Simulador 48413883984](https://github.com/Aless-sz/WM/actions/runs/48413883984/job/148696552472): el selector no activó la extensión. El ajuste de predicción de sufijo no llegó a ejercitarse en ese run.

### Editor por roles y nuevo diagnóstico de selección

- Editor avanzado incremental: cinco colores por rol, restauración, contraste automático de glifos y vista previa. Quedan editor RGB libre, texturas/importación y prueba visual UIKit.
- Selector: [run 48415072338](https://github.com/Aless-sz/WM/actions/runs/48415072338/job/148700811021) pasó 2/2 pruebas de la app, pero no activó la extensión. Se comparan tres rutas públicas y se exige marcador real. Causa de intermitencia y validación de predicción, autocorrección y glide aún pendientes.
- IA: nuevo piloto de compilación/enlace, rama WM-iOS y app contenedora solamente. Sin inferencia, modelos ni red en la app; CI pendiente.

### Diccionarios inglés y francés

- Las compilaciones Apple verifican y empaquetan corpus originales AOSP de US English y francés (hasta 30.000 y 45.000 palabras frecuentes, respectivamente). Seleccionar el idioma elige exclusivamente su diccionario local para sugerencias y corrección conservadora; no hay mezcla entre idiomas, servicios externos ni aprendizaje persistente.
- Español conserva su corpus, incluida ñ, y sigue siendo el único con glide. Los nuevos corpus son de palabras sueltas; no cubren apóstrofos, frases ni todas las variantes regionales. No se afirma que la calidad, latencia o memoria en iPhone físico estén validadas.

### Verificación CI de léxicos y piloto Apple

- Inglés/francés: pasa el puente de producción Swift/Rust con las listas originales empaquetadas y 10 pruebas Rust con los tres corpus. Escritura de la extensión con estos idiomas aún sin evidencia de simulador.
- IA: [piloto de enlace aprobado](https://github.com/Aless-sz/WM/actions/runs/48420316491), ARM64 para iOS y x86_64 para simulador, conservando iOS 16.0 y aislado en la app. No hay motor en el teclado, inferencia, instalación, modelos ni mediciones en dispositivo.
- [XCTest 48416050654](https://github.com/Aless-sz/WM/actions/runs/48416050654/job/148704302185): la activación bloqueó las pruebas nuevas de escritura antes de ejercitarlas. No confundir con un fallo demostrado del motor; sin capturas nuevas.

### Escritura real y cobertura UIKit

- [Run 48420316466](https://github.com/Aless-sz/WM/actions/runs/48420316466/job/148719472819): predicción «graci» → «gracias» al tocar y glide con inserción solo tras aceptar, verificados en el teclado real. También pasaron emoji, oscuro/rotación, galería y barra, dimensiones/AZERTY/€, espacio y fila numérica. El preset visual no comprueba personalización de los cinco colores ni el símbolo prueba el diccionario francés.
- Pendientes: autocorrección positiva (XCTest no alcanzó el ajuste), escritura inglesa (Ajustes fuera de alcance de AX), globo estable y caso de campos privados. El selector funcionó intermitentemente; no sustituye la comprobación en iPhone físico.

### Paridad visual Android, primer tramo

- [Comparación con fuentes y brechas](VISUAL_PARITY.md): símbolos primarios y alternantes desde código original, herramientas circulares e iconos Material, dos temas AMOLED, personalización por rol y navegación agrupada. Pendientes: verificación de captura de la misma página, popup animado de Android, geometría exacta por modo y port de todos los editores compatibles.
- No se habilitan portapapeles, música integrada, red, permisos ni acceso completo. Los ajustes de la app y la extensión no se sincronizan por sandbox. Se conserva la cobertura previa de predicción y glide separada del nuevo CI.

### Herramientas y edición con perfil visual iPhone 14 Pro

- Menú flotante de alternantes portado con pulsar/deslizar/cancelar y reducción de movimiento. Composición de teclas muertas sigue pendiente. No se usa la antigua UIMenu de iOS para alternantes.
- Caja de herramientas: calculadora Decimal en el teclado con inserción voluntaria, cursor, símbolos, emoji y personalización. No se simulan ni habilitan herramientas que requieran red, multimedia o portapapeles.
- Editor: radios por tipo y vista previa; pantalla de tema de app independiente y guía de activación funcional. Todo pendiente de validación UIKit. El perfil del simulador no representa rendimiento ni privacidad del dispositivo físico.

### Catálogo Unicode y accesibilidad

- Emoji: catálogo Unicode original completo para la revisión Android fijada, incluidos hijos y tonos combinados, reciclaje de celdas y menús bajo demanda. Arte externo, búsqueda multilingüe e historial quedaron fuera del port.
- Animaciones y tema: entrada de panel con curva Android, colores de presión por rol, vista previa y reducción de movimiento. Sin animación de cierre equivalente aún.
- Herramientas y pantallas: cursor por palabra con lectura transitoria y acotada solo a pedido; alto contraste y escala de grises efectivos en la app. Pruebas UIKit nuevas pendientes; se mantiene el aislamiento.

### Búsqueda, RGB, orden y piloto de arranque

- Emoji: búsqueda local funcional sin tocar teclado del host, con vocabulario fijado y alias españoles acotados. Sin historial, portapapeles ni funciones online. Resultados UIKit y salud del catálogo pendientes del simulador de este cambio.
- Temas: RGB exacto y aplicable por seis roles con vista previa, contraste y reversión. Toolbox: movimiento y restauración del orden de cuatro acciones ejecutables; falta el modo de arrastre de Android y no se habilitan acciones restringidas.
- IA: nuevo paso de arranque y cierre para backend CPU del simulador en la app experimental, sin modelos. La verificación ARM64 sigue siendo compilación; no hay inferencia.

### Arranque CPU comprobado; verificación visual pendiente de activación

- El [piloto app-only](https://github.com/Aless-sz/WM/actions/runs/48438177875/job/148782447659) sí inició y liberó llama.cpp/CPU en el proceso del simulador, sin datos de usuario, modelos, inferencia ni red. ARM64 de dispositivo solo enlazado, no ejecutado.
- iPhone 14 Pro virtual, iOS 26.2, 1179 × 2556: verificados arranque y pantalla del contenedor. Los tres runs largos no activaron la extensión y cancelaron, así que la comparación nueva del teclado, autocorrección, inglés y privacidad de la extensión siguen abiertas.

### Cierre de UI — `b8109d5`

[CI del simulador](https://github.com/Aless-sz/WM/actions/runs/48438177874/job/148782447674): app 2/2; activación sin control visible de WM-Aless; predicción bloqueada antes de escribir al no encontrar «Add New Keyboard»; autocorrección sin resultado por cancelación. Privacidad de la extensión, inglés y búsqueda de emojis no llegaron a ejecutarse. Estos estados no sustituyen la validación histórica en otra revisión ni certifican esta versión.

### Sonda de activación limpia en iPhone 14 Pro

La [primera sonda](https://github.com/Aless-sz/WM/actions/runs/48448178222/job/148817234628) registró WM-Aless, pero nunca lo mostró ni escribió. En el teclado de Apple, el globo observado en el árbol de accesibilidad estaba fuera del nodo que consultaba XCTest. Se ajustó el selector en `1eb4a4c`; la activación reproducible y la verificación funcional continúan pendientes. No hay evidencia de crash ni medición RSS/layout de esta extensión en ese intento.

### La extensión ya arranca en la sonda limpia

[CI iPhone 14 Pro](https://github.com/Aless-sz/WM/actions/runs/48454164675/job/148837715980): PID de WM-Aless, render y `viewDidAppear` confirmados tras usar el selector corregido. XCTest agotó su tiempo antes de verificar escritura; no hay evidencia nueva de comparación visual, autocorrección, campos privados, inglés ni búsqueda de emojis. El siguiente CI repite solo la sonda con un margen de tiempo adecuado.

### Escritura actual verificada en SE 3

La [comparación A/B](https://github.com/Aless-sz/WM/actions/runs/48471983141) confirma dos escrituras de ñ con reapertura en el SE 3 actual. En 14 Pro, la base escribió una ñ pese al falso negativo del waiter; la versión actual inició su proceso, pero no mostró controles utilizables ni escribió en ese intento. `c3b75cd` corrige la comprobación tardía y refuerza la detección de foco y geometría; verificación 14 Pro pendiente. Autocorrección, privacidad, inglés y búsqueda no probados en esta matriz.

### Escritura del 14 Pro aprobada en la sonda corregida

[Activación (14 Pro nuevo, iOS 26.2)](https://github.com/Aless-sz/WM/actions/runs/48475831686/job/148911036774): dos inserciones de ñ, incluida segunda con relanzamiento del contenedor. En la primera se confirmó el valor exacto en una lectura fresca pese al deadline de XCTest. Sigue pendiente repetir las funciones individuales (autocorrección, privacidad de campos, inglés y búsqueda de emojis) sin suite completa.

### Resultados funcionales en el 14 Pro

[Inglés y búsqueda local](https://github.com/Aless-sz/WM/actions/runs/48482020643/job/148931673032) aprobados con escritura real y capturas verificadas: `hello` y `cat` → 🐈 sin texto en el anfitrión antes del toque. [Autocorrección y campos seguros](https://github.com/Aless-sz/WM/actions/runs/48482020643/job/148931672372) no evaluados: ambos casos fallaron al intentar activar el mismo ajuste, antes de escribir o cambiar de campo. `2167b13` acota el toque al área de Ajustes y vuelve a probar solo esos dos casos.

### Estado tras la segunda prueba de ajustes de escritura

[Retest 03/10](https://github.com/Aless-sz/WM/actions/runs/48489472298/job/148956524258): ajuste activado; **03 falló funcionalmente**, dejó `gracais ` sin corregir. **10** pasó el gesto de ocultar pero se bloqueó antes de escribir en URL y no alcanzó campo seguro. No certificar autocorrección ni privacidad de campos en este resultado. Inglés y búsqueda local de emojis mantienen la validación anterior.

### Diagnóstico del contexto de corrección

En [14 Pro simulado](https://github.com/Aless-sz/WM/actions/runs/48550295753/job/149165180116), iOS devolvió `nil` a la derecha y WM-Aless evitó reemplazar texto. Rust independiente devolvió exclusivamente `gracias`; positivo UI no aprobado. Se conserva la política conservadora. Los tres campos tienen pruebas independientes, pero aún pendientes de entrar y escribir en ellos de forma verificable.

### Revalidación limitada por XCTest

[AMOLED](https://github.com/Aless-sz/WM/actions/runs/48560544766/job/149201383013): ningún resultado visual, porque XCTest perdió la tarjeta al buscarla en la galería. [Campos especializados y contraseña](https://github.com/Aless-sz/WM/actions/runs/48560544766/job/149201383803): cero ejecutados por error AX de arranque de XCTest. No se modificaron políticas de campo ni se publicó nada.

### Verificación dirigida del 10 de diciembre · `639a4a8`

[Política Swift: 150/150](https://github.com/Aless-sz/WM/actions/runs/48571704308/job/149241182961). [AMOLED](https://github.com/Aless-sz/WM/actions/runs/48571704370/job/149241183227) quedó bloqueado en la selección por el globo, no por la galería. [Campos](https://github.com/Aless-sz/WM/actions/runs/48571704370/job/149241184090): URL agotó el tiempo; correo perdió el elemento de accesibilidad remoto; contraseña no confirmó la entrega al teclado del sistema. No se elevó el estado funcional de ninguno. La composición local permanece en diseño y no altera los controles vigentes.

### 10 de diciembre · Resultado del control individual

[Control SE 3](https://github.com/Aless-sz/WM/actions/runs/48597270952): bloqueado antes de compilar por asignación del runner macOS. [Política Swift 150/150](https://github.com/Aless-sz/WM/actions/runs/48597270886/job/149333282571). La sonda AMOLED y el rechazo de su flag fuera de Debug/simulador están en el código; no se validaron con Xcode. Sin cambio en la cobertura de campos privados.

### Avance Linux · Personalización y datos voluntarios

Altura compacta: opción independiente que hereda la general de fábrica. Diccionario y atajos: alta manual, consentimiento expreso, vista previa y borrado en la app; no hay autocaptura ni expansión en otras apps. IA local/online: solo dobles de prueba de Linux; no disponible en producción. Rust: menos materialización intermedia con los mismos límites y sin cambios al motor Android. Todo uso UIKit nuevo sigue pendiente.

[CI Rust/C/Swift del puente](https://github.com/Aless-sz/WM/actions/runs/48674160555/job/149607674656): **9/9** con fixtures básicos y **11/11** con diccionarios, incluido el caso de 54 comparaciones byte a byte con la ruta anterior. Pasaron el ABI C y las llamadas Swift al motor con corpus y glide sintético. Son pruebas Linux: no miden memoria ni latencia en un iPhone.

### 11 de diciembre · Alcance actual de importación y personalización

Transferencia JSON solo de la apariencia de la app; el tema RGB del teclado queda pendiente, sin datos privados en el respaldo. La duración de los caracteres alternativos ahora tiene cuatro valores acotados. Glide reduce memoria temporal sin cambiar el comportamiento esperado; paridad confirmada en Linux. Los [contratos IA](AI_ROADMAP.md) y el [estudio del diccionario](PERSONAL_LEXICON_SHARING.md) no habilitan funciones de red o de compartición. Las pruebas iOS se conservan sin ejecutar.

[Linux Swift: 179/179](https://github.com/Aless-sz/WM/actions/runs/48744202392/job/149843632406) y control estático de permisos. [Rust: 12/12 con diccionarios](https://github.com/Aless-sz/WM/actions/runs/48744202414/job/149843632759), con el caso de 30 comparaciones exactas de glide y los puentes C/Swift aprobados. Simulador omitido; siguen pendientes los selectores de archivo, la pulsación real, AMOLED y los campos privados. Ramas Android intactas en `8fec6306`.

### 13 de diciembre · Estado de las nuevas tareas

| Área | Incluido en este tramo | Pendiente |
| --- | --- | --- |
| Borradores LatAm | Persisten letras y alternativos de números, símbolos y especiales; verifican ambas bases. Compatibilidad/reparación según v1/v2/v3. | Activación desautorizada en este tramo; edición avanzada de geometría en las capas generadas y pruebas de la app en iOS. |
| Barra secundaria local | Opt-in apagado de fábrica; cuatro acciones compatibles, editor accesible y filtro de duplicados. | Arrastre, posición/tamaño del original y captura/uso real en 14 Pro. |
| Color v2 | Comparación Reposo/Pulsación, contraste sobre fondos de referencia, opción de ejemplo Frost. | Aplicación real del v2, nunca desde esta vista; captura y contraste UIKit. V1 intacto. |
| Conversor local | 107 unidades fijas en 14 categorías, dentro de la app. | Panel del IME, pares recordados, moneda y lecturas del anfitrión no implementados. |
| IA aislada | Admisión de sesión y drenaje por recursos; ignora señales de otro identificador. | Sin conexión al lifecycle de iOS, modelos, inferencia, red ni proveedores. |

[Comprobaciones de este tramo](https://github.com/Aless-sz/WM/actions/runs/49081665492/job/150977851977): 461/461 Swift/Linux; activación, captura y contraste de UIKit siguen pendientes.

### 13 de diciembre · Siguiente puerta de validación

- Herramientas fijadas se mantienen disponibles al ocultarse la segunda fila: reaparecen en Herramientas con su agrupación anterior. Sonda aislada `test31` preparada, sin ejecución UIKit.
- En la app, alternativos de borrador reordenables y guardados en v3; previsualización de cuadrícula sin aplicación. Contraste v2 comparado con fondos de referencia y con tinta fija al pulsar; v1 intacto.
- Gestión IA: barrera contable de recursos en tres grupos, posterior al acuse de parada. No garantiza liberación física ni habilita ejecución. La [matriz consolidada](IOS_VALIDATION_MATRIX.md) ordena pruebas pendientes de iOS y evidencia mínima a conservar.

[498/498 comprobaciones Swift en Ubuntu](https://github.com/Aless-sz/WM/actions/runs/49084077041/job/150985377133); pendientes todas las pruebas nuevas que requieren UIKit. El experimento glide queda fuera de producción al no mejorar latencia y memoria conjuntamente.

### 13 de diciembre · Ajustes y revisión previa a UIKit

- App-only: columnas de popup por tecla guardadas en borradores v3 con retirada explícita; basadas en el editor Android, no se han activado layouts. Vista previa RGBA conserva tinta de referencia por rol para comparar estados, no aplica v2.
- Extensión: descarta la sugerencia vieja al mover cursor y reevalúa rasgos al cambiar selección sin leer el contexto anfitrión; revisado estáticamente. Ver [matriz iOS](IOS_VALIDATION_MATRIX.md) y [auditoría UIKit/SwiftUI](UI_STATIC_REVIEW.md); ejecución real pendiente.
- App-only IA: evidencia de presupuesto de un solo uso ligada a solicitud; sin worker real, modelos, inferencia, red ni permisos nuevos.

### 13 de diciembre · Correspondencia estructural Android/iOS

El [inventario original–port](ANDROID_IOS_CROSSWALK.md) cubre las 18 entradas raíz, los 198 patrones públicos de navegación y los 115 IDs de herramientas (cotejo automatizado de los dos últimos, sin faltantes ni duplicados). Distingue lo ya portado de avances aproximados, opciones portables y límites de iOS/privacidad. Primero se valida integración de campos y ciclo de vida, después equivalencia visual de pistas, barra circular y ventanas; siguen fuera la reutilización glide, layouts activos, aplicación v2 y cualquier ruta de IA o red. Cambios nuevos: protección de giro/presión y coherencia de los ajustes aislados. [544/544 Swift Linux](https://github.com/Aless-sz/WM/actions/runs/49093861694/job/151016260511); 16 Rust con corpus conservadas del checkpoint base, motor/puente sin cambios.

### 13 de diciembre · Pistas secundarias, alternativos y cola portable

Extensión: tamaño y posición de pistas cambiables en **Ajustes → Editor de tema**, sin alterar layouts, contenido ni códecs. Colisión visual: oculta solo la pista, no el menú. Alternativos: protege acciones obsoletas y devuelve foco al cierre explícito por accesibilidad si el control sigue presente. Las cuatro investigaciones (favoritos de emoji, kaomoji, texto estilizado y una mano) están en el [inventario](ANDROID_IOS_CROSSWALK.md); no se habilitaron esos destinos. [Sonda y protocolo de captura](IOS_VALIDATION_MATRIX.md) preparados, no ejecutados con Xcode.
