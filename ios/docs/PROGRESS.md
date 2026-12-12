# Bitácora de avances WM-iOS
Estado de traspaso · 9 de diciembre de 2026 · registro inicial editable

## Estado verificado del repositorio
Repositorio: https://github.com/Aless-sz/WM. Los SHA se verificaron mediante GitHub tras el segundo commit de iOS y antes de añadir estos documentos. No representan una validación de compilación.

| Rama | SHA / estado |
| --- | --- |
| Main-WM | 8fec63065cfb119b59cfb3848b82443821103695 · intacta |
| WM-Aless | 8fec63065cfb119b59cfb3848b82443821103695 · intacta |
| WM-Testing | 8fec63065cfb119b59cfb3848b82443821103695 · intacta |
| WM-iOS | ea85cb8f028415e4914d18ef66b78dd7802e8a0f · último commit de código 0.2 |

## Hitos registrados
- 0.1 — 8475ada6222d437d2410fea0b32645b3276ad00a. Rama WM-iOS creada desde WM-Aless. Código de app SwiftUI y extensión UIKit; layout español LatAm original, letras, símbolos, mayúsculas, menús de caracteres, tema claro/oscuro y gesto de ocultar. Configuración XcodeGen; RequestsOpenAccess desactivado.
- 0.2 — ea85cb8f028415e4914d18ef66b78dd7802e8a0f. Código para cuatro acentos de color, forma de teclas, animaciones, ajustes persistentes dentro de la extensión, controles de cursor y política conservadora de espacio tras punto/coma. Actualiza app de instrucciones y versión del proyecto.
- Traspaso: este commit de documentación incorpora las instrucciones y la bitácora canónica en Markdown. No cambia código de la app ni valida su funcionamiento. Consultar el historial de este archivo para identificar el commit de documentación.

## Archivos iOS conocidos
- ios/project.yml; ios/README.md
- ios/App/Info.plist; ios/App/WMAlessApp.swift
- ios/Keyboard/Info.plist; ios/Keyboard/KeyboardViewController.swift
- ios/Keyboard/WMEditingPolicy.swift
- Recurso original: app/src/main/assets/layouts/es_latam.wmlayout.json
- Motor localizado: native/wm-engine; su Cargo.toml y lib.rs confirman arquitectura separada de JNI, con motores de texto y predicción. Todavía no hay puente iOS integrado.
- Instrucciones: [WORK_INSTRUCTIONS.md](WORK_INSTRUCTIONS.md)

## Estado de validación y pendientes

| Área | Resultado real |
| --- | --- |
| Git y ramas | VERIFICADO: tres ramas Android sin cambios antes del commit de documentación; dos commits de código iOS. |
| Build Xcode / simulador | NO EJECUTADO. No existe compilación iOS verificada. |
| Tests Swift / Rust en iOS | NO EJECUTADOS. Falta integración y suite iOS. |
| Interfaz y gestos | CÓDIGO ESCRITO; no probado en simulador ni iPhone. |
| Privacidad | Configuración prevista sin acceso completo; auditoría dinámica pendiente. |
| Firma / TestFlight | NO INICIADO. Sin IPA, firma ni beta disponible. |

Próxima acción: comprobar HEAD y ejecutar generación y compilación de 0.2 en macOS; corregir errores antes de ampliar funciones. Inventariar paridad con Android y crear ios/docs/FEATURE_MATRIX.md. Mantener este registro canónico en GitHub.

## Pendientes principales
Paridad visual completa, pantallas de ajustes, integración Rust, diccionarios, predicción, autocorrección, glide, idiomas, emojis, herramientas compatibles, revisión de seguridad, pruebas en iPhone y preparación de TestFlight. No hay evidencia de que la adaptación completa esté terminada.

## Plantilla para cada nuevo avance

| Campo | Completar en cada checkpoint |
| --- | --- |
| Fecha / etapa / versión | |
| SHA inicial / final / enlace | |
| Objetivo y archivos cambiados | |
| Entorno y comandos ejecutados | |
| Pruebas: pasan / fallan / omiten | |
| Evidencias: logs, run, capturas | |
| Riesgos y bloqueos | |
| Siguiente acción y comando | |
| Ramas Android verificadas | |

Estados permitidos: VERIFICADO, CÓDIGO ESCRITO, EN CURSO, FALLIDO, BLOQUEADO, NO EJECUTADO. Nunca reemplazar evidencia por afirmaciones de éxito.

### 2026-12-09 · Validación inicial de 0.2 (etapa A)

Partida `cb57f87557c952185a8c5505e8e98d037c480ac1`. El código iOS coincide con `ea85cb8`. Consultadas las referencias mediante `git ls-remote --heads`, Main-WM, WM-Aless y WM-Testing siguen en `8fec63065cfb119b59cfb3848b82443821103695`. Trabajo en WM-iOS. Las referencias Android se consultan solo como metadatos.

En Linux x86_64, Swift 6.1.3 compiló la política original con `swiftc WMEditingPolicy.swift main.swift -o baseline && ./baseline`. Pasaron las tres comprobaciones iniciales de puntuación con datos ficticios (letra acentuada al final, dígito y contexto posterior desconocido), salida 0. Xcode y UIKit requieren macOS. Se añade el flujo «WM iOS» para ejecutar XcodeGen y el build de simulador sobre el prototipo original en el runner estándar macos-15 del repositorio público. Resultado de Xcode pendiente. Identificar el commit con `git log -1 --format=%H --grep='Validate the original iOS prototype'`; siguiente comprobación: `gh run list --branch WM-iOS --workflow wm-ios.yml`.

### 2026-12-09 · Continuidad desde chat — QA aislado e inventario

Partida `cd7c0846ded14e80d2a98ca3b3c3be6ea3a440d5`. Run macOS original https://github.com/Aless-sz/WM/actions/runs/48391062510 en cola al revisar. No se modificó el workflow ni código de producción para no interferir con la validación inicial. Tres referencias Android comprobadas sin cambios.

En Linux x86_64, Swift 6.2.1 (swift-6.2.1-RELEASE), se compiló una copia textual de WMEditingPolicy.swift recuperada del repositorio junto con el nuevo harness de pruebas. Comando reproducible desde ios/: `swiftc Keyboard/WMEditingPolicy.swift Tests/main.swift -o /tmp/wm-policy-tests && /tmp/wm-policy-tests`. Resultado: 22/22 PASS, 0 fallidas, salida 0. Cubre signos, tildes compuestas y descompuestas, ñ, dígitos, contexto ausente, texto posterior, espacios y desactivación. No cubre UIKit ni la política del proxy del sistema. Harness incorporado a Tests/main.swift para futuras regresiones.

Se añadió FEATURE_MATRIX.md con las rutas raíz de Android, fuentes, prioridades, restricciones y primer plan del puente Rust. Inventario de subpantallas no exhaustivo. El motor no está integrado; no hay compilación iOS verificada. Próximo paso: revisar resultado de run original, corregir errores si existen, añadir harness a CI después de la validación inicial y continuar matriz detallada. Este commit es exclusivamente QA/documentación.

### 2026-12-09 · Etapa A: espaciado conservador y pruebas automáticas

Partida `48d67ac85e816f0f4560bf3e2fc42ac0c1e75cda`. Antes de editar, `git ls-remote --heads` confirmó Main-WM, WM-Aless y WM-Testing en `8fec63065cfb119b59cfb3848b82443821103695`. El [build del prototipo 0.2](https://github.com/Aless-sz/WM/actions/runs/48391062510) seguía en cola al comprobarlo. El entorno de Dot era Debian 13 x86_64, sin macOS, Xcode ni simulador.

Espaciado: no añadir un espacio al reemplazar una selección ni en campos especializados; no consultar el contexto del documento cuando se pulsa una letra o el ajuste no aplica. No se cambia el permiso de acceso completo. Los 22 casos existentes se amplían a 28; distinguir los casos escritos de sus resultados de CI.

CI: Swift en Ubuntu y compilación de app/extensión en macOS estándar. En macOS, comparar el layout empaquetado con el original, verificar identificadores, módulo y acceso completo desactivado, y arrancar la app contenedora en un iPhone simulado real. No activa el teclado ni automatiza texto en otro proceso. El flujo solo responde a cambios iOS en WM-iOS, no sube artefactos ni publica aplicaciones. [Ejecuciones de WM-iOS](https://github.com/Aless-sz/WM/actions/workflows/wm-ios.yml?query=branch%3AWM-iOS).

Validaciones locales: sintaxis Bash, estructura YAML, metadata del plist y layout; no equivalen a compilación Swift ni simulación. Siguiente punto: revisar resultados de ambos jobs. Después, activar la extensión y comprobar escritura en campo normal, sustitución de selección, globo, rotación y campo seguro con datos ficticios.

### 2026-12-09 · Resultado real del primer checkpoint

Código `2fd6e39b29e876cb753c82decaf3e4b0e7a5d0e6`, [run 48393853550](https://github.com/Aless-sz/WM/actions/runs/48393853550). **VERIFICADO:** el job `policy` en Ubuntu x86_64 con Swift 6.4.3 compiló y ejecutó los 28 casos: 28 pasan, 0 fallan, 0 omitidos. Comando: `swiftc -swift-version 5 Keyboard/WMEditingPolicy.swift Tests/main.swift -o "$RUNNER_TEMP/wm-policy-tests"` y ejecución del binario; salida 0. [Log del job](https://github.com/Aless-sz/WM/actions/runs/48393853550/job/148624734775).

Los dos casos del script de smoke con fixtures y un `xcrun` simulado también pasaron localmente (selección/apagado del destino y rechazo de recursos distintos); no sustituyen una prueba iOS. El [job `simulator`](https://github.com/Aless-sz/WM/actions/runs/48393853550/job/148624735363) seguía en cola al registrar este resultado. No hay todavía evidencia de compilación Xcode ni de activación o escritura del teclado. `git ls-remote --heads` tras el commit confirmó las tres ramas Android en `8fec63065cfb119b59cfb3848b82443821103695`.

### 2026-12-09 · Etapa C, piloto independiente del puente

Partida `94b2c472e33818c9c8a2aaf6de99c9f056453e77`. Sin Xcode local, se creó `ios/Engine` (sin enlace a la app), la API C con buffers del llamador y un module map para Swift. El piloto reutiliza `word_key`, `wmdict` y `fuzzy` del motor existente: tildes y ñ normalizadas, hasta tres completados por prefijo y sugerencias de corrección acotadas a un error o acento, sin modificar palabras conocidas ni insertar nada automáticamente. Corpus de 11 palabras ficticio para desarrollo; sin red, aprendizaje, contexto entre palabras ni persistencia.

**VERIFICADO, Linux x86_64 / Rust 1.100.1:** `cargo test --offline --locked` dio 4/4; `cargo build --offline --locked` creó el archivo estático, y el ejecutable C enlazado (comando en [Engine/README](../Engine/README.md)) pasó su prueba de ABI (UTF-8, tamaños, salida intacta cuando falta espacio y sugerencias). La validación detectó y corrigió dos fallos locales: assets CJK faltantes en la copia reducida y `WordList` no apto para `OnceLock`; se usa un `Dict` inmutable. Lock de iOS aislado con `serde_json 1.0.157`; el lock Android no se modifica. CI [WM iOS Engine](https://github.com/Aless-sz/WM/actions/workflows/wm-ios-engine.yml?query=branch%3AWM-iOS) ejecutará también el cliente Swift; pendiente confirmar el resultado.

Sin compilación iOS, diccionario de producción ni enlace en UIKit. Antes de activarlo: revisar licencias de recursos transitivos, tamaño, Swift/iOS y pruebas de campo normal y especializado. Las tres ramas Android estaban idénticas en `8fec63065cfb119b59cfb3848b82443821103695` al partir.

### 2026-12-09 · Etapa B, controles accesibles y globo en Ajustes

Partida `8bbbfe5cd1ffade0dabb15fabe5825ccd078e156`. Ajuste nativo UIKit: globo de cambio de teclado también disponible en Ajustes cuando iOS lo requiere; se reevalúa al aparecer o cambiar de campo. VoiceOver recibe etiquetas en español para cursores, borrar, retorno, símbolos y globo, y estado seleccionado para mayúsculas; los títulos pueden reducirse en teclas estrechas sin cambiar el layout original. Se conserva `RequestsOpenAccess=false`. La integración CI añade parseo de sintaxis del controlador al job Swift, no un chequeo de UIKit. Pendiente: compilación Xcode, rotación, VoiceOver real, teclado en Ajustes y pulsaciones del globo en un simulador o iPhone disponible. Referencia: [Apple, teclados personalizados](https://developer.apple.com/documentation/uikit/creating-a-custom-keyboard).

### 2026-12-09 · Capacidad de macOS y alternativa Intel

El job original 148614708656 terminó cancelado sin ejecutar ningún paso. Las [anotaciones de GitHub](https://github.com/Aless-sz/WM/actions/runs/48391062510/job/148614708656) indican que ningún runner tomó el job y advierten de mayor espera en macOS ARM64. Eso no es un fallo de Xcode. Se solicita una prueba en `macos-15-intel`, [runner estándar para repositorios públicos](https://docs.github.com/en/actions/reference/runners/github-hosted-runners); no usa un runner de pago. El [job Linux de la revisión visual](https://github.com/Aless-sz/WM/actions/runs/48395976677/job/148632355312) aprobó el parseo Swift del controlador UIKit y la suite de políticas. Parsear no comprueba APIs UIKit ni interacción. Un resultado Intel tampoco sustituirá pruebas de ARM64 o iPhone.

### 2026-12-09 · Primer enlace Swift en CI

El [primer run del motor](https://github.com/Aless-sz/WM/actions/runs/48395895207/job/148632066405) pasó 4/4 pruebas Rust y el cliente C en Ubuntu. Swift importó el module map y llegó al enlace, donde falló por símbolos matemáticos (`log`, `exp`, `tanh` y variantes float) sin resolver. Se agregan las mismas bibliotecas de sistema que en el cliente C (`m`, `dl`, `pthread`) a la invocación Swift de Linux. Pendiente verificar el run de corrección; no se cambia el contrato C ni la app iOS.

### 2026-12-09 · Enlace C y Swift verificado en GitHub Actions

Corrección `8fbcf90e228251f0382056b530a31c0d2cf36f50`, [run 48396248736 / job host-bridge](https://github.com/Aless-sz/WM/actions/runs/48396248736/job/148633324000): **VERIFICADO** en Ubuntu x86_64, Rust 1.100.1. Pasaron 4 pruebas Rust, el cliente C y el cliente Swift que importa el module map y llama al motor Rust. Todos los pasos terminaron con éxito. Esto no convierte el archivo estático de Linux en un binario para iOS ni prueba el teclado completo.

Inventario preliminar de licencias, según avisos del propio repositorio: [AVRO/Mozilla Public License 1.1](../../../app/src/main/assets/avro/NOTICE.txt), [modelos Myanmar/Apache-2.0](../../../native/wm-engine/data/myanmar/LICENSE), [Khipro/MIT](../../../app/src/main/assets/licenses/mit-khipro.txt), [Jyutping/CC BY 4.0](../../../app/src/main/assets/licenses/cc-by-4.0-lshk.txt). Pendiente confirmar origen y avisos de las otras tablas CJK y qué termina dentro del binario Apple; no incorporar aún a la extensión ni distribuir. Las rutas aquí son relativas a la raíz del repositorio; véanse los archivos indicados. El job Intel de Xcode estaba en ejecución al momento de anotar este resultado.

### 2026-12-09 · Primera compilación Xcode verificada

En `macos-15-intel`, [run 48396172068 / job simulator](https://github.com/Aless-sz/WM/actions/runs/48396172068/job/148633046595), finalizaron correctamente «Check tools» y «Build container and extension» para `a7147acd718cd325061cd196a60e8772f340c233`. Esto valida la generación XcodeGen y la compilación de la app y su extensión para destino genérico de simulador. Al anotar este checkpoint, el paso de verificación del paquete e instalación/arranque del contenedor seguía ejecutándose. El [job policy](https://github.com/Aless-sz/WM/actions/runs/48396172068/job/148633047153) aprobó 28/28 pruebas Swift y el parseo del controlador.

Próxima validación: obtener el resultado del arranque del contenedor; luego comprobar la extensión activada, globo, escritura, modo seguro y VoiceOver con texto ficticio. El piloto Rust aún no forma parte del binario iOS.
### 2026-12-09 · Arranque del contenedor iOS confirmado

[Run 48396172068 / macOS Intel](https://github.com/Aless-sz/WM/actions/runs/48396172068/job/148633046595), código `a7147acd718cd325061cd196a60e8772f340c233`. Xcode 16.4: **BUILD SUCCEEDED**. Arrancó iPhone SE de 3.ª generación con iOS 26.2; se instaló y se inició `com.aless.wm.ios` (PID 10205). El paquete contenía la extensión, el layout original y `RequestsOpenAccess=false`. No se activó la extensión ni se escribió con ella; tampoco prueba VoiceOver o iPhone físico.

### 2026-12-09 · Etapas B–D: sugerencias opt-in y prueba de campos

Partida `4009e2568b44cdadc4963cfb45383e4102dff1cf`. Se prepara el build nativo de Rust para Apple y el enlace Swift/C solo en la extensión. En la barra, las sugerencias locales arrancan desactivadas y requieren un toque para aplicar un cambio. No se consulta texto en campos especializados, seguros o con corrección desactivada; se rechazan selecciones, ediciones en mitad de palabra, números y direcciones. No hay historial, red en la extensión ni aprendizaje. La app incorpora una pantalla real de prueba con campos de texto, email, URL y seguro, que limpia al salir o pasar a segundo plano.

El build recibe [la lista original AOSP de español](https://github.com/wasi-master/wmkeyboard-data/blob/801f31a4e314999b586ca6f5162396f65de17bc0/data/es/es_aosp.txt.gz): rev. fija, doble verificación SHA-256, aviso Apache-2.0 incluido. El primer corte determinista mantiene 50.000 palabras; no afirma precisión chilena. No se agregan corpus con condiciones de redistribución no evaluadas. Tampoco se aplican correcciones silenciosas ni se predice la palabra posterior. Falta comprobar enlace Apple con el símbolo de producción tras este cambio e interacción del teclado activado. No se da por terminada la paridad visual.

### 2026-12-09 · Diagnóstico de CI del puente

En el [run de la integración](https://github.com/Aless-sz/WM/actions/runs/48398258848/job/148640568498) Swift aprobó el parseo y las 39 pruebas de política. El [job Rust](https://github.com/Aless-sz/WM/actions/runs/48398258801/job/148640567615) se detuvo antes de probar por un fallo de Cargo al leer la lista de exclusión del checkout disperso al calcular el fingerprint del nuevo build script. Los runners Bash de WM-iOS compilan ahora una copia temporal de las fuentes seleccionadas, sin metadatos Git, igual que la prueba local ya exitosa. No se modifica Android. Se vuelve a probar en CI.

### 2026-12-09 · Corrección opcional y apariencia nativa

Primer equivalente de Apariencia/Teclas: sistema/claro/oscuro, nombres de acento, restablecimiento de apariencia y ajustes desplazables. Se conserva el modo anterior si había una elección persistida. La corrección automática tiene otro interruptor, desactivado de fábrica, además del de sugerencias. Solo se aplica al pulsar espacio al final de campo normal para intercambio contiguo inequívoco en minúscula de al menos cinco letras. Con datos ficticios del corpus se observó `gracais`→`gracias` como candidato único y `graicas` con dos candidatos, que la política nueva rechaza. No se proclama equivalencia con el corrector Android.

CI añade pruebas puras de política y una prueba de interfaz de la app contenedora: navegación al panel, escritura de texto ficticio, campo seguro enmascarado y limpiar. No prueba que WM-Aless esté activado; la propia extensión requiere una prueba real separada. No se publican binarios, capturas ni artefactos.

### 2026-12-09 · Pasaron las pruebas Linux de la integración

[Motor y corpus, run 48398486676](https://github.com/Aless-sz/WM/actions/runs/48398486676/job/148641350796): restaurar la compilación en una copia sin Git resolvió el error de fingerprint. Rust pasó 4/4 sin corpus y 5/5 con corpus; los clientes C y Swift del ABI pasaron y las 50.000 entradas ocuparon 750.696 bytes. [Run 48398750756 / policy](https://github.com/Aless-sz/WM/actions/runs/48398750756/job/148642290640): Swift 6.4.3, 52/52 policy, 0 fallos incluidos tema y corrección. Se añade un test independiente del adaptador Swift de producción con el diccionario verificado. El simulador de la integración nueva aún no tenía resultado al registrar esto.

### 2026-12-09 · Enlace de producción verificado y ajuste de smoke

El [run 48398975634](https://github.com/Aless-sz/WM/actions/runs/48398975634/job/148643095139) pasó el adaptador Swift con el corpus original y corrección conservadora: completado `graci`→`gracias`, mayúscula/ñ, palabra conocida conservada, transposición inequívoca y ambigüedad rechazada. En [macOS Intel, run 48398486662](https://github.com/Aless-sz/WM/actions/runs/48398486662/job/148641350604), `cargo rustc` para x86_64-simulator y Xcode 16.4 compilaron y enlazaron el archivo Rust en `WMKeyboardExtension.debug.dylib`, y los avisos de diccionario se copiaron a la extensión. El smoke se detuvo antes del arranque porque buscaba el símbolo de Rust en el lanzador de Debug. Ahora comprueba la biblioteca Debug, o el ejecutable si no existe. El arranque de la nueva integración y el XCTest siguen sin verificación hasta el siguiente run.

El usuario pidió ver la app: este run obtiene una captura real de su pantalla de inicio en el simulador antes de escribir datos de prueba. Solo se guarda cifrada en el log público, sin subir artefactos ni publicar la app. No equivale a una captura de la extensión activada.

### 2026-12-09 · Prueba del teclado del sistema, no solo del contenedor

Nuevo XCTest usa API pública de interfaz: abre Ajustes → General → Teclado → Teclados, activa WM-Aless sin acceso completo, vuelve a la app, usa el globo y exige un control AX propio de la extensión. Pulsa la tecla «ñ» del teclado WM y comprueba el texto del host; `typeText` no sustituye la prueba del teclado (solo se usa en el campo seguro para probar el teclado del sistema). Después verifica completar `graci`, activar/desactivar corrección, `gracais` frente a `graicas`, palabra conocida, tema oscuro, gesto hacia abajo, URL, email y campo seguro. Cada punto usa datos ficticios.

Capturas XCUI de teclado real (cuando se alcance cada punto) se extraen del xcresult temporal y salen cifradas en el log público para recuperar las imágenes en el chat privado; no se suben artefactos. Este checkpoint incorpora la prueba, aún no acredita que los escenarios se hayan ejecutado con éxito. Fuentes: [Apple, instalación de un teclado](https://developer.apple.com/documentation/uikit/creating-a-custom-keyboard), [Apple, campos seguros](https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface). Los resultados se anotarán con sus enlaces en el siguiente checkpoint.

### 2026-12-09 · Evidencia de app y primera navegación del teclado

El [run 48399504465](https://github.com/Aless-sz/WM/actions/runs/48399504465/job/148644985899) compiló, verificó el símbolo Rust/aviso AOSP y arrancó la nueva app en iPhone SE (3.ª gen.) / iOS 26.2. Se recuperó la captura real de su pantalla inicial y se entregó en el chat privado. Su prueba del panel falló inicialmente en la lectura de texto. En el siguiente [run 48400777857](https://github.com/Aless-sz/WM/actions/runs/48400777857/job/148649566398), el panel normal/seguro/limpiar pasó; la prueba de activación navegó por General → Keyboard pero XCTest lanzó «Failed to determine hittability» al inspeccionar la celda virtualizada «Keyboards, 2». No llegó a activar WM-Aless. No hay captura de teclado ni evidencia de tecleo, predicción, corrección, tema o gesto en esta corrida.

Corrección aislada del test: preferir botón/texto/celda por etiqueta exacta y comprobar marco visible; tocar el centro del marco que XCTest observa, no coordenadas fijas, y no consultar la propiedad que abortó el test. No se cambia el teclado ni Full Access. Se mantiene la captura protegida en CI y se repite con runner estándar Intel, sin publicación ni artefactos pagados.

### 2026-12-09 · Contexto mínimo, opciones independientes, IA simulada y ARM64

Partida `79b72be34c7c611bee5fc70fa3713bbbaa1442f9`. En UIKit, las letras normales evitan la consulta de puntuación; si ambas opciones locales están apagadas, no se consultan selección ni contexto. Las sugerencias solo consultan el contexto cuando su barra está activa. Los callbacks síncronos durante una edición propia se agrupan; se examina selección y contexto a la derecha antes de leer a la izquierda. Para corregir solo se lee al pulsar espacio al fin de texto; las dos opciones se activan por separado, sin habilitar reemplazos por defecto. Se añadieron regresiones del flujo de lecturas y las cuatro combinaciones de ajustes. XCTest cubre corrección con la barra apagada e incorpora rotación y un toque de tecla ñ en horizontal; no se consideran ejecutadas sin log.

Nuevo [contrato de IA](AI_ROADMAP.md) solo en la app: sin interfaz pública activa, red, modelos, proveedor, portapapeles ni acceso completo. Pruebas de bloqueo de motor real, límite UTF-8, aplicación explícita y vistas previas caducadas o de otra sesión. Nuevo [plan A16](A16_VALIDATION.md) y flujo estándar ARM64 para dos plataformas Apple por separado, sin firma, tiempo medido de A16 ni artefactos.

### 2026-12-09 · Resultado Linux: 66/66

[Run 48405363720, job Swift](https://github.com/Aless-sz/WM/actions/runs/48405363720/job/148666018320), commit `164845bbbcd115bf1cddfd4d3b0ac6d4f79dcc3c`: **66/66 aprobadas, 0 fallidas**. Verifica cuatro combinaciones de sugerencias/corrección, lecturas diferidas a la izquierda, simulación IA sin rutas reales, vistas previas de una sola aplicación, invalidadas y confinadas a su sesión. Los jobs Intel y ARM64 no habían terminado al registrar esto. Las tres ramas Android se comprobaron en `8fec63065cfb119b59cfb3848b82443821103695` tras publicar el commit de código. No se desplegó ni se usaron runners de pago.

### 2026-12-09 · Barra, categorías de emojis, gesto de espacio y pantallas de información

Partida `528a59d70cac05c336b0ffa97160184709fee116`. Revisados directamente en Android: [entradas de Ajustes](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/RootEntries.kt), [catálogo de emojis](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/assets/emoji/catalog.tsv), [gesto de cursor](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L36012-L36029) y [ThemeSpec](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt).

- Barra: acción de emojis sin reemplazar el globo; se conservan los controles de cursor, ajustes y ocultar. Panel con las diez categorías base de Android, una muestra de 254 secuencias Unicode verificadas, ordenadas como en el catálogo original y renderizadas por iOS y acciones ABC, espacio y borrado. Disponible solo en campos de texto normales. No copia arte ni palabras clave del catálogo; no guarda historial, consulta texto, descarga fuentes ni usa portapapeles.
- Teclas: borde opcional, apagado por defecto; restablecer apariencia lo vuelve a apagar. Del gesto original se adapta solo el arrastre horizontal sobre espacio para mover el cursor por pasos, con interruptor local. No hay aceleración, selección, gesto 2D ni escritura por deslizamiento. El gesto hacia abajo y el toque normal de espacio se mantienen; no se confunde deslizar el panel de emojis con ocultar la extensión.
- La app contenedora añade pantallas de Privacidad y Acerca de siguiendo las rutas originales, sin compartir preferencias con la extensión. Se conservan la atribución, el layout original, el diccionario existente y el panel de escritura ficticia.
- Añadidos seis casos Swift del gesto y pruebas del panel, inserción real de emoji, navegación, arrastre horizontal y captura de la cuadrícula en el XCTest. `git diff --check` y `bash -n ios/Tests/sim-smoke.sh` pasaron en Linux. Xcode/Swift no disponibles en el entorno local: se verificará el resultado en GitHub Actions, no se presume éxito. Sin red, nuevos permisos, gasto ni publicación.

### 2026-12-09 · Diagnóstico de globo y panel; ARM64 cruzado; controles de fila y barra

- [Simulador 48403202898](https://github.com/Aless-sz/WM/actions/runs/48403202898/job/148658258666): compiló app y extensión; llegó a confirmar WM-Aless en la lista de teclados sin habilitar acceso completo. El job agotó su ventana de ejecución antes de verificar selección o escritura. [Simulador 48405363720](https://github.com/Aless-sz/WM/actions/runs/48405363720/job/148666018944): de nuevo compiló, arrancó y encontró WM-Aless en la lista. La antigua selección tocó el botón `emoji` de Apple; el snapshot de la jerarquía AX muestra que ya en esa pantalla aparece `Next keyboard` con valor `WM-Aless`. El bucle terminó antes de tocarlo. No se verificó que apareciera un control propio de WM ni hubo capturas de la extensión. El otro XCTest, que corrió después, envió `typeText("azul")` y no observó el valor esperado; no demuestra pérdida de texto de WM. Es plausible que influyera el estado del teclado de Apple, pero el log no confirma la causa del panel.
- Cambios de prueba: limitar el recorrido a cuatro intentos basados en controles visibles del teclado de iOS y preferir el control cuyo valor expone WM-Aless. No emplea APIs privadas, coordenadas fijas ni preferencias del sistema directas. El test del panel pasa a la primera clase del esquema serial y toca teclas QWERTY del sistema en vez de asumir que `typeText` funciona con cualquier teclado. Espera el valor AX de texto y comprueba que el campo seguro cambie sin exponer su valor ficticio. Se amplía de 25 a 35 minutos una sola vez el techo fijo del job estándar para evitar que el arranque lento del simulador corte la prueba o la captura.
- [Job ARM64 48405363921](https://github.com/Aless-sz/WM/actions/runs/48405363921/job/148666018342): cancelado antes de asignar host; GitHub anotó falta de adquisición del runner y restricciones de capacidad ARM64. Alternativa: runner Intel estándar gratuito para repositorios públicos, compila Rust, Swift y la extensión con `ARCHS=arm64` para iOS y simulador, SDKs distintos. El script admite arquitectura explícita sin cambiar los destinos por defecto. Se comprueban arquitectura, plataforma Mach-O y símbolo C; no intenta arrancar un simulador ARM64 sobre Intel ni mide un iPhone físico. [Runners estándar](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) · [Targets Apple de Rust](https://doc.rust-lang.org/stable/rustc/platform-support/apple-ios.html).
- [Run 48408049329, Swift](https://github.com/Aless-sz/WM/actions/runs/48408049329/job/148675648744) pasó **72/72, 0 fallos** sobre `3ab3a92`. Su job Intel ya completó compilación de la app y extensión; la evidencia del teclado aún se está comprobando.
- Port incremental sobre `3ab3a92`: fila numérica opcional en letras de campos normales (apagada por defecto, sin duplicar la capa de símbolos) y control para mostrar u ocultar flechas del cursor. Conserva acceso a Ajustes, ocultar, emojis y globo del sistema. Se contrastó [la visibilidad original de fila](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L29843-L29871) y [el filtrado de la barra original](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L29998-L30028). No incorpora reordenación completa, red ni permisos. XCTest cubre uso de fila, ausencia de doble número y accesos permanentes; pendientes resultados. `git diff --check` y validación de sintaxis de scripts pasaron en Linux.

### 2026-12-09 · Galería local, barra ordenable y control de gesto

Partida `46787f18d0fb641fb4227e40c1e6be21c4b816e1`. En Ajustes de la extensión se añadió una galería de nueve tarjetas: Original conserva la apariencia iOS anterior; las otras ocho usan semillas de color exactas de las familias del [ThemeSpec](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L1812-L1865) ([otros](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L1943-L1945), [familias recientes](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/theme/src/main/java/com/wasimaster/wmkeyboard/core/theme/ThemeSpec.kt#L2173-L2179)). El modo sistema/claro/oscuro y el preset son independientes. La mezcla sRGB, las variantes adaptativas y el contraste de Intro son decisiones UIKit, no una copia píxel a píxel. No se importan texturas, packs ni temas descargables.

La barra permite fijar, ocultar y subir/bajar tres herramientas locales: Emojis, Flechas y Números/Símbolos. Los controles del teclado que siempre deben estar accesibles (Ajustes, Ocultar y globo cuando lo pide iOS) no forman parte de esta lista. El restablecimiento requiere un segundo toque y no cambia tema, fila numérica, gestos, sugerencias ni corrección. Ante preferencias inválidas se descartan identificadores ajenos y duplicados; una barra intencionalmente vacía se conserva. Equivalente accesible del [editor de fijados de Android](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/feature/ime/src/main/java/com/wasimaster/wmkeyboard/ime/ui/KeyboardScreen.kt#L10944-L10957), sin replicar todavía drag and drop ni herramientas que requieran permisos.

Se añadió el interruptor de gesto global hacia abajo, independiente del arrastre horizontal del espacio. Android tiene ajustes separados, como [gesto de barra](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/AppearanceLayoutScreens.kt#L635-L652) y [gestos del espacio](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/TypingSettingsScreens.kt#L3578-L3647); este port no tiene todavía acciones distintas por toque corto/largo ni zona. Se mantiene el botón manual de ocultar.

Pruebas: en `46787f1`, [Swift 48410082243](https://github.com/Aless-sz/WM/actions/runs/48410082243/job/148682944768) volvió a aprobar **72/72** y [Rust 48410082144](https://github.com/Aless-sz/WM/actions/runs/48410082144/job/148682944558) pasó 4/4 sin corpus y 5/5 con corpus. Se añadieron ocho casos de orden y persistencia y un recorrido XCTest de selección de tema/reordenación, aún no comprobados en la galería. `git diff --check` pasó en Linux. El CI de simulador y ARM64 no tenía resultado final al anotar esto. Las ramas Android siguen en la revisión de referencia; sin red, acceso completo, publicación ni runners de pago.

### 2026-12-09 · ARM64 y 80 pruebas verificadas; dimensiones, estilo, idiomas y calculadora local

- [ARM64 48410082216](https://github.com/Aless-sz/WM/actions/runs/48410082216/job/148682945032), commit `46787f1`: Intel estándar cruzó a ARM64 para **IOSSIMULATOR** e **IOS** sin firma. Se verificaron arquitectura, plataforma Mach-O y el símbolo Rust de producción. No se ejecutó en un iPhone 14 Pro ni se midió su rendimiento.
- [Swift 48411197771](https://github.com/Aless-sz/WM/actions/runs/48411197771/job/148686967692), commit `ed5675f`: **80/80, 0 fallos**. Los ocho casos nuevos cubren orden, migración, filtrado y persistencia de herramientas; no constituyen verificación visual de la galería.
- [Simulador 48408049329](https://github.com/Aless-sz/WM/actions/runs/48408049329/job/148675648072), commit `3ab3a92`: compiló y arrancó; pasaron los dos XCTest del contenedor (navegación Privacidad/Acerca de y escritura, máscara y limpieza del panel). La prueba del teclado confirmó registro en Ajustes pero falló con el **selector anterior**, sin captura de teclado. Los runs con el selector corregido aún no tenían resultado al anotar esto.
- Port siguiente: editor básico para radio de teclas, borde y animación; tres alturas por clase vertical, separación y márgenes locales acotados, con restablecimiento independiente; pantalla de escritura/gestos con sugerencias y corrección independientes; ruta Idiomas con español LatAm y francés AZERTY. Las filas, holds y parte de la página secundaria vienen del [código original](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/language/src/main/java/com/wasimaster/wmkeyboard/core/layout/BuiltInLayouts.kt#L882-L926), MIT incluido. La extensión actualiza `primaryLanguage` por API pública y no confunde ese ajuste con el globo del sistema. Francés es solo layout: no consulta el diccionario ni el contexto para sugerencias/corrección; conserva las preferencias de español. Página de símbolos extendida con alternates, sin composición de teclas muertas. [Dimensiones originales](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/app/src/main/java/com/wasimaster/wmkeyboard/app/AppearanceLayoutScreens.kt#L2377-L2433).
- Herramienta local: calculadora de cuatro operaciones en la app contenedora a partir del alcance básico de [CalcEngine](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/tools/src/main/java/com/wasimaster/wmkeyboard/core/tools/CalcEngine.kt), sin evaluación de expresiones, historial, inserción, portapapeles directo ni acceso al documento del teclado. Añadidas 15 pruebas Swift y nuevos escenarios XCTest; sin afirmar que se ejecutaron al preparar el cambio. `git diff --check` y `bash -n ios/Tests/sim-smoke.sh` pasaron.
- Glide: [plan de reutilización del Rust original](GLIDE_ROADMAP.md), sin activar el gesto ni integrar modelos. Sin redes, acceso completo, publicación ni ampliación de gastos.

### 2026-12-09 · Primera escritura real; puente glide y evaluación de IA aislada

- [Swift 48412844042](https://github.com/Aless-sz/WM/actions/runs/48412844042/job/148692812985), `f23bbff`: **95/95, 0 fallos**. Esto incluye dimensiones, modelo de idioma y calculadora local; no prueba visual de UIKit.
- [Simulador 48410082243](https://github.com/Aless-sz/WM/actions/runs/48410082243/job/148682945393), `46787f1`: **WM-Aless se seleccionó con el globo, mostró sus controles y su tecla ñ insertó «ñ» en el campo**. Captura real de ese iPhone SE simulado, verificada y enviada en el chat privado. Pasaron también las dos pruebas del contenedor. El XCTest se detuvo al no aparecer la sugerencia «gracias» con «graci»; no demuestra predicción, corrección ni las pruebas posteriores. Se mantiene separado el resultado del corpus Swift/Rust.
- Se adapta la sugerencia explícita al caso en que la API no provee contexto derecho: valida el prefijo y permite solo añadir su sufijo al tocar, **sin borrar texto, añadir espacio ni corregir automáticamente**. La corrección sigue requiriendo confirmar fin de texto. Se desconoce todavía si el contexto faltante fue la causa del fallo de UIKit; el siguiente run lo comprueba funcionalmente. No se agregan registros de texto.
- Implementada la ABI de [glide](GLIDE_ROADMAP.md) Rust original sobre AOSP, cliente Swift transitorio, topes y pruebas de trayectorias, Unicode, buffer/memoria y cancelación. No se habilita la captura de gestos en el teclado hasta validar esta fase; no hay modelos ni red. Se añadió ajuste de letras grandes al editor local de tema, no a botones de navegación.
- [IA local](AI_ROADMAP.md): la app solo tiene simulación. A16 no es compatible con Apple Intelligence; llama.cpp app-only sería plausible con dependencias auditadas y un artefacto local pequeño ya autorizado, ninguno verificado/incluido. No se descargan modelos, no se habilita red, acceso completo ni nuevos permisos.

### 2026-12-09 · Glide UIKit opt-in y capturas específicas

- [Run 48413883984, Swift](https://github.com/Aless-sz/WM/actions/runs/48413883984/job/148696551940): **107/107, 0 fallos**. [Run 48413884200, motor](https://github.com/Aless-sz/WM/actions/runs/48413884200/job/148696551668): **7/7 sin corpus, 8/8 con corpus**, adaptador de producción llamó glide de Rust sobre trayectoria sintética. RSS máximo del proceso combinado Linux: **30.056 KiB**; no mide uso exclusivo de glide ni sustituye memoria de la extensión en A16.
- [Galería en simulador, run 48411197771](https://github.com/Aless-sz/WM/actions/runs/48411197771/job/148686967125): ambas pruebas de la app pasaron. En ese run el control «Next keyboard» indicó WM-Aless pero no apareció el marcador de la extensión tras tocarlo; sin evidencia de galería ni teclado para ese commit. No invalida la escritura real del run 48410082243 ya entregada. La prueba incorpora una alternativa pública y acotada: pulsación larga del globo y opción de WM-Aless si aparece con etiqueta exacta.
- Se conectó el [piloto táctil de glide](GLIDE_ROADMAP.md) al puente validado, con opt-in español, un dedo, topes, cola serial sin acumulación y cancelación por cambio de vista/documento/selección/geometría, tiempo o presión de memoria. No lee contexto ni inserta nada hasta tocar una sugerencia. XCTest lineal y captura propia preparados, todavía sin resultado real.
- Se adaptaron iconos de barra y teclas de acción con SF Symbols y etiquetas accesibles. Se mantiene el control del globo de iOS; se conservan los caracteres de respaldo si iOS no encuentra un símbolo. Inicio de gesto hacia abajo reducido a barra/espacio. Se prepararon capturas separadas de iconos, galería, autocorrección, francés/símbolos y glide, archivadas solo al comprobar la acción que muestran. Sin redes, permisos, gasto ni publicación.

### 2026-12-09 · XCTest independientes, contraste, inglés e inspector Unicode

- Verificado que [Swift 48415072338](https://github.com/Aless-sz/WM/actions/runs/48415072338/job/148700811590) pasó **107/107** en `4490085`; ese número no valida el gesto UIKit. Los resultados del simulador de predicción/autocorrección/glide seguían pendientes al anotar.
- Se reemplazó el caso monolítico por XCTest separados: selección y ñ, predicción, corrección, glide, emoji, tema/rotación, galería/barra, dimensiones/símbolos franceses, gesto/filas, campos privados e inglés. Cada uno abre un campo limpio y ajusta sus opciones sin depender del éxito anterior. Se comparte solo el registro del teclado confirmado en Ajustes dentro de la ejecución serial; un fallo de preparación puede reintentarse desde el nivel visible de Ajustes. Si falla la prueba se conserva el resultado del resto y se registran solo eventos de inicio/cierre de la extensión en el simulador. Límite por caso de 180 s, job estándar sin paralelo y con techo 42 min para exportar evidencias, ningún runner pagado.
- Port incremental: contraste reforzado opcional de letras/espacio en el editor (independiente del tema); inglés QWERTY con alternates del [original](https://github.com/Aless-sz/WM/blob/8fec63065cfb119b59cfb3848b82443821103695/core/language/src/main/java/com/wasimaster/wmkeyboard/core/layout/BuiltInLayouts.kt#L758-L787), sin diccionario, autocorrección ni glide en ese idioma. Inspector Unicode de texto ingresado manualmente en la app: agrupa grafemas, muestra puntos de código y limpia al salir. Solo texto explícito; no lee contexto, portapapeles, red ni guarda historial.
- [Dependencias de llama.cpp evaluadas](AI_ROADMAP.md): Xcode/CMake, slices Apple separados, bibliotecas estáticas CPU/Accelerate y app-only; opción Metal después de medir. El XCFramework de ejemplo no es el binario mínimo. No se descargaron modelos, no se integró un runtime ni se cambió el requisito iOS.
- `git diff --check` y `bash -n ios/Tests/sim-smoke.sh` pasaron. Nuevas pruebas Swift y XCTest pendientes, no sustituyen la captura real y el toque de ñ ya verificados y entregados.

### 2026-12-09 · Resultados de CI: 111 pruebas Swift y regresión de predicción

- [Swift 48416050654](https://github.com/Aless-sz/WM/actions/runs/48416050654/job/148704301578) en `d6a4ff8`: **111/111, sin fallos**; compilación de la app y la extensión correcta. XCTest por función aún en curso.
- [Simulador 48412844042](https://github.com/Aless-sz/WM/actions/runs/48412844042/job/148692813818) en `f23bbff`: las dos pruebas de la app pasaron y la extensión escribió, pero el caso monolítico falló al no encontrar «gracias» tras «graci». Solo hubo evidencia de escritura básica, no de predicción aceptada; autocorrección y glide no quedan validados por ese run. El resultado antecede al ajuste de sufijo de `3c640b8`.
- [Simulador 48413883984](https://github.com/Aless-sz/WM/actions/runs/48413883984/job/148696552472) ya con el modo de sufijo: pasó la navegación de Privacidad/Acerca de. En el panel, XCTest agotó la espera aunque el valor AX final era «Azul»; no es un aprobado. El globo indicaba WM-Aless como siguiente, pero no apareció el marcador de la extensión. No ejercitó la predicción ni generó capturas. Este run antecede a la alternativa de pulsación larga y a las pruebas divididas.

### 2026-12-09 · Selector, editor por roles y piloto de enlace de llama.cpp

- Comparación de [48410082243](https://github.com/Aless-sz/WM/actions/runs/48410082243/job/148682945393) y [48415072338](https://github.com/Aless-sz/WM/actions/runs/48415072338/job/148700811021): ambos vieron la ruta Emoji → «Next keyboard: WM-Aless» en iOS 26.2. El primero llegó al marcador y escribió ñ. El segundo pasó las dos pruebas de la app pero no mostró el marcador tras varios toques, incluso con la alternativa previa de pulsación larga; cero capturas nuevas de teclado. El valor AX del globo indica el siguiente teclado, no que se haya activado. La causa exacta (entrega del toque, transición o inicio de la extensión) no se ha demostrado.
- XCTest distingue toque semántico de XCTest cuando el control es alcanzable, menú público de cambio de teclado con coincidencia exacta visible y toque al centro de los límites observados; espera un marcador de WM-Aless y registra la ruta y presencia del teclado del sistema. No usa APIs privadas ni altera las preferencias del sistema fuera de la UI. El XCTest de la app ahora comprueba el valor final de accesibilidad («Azul») después de esperar, en vez de tratar el fin del temporizador como un fallo si el valor ya coincide.
- Editor: cinco controles independientes y persistentes (fondo, letras, modificadores, espacio e Intro), colores opacos acotados con texto negro o blanco según luminancia, muestra de cuatro teclas y restablecimiento de colores. El contraste reforzado tiene prioridad en letras y espacio. Pruebas Swift añadidas; pendiente verificación UIKit.
- Piloto [llama.cpp](AI_ROADMAP.md): CI gratuito, llama.cpp fijado, CPU/Accelerate y sonda de enlace solo en un proyecto temporal de la app. Comprueba ARM64 de dispositivo y x86_64 de simulador, ausencia de símbolos del motor en la extensión y ausencia de GGUF/dependencias directas de red; no ejecuta la sonda, descarga modelos ni cambia el proyecto habitual. Compilaciones pendientes; validación local de sintaxis no sustituye Xcode.
- [Swift 48419972625](https://github.com/Aless-sz/WM/actions/runs/48419972625/job/148718249753), `ab57b26`: **115/115** (cuatro pruebas nuevas de roles/colores); esa cifra no valida UIKit. [Piloto de enlace 48419972878](https://github.com/Aless-sz/WM/actions/runs/48419972878) en curso. La sintaxis de la sonda C se verificó con los encabezados reales del pin.

### 2026-12-09 · Inglés y francés sin red en el teclado

- Puerto de listas de palabras AOSP LatinIME de [WM Keyboard Data, revisión fija](https://github.com/wasi-master/wmkeyboard-data/tree/801f31a4e314999b586ca6f5162396f65de17bc0), con aviso Apache-2.0, SHA-256 de comprimido y texto verificadas en compilación, orden de frecuencia conservado y verificación estructural del trie. Topes: 30.000 palabras en inglés de EE. UU. y 45.000 en francés; 50.000 en español sin cambio. Los datos solo se descargan al compilar en CI, se compilan a blobs estáticos; no hay descargas ni acceso a red en ninguna app instalada.
- ABI Rust/Swift con idioma explícito, candidatos por el layout activo y validación de Unicode acorde al corpus; no se cruza el idioma al buscar. La autocorrección sigue requiriendo un límite de palabra confirmado, las sugerencias no son escritura silenciosa y los campos privados/especializados conservan las restricciones. Glide sigue limitado a español. Pruebas de prefijos, acentos, idioma desconocido y contrato Swift/Rust añadidas; no equivalen a escritura real en simulador.
- [Piloto de enlace 48419972878](https://github.com/Aless-sz/WM/actions/runs/48419972878): CMake configuró en ambos SDK, pero la guardia detectó seis opciones no consumidas por el pin con utilidades y servidor fuera del grafo. Se retiraron solamente estas opciones inertes y se añadió un control explícito del grafo Ninja; todavía no hay enlace Apple comprobado.
- Empaquetado local con los corpus reales: inglés 478.160 bytes y francés 675.368 bytes (1.153.528 adicionales en disco, no RSS). Rust con ambos corpus: **9/9**, incluyendo «helicopt» → «helicopter» y «écol» → «école». `bash -n`, sintaxis del consumidor C y `git diff --check` aprobados. Falta el resultado de Apple y la interacción UIKit.
- Verificación local posterior con los tres corpus originales: **10/10 Rust**, incluido ABI por idioma, acentos y glide previo. Consumidor C enlazado al archivo estático: pasó sus pruebas de punteros, UTF-8, límites, prefijo y corrección. Español: 50.000 palabras, 750.696 bytes. Validación del consumidor Swift y del teclado UIKit queda en CI.

### 2026-12-09 · Enlace Apple verificado y resultados CI por separado

- [Piloto 48420316491](https://github.com/Aless-sz/WM/actions/runs/48420316491), `8f01c06`: **2/2**. Enlace estático CPU/Accelerate en la app contenedora, iOS 16.0, ARM64 dispositivo y x86_64 simulador. Pasaron controles de arquitectura/plataforma, símbolos del motor ausentes en la extensión, ausencia de GGUF y dependencias directas de red. No se ejecutó la sonda ni hubo inferencia, instalación o prueba en iPhone físico.
- [Motor 48420316652](https://github.com/Aless-sz/WM/actions/runs/48420316652/job/148719471206): **8/8** sin corpus y **10/10** con tres corpus; pasó el consumidor Swift con inglés/francés originales y conservó español y glide sintético. [Swift 48420316466](https://github.com/Aless-sz/WM/actions/runs/48420316466/job/148719472202): **115/115**; no equivale a escribir en UIKit.
- [Simulador 48416050654](https://github.com/Aless-sz/WM/actions/runs/48416050654/job/148704302185), anterior al toque semántico: **2/2** casos de la app. iOS vio el registro de WM-Aless pero no apareció su control propio, incluso en las pruebas independientes. No llegaron a ejercer predicción, autocorrección ni glide. Hubo timeouts de lanzamiento y cancelación global a las 22:46 UTC; cero capturas nuevas exportadas. Los simuladores de los dos checkpoints posteriores están en curso.

### 2026-12-09 · Escritura real: predicción y glide validados

- [Simulador 48420316466](https://github.com/Aless-sz/WM/actions/runs/48420316466/job/148719472819), `8f01c06`: **9/13 XCTest aprobados** (2/2 app y 7/11 extensión). En el teclado real, teclear «graci» y tocar «gracias» completó la palabra. El caso glide hizo un deslizamiento y comprobó que no se insertó texto antes de aceptar la candidata. Pasaron emoji, tema oscuro y rotación, galería Océano y barra, dimensiones/AZERTY y símbolo €, gesto en espacio y fila numérica. Se exportaron evidencias cifradas SUGGESTION, GLIDE, EMOJI, DARK, THEME y LOCALE. La galería prueba un preset, no los cinco colores manuales; AZERTY con € no prueba predicción francesa.
- Pendientes de ese mismo run: arranque con globo y caso de campos privados no alcanzaron el control de la extensión. Autocorrección no llegó a la comparación positiva: XCTest no pudo alcanzar el ajuste «Corregir al pulsar espacio: no», aunque la fase con corrección apagada terminó. Inglés falló antes de probar la escritura: AX no pudo hacer visible el botón Ajustes con límites fuera del área útil. No son fallos confirmados de los motores ni comprobaciones de ambos idiomas en UIKit. Próximo paso: estabilizar altura/transición y seleccionar por un control visible y alcanzable, después aislar las dos pruebas.
- [Simulador 48419972625](https://github.com/Aless-sz/WM/actions/runs/48419972625/job/148718250126), `ab57b26`: el menú expuso la fila exacta de WM-Aless repetidas veces, pero no apareció su marcador. Privacidad/Acerca de pasó; la otra prueba de la app observó campo vacío. El job se canceló antes de terminar el resto, sin capturas nuevas. El selector sigue intermitente; el éxito del siguiente run no identifica la causa.

### 2026-12-09 · Paridad visual Android: símbolos, barra, temas y ajustes

- Comparadas la captura privada de Android y la evidencia iOS anterior. La primera usa Símbolos primarios con fila numérica, la segunda mostraba extendidos; se añade una captura comparable en el flujo real iOS. [Matriz visual y fuentes originales](VISUAL_PARITY.md): se porta el orden y alternantes del renderer Android, sin duplicar dígitos y conservando el globo público de iOS. Nueve trazados Material Symbols originales con aviso; círculos y toolbox local; geometría, tipografía y pistas adaptadas a UIKit. Sin portapapeles, acceso completo, música, red ni nuevos permisos.
- Galería: dos presets AMOLED de ThemeSpec, muestra lavanda y color de la barra separado. La app de ajustes sigue la organización Android por categorías y tarjetas, conserva accesibilidad y controles efectivos; incorpora binarios Inter y Manrope originales verificados con su licencia OFL. Los ajustes de la extensión permanecen aislados.
- XCTest: focos y coordenadas ancladas a elementos visibles; comprobación de marcador tras reenfocar de forma acotada, IDs estables para autocorrección/sugerencias en panel de escritura y aserciones de privacidad preservadas. Se añade `SYMBOLS` con comprobación de filas y escritura real de @. Pendiente resultado del simulador; no se vuelve a presentar evidencia anterior como prueba del port nuevo.

- [Swift 48432042079](https://github.com/Aless-sz/WM/actions/runs/48432042079/job/148760932558), `ca7c8ed`: **119/119**. Incluye comprobaciones de filas primarias/extendidas y pistas. XML de iconos, plist, hashes de fuentes originales, `bash -n` y `git diff --check` verificados. La compilación y el resultado UIKit se registrarán por separado.

### 2026-12-09 · Alternantes, herramientas reales y perfil visual iPhone 14 Pro

- Port de la bandeja flotante de alternantes de Android: mantiene pulsación de 300 ms, primera opción con soltado sin deslizar, guiado a partir de 12 pt, alcance limitado a 24 pt y cancelación al salir. La bandeja crece durante 140 ms y omite la animación con Reducción de movimiento. Se ajusta al teclado, no al host, y VoiceOver puede abrir opciones tocables. Sin captura de contexto adicional.
- Toolbox con acciones reales: emojis, símbolos, flechas y calculadora local; usa un motor Decimal compartido con la app. No modifica el campo hasta tocar «Insertar resultado». No guarda operandos ni habilita portapapeles, música, red o acceso completo. Cuatro iconos Material originales más.
- Editor: radios independientes de tecla, modificador, acción, herramientas y menú flotante, herencia, reinicio exclusivo y vista previa. App separada: tema Sistema/Claro/Oscuro/AMOLED que sí cambia la app; guía de activación al campo real, sin fingir que cambia la extensión. Aviso OFL visible.
- CI: prioriza simulador iPhone 14 Pro, incluso creándolo temporalmente si el runtime instalado lo admite. Si no, prueba modelo compatible con la misma geometría (diferenciado explícitamente) antes de recurrir a otro ancho. Registra resolución PNG antes de redimensionar, tamaño UIKit, modelo y runtime. Cuatro fixtures Python de selección pasaron localmente; no son una ejecución iOS. Nuevas pruebas UIKit de inserción explícita de calculadora y alternante numérico; nuevas capturas de letras, herramientas y ajustes de teclado, además de símbolos, emojis y ajustes de app.

- [Swift 48434145200](https://github.com/Aless-sz/WM/actions/runs/48434145200/job/148768324114), `84418d1`: **130/130**. El contador pasa a incluir tres comprobaciones de idiomas previas que ya se ejecutaban; otras ocho verifican radios y colocación/selección de alternantes. Compilación y pruebas del simulador siguen separadas.

### 2026-12-09 · Catálogo completo de emoji Unicode original y controles de accesibilidad

- Catálogo local de Android: 1.923 filas (1.726 bases en diez categorías y 197 formas vinculadas) más 2.040 tonos y combinaciones exactas; verificación byte por byte contra ambos blobs originales fijados. Se empaqueta un TSV compacto de 101.842 bytes con licencia Unicode v3; no contiene keywords traducidas, historial, búsqueda remota, arte ni descargas. UIKit recicla celdas visibles y crea menús de variantes bajo demanda. La fuente de emoji de Apple puede representar algunos diseños de forma distinta; no se afirma paridad gráfica del arte Android.
- Entradas de paneles con los 190 ms y curvas del original (herramientas, galería, ajustes, emoji); respeta opción de animación y Reducción de movimiento. No se interpola el layout ni se captura la pantalla anterior; no se declara paridad de transición de cierre.
- Editor: colores independientes de estado presionado para normales, modificadores e Intro, contraste de tinta y vista previa. El toolbox mueve el cursor por palabra solo por toque, lado pedido, campo normal inequívocamente no seguro y sin selección; límites de 64 grafemas simples y de salto de línea, sin copiar ni guardar. Accesibilidad de la app adopta controles persistentes de alto contraste y escala de grises sin alterar la extensión.
- Los recursos, `bash -n` y `git diff --check` pasaron. CI de simulador previo compiló app y extensión; sigue en pruebas de interacción. Las imágenes equivalentes y las cuatro pruebas pendientes se registrarán con sus resultados reales, no se deducen de la compilación.

- [Swift 48435755704](https://github.com/Aless-sz/WM/actions/runs/48435755704/job/148773979983), `f136cee`: **141/141**, incluidos el catálogo exacto, formas/tonos, rechazo de recurso incompleto, lectura acotada del cursor y swatches presionados. Todavía sin resultado UIKit de este commit.

### 2026-12-10 UTC · Búsqueda local, RGB exacto y prueba de arranque llama.cpp

- Emoji: buscador con su propio teclado dentro del panel, nombres y palabras clave del blob Android original (inglés/bengalí), alias españoles acotados, consultas y resultados limitados. La entrada manual actual es latina y numérica; no lee el campo ni el portapapeles, no persiste consultas ni utiliza red. Se añade un caso de «cat» → «🐈» que exige campo intacto hasta la elección y una captura de resultados. La búsqueda no pretende portar los índices remotos de Android.
- Temas: canales RGB 0–255, código hexadecimal exacto, muestra y contraste automático por seis roles, reset independiente y compatibilidad con swatches previos. Personalización de herramientas: orden local y restablecible para cuatro utilidades reales, sin cambiar el orden de la barra principal ni simular herramientas no autorizadas.
- Piloto de llama.cpp: el ejecutable experimental del simulador, no la app de distribución ni la extensión, arranca y libera llama y un backend CPU solo con el valor efímero de opt-in del propio runner. Verifica marcador del proceso, ausencia de modelos, símbolos en la extensión y dependencias directas de red; ARM64 dispositivo permanece solo compilación. Este cambio prepara la prueba de ejecución: la conclusión requiere leer el marcador de CI, no basta el binario enlazado.
- `git diff --check` y sintaxis Bash pasaron; se comprueba que WMEmojiSearch.tsv es el mismo blob que el catálogo Android fijado. El resto de las pruebas y las capturas nuevas siguen por validar en CI.

- [Swift 48438177874](https://github.com/Aless-sz/WM/actions/runs/48438177874/job/148782447076), `b8109d5`: **150/150**, incluidos RGB, orden de herramientas, búsqueda por nombre exacto/alias y límites. Los casos UIKit y la [ejecución piloto](https://github.com/Aless-sz/WM/actions/runs/48438177875) aún no son resultados confirmados.

### 2026-12-10 UTC · Arranque real de llama.cpp; captura de la app en perfil iPhone 14 Pro

- [Piloto 48438177875, simulador](https://github.com/Aless-sz/WM/actions/runs/48438177875/job/148782447659), `b8109d5`: **PASS de ejecución**, con marcador del proceso WMAless tras inicializar llama.cpp, crear/liberar el backend CPU y cerrar el estado. [ARM64 dispositivo](https://github.com/Aless-sz/WM/actions/runs/48438177875/job/148782447389): pasó enlace estático, build-only. Ambos aislados de la extensión; sin GGUF, modelos, inferencia, instalación en iPhone físico ni dependencia directa de red detectada.
- [48434145200](https://github.com/Aless-sz/WM/actions/runs/48434145200/job/148768323593) y [48435755704](https://github.com/Aless-sz/WM/actions/runs/48435755704/job/148773980568) verificaron iPhone 14 Pro simulado, iOS 26.2, PNG nativo **1179 × 2556**. Las dos pruebas del contenedor pasaron en ambos. También pasó 2/2 app en [48432042079](https://github.com/Aless-sz/WM/actions/runs/48432042079/job/148760931917).
- Los tres jobs cancelaron tras intentos de activación que no alcanzaron un control de la extensión. Globo, predicción, autocorrección y glide no pasaron en estas corridas; no se clasifica como fallo de motores. Privacidad del teclado e inglés no llegaron a ejecutarse en ellas. No hubo nuevos adjuntos de letras, símbolos, búsqueda, herramientas o emoji; se guardó captura real de ajustes de la aplicación, no de la extensión. Los aprobados previos de predicción/glide no se invalidan por estos bloqueos. CI del último commit aún en ejecución a las 00:48 UTC; no se inició otro simulador a ciegas.

## 2026-12-10 · cierre del CI de interfaz `b8109d5`

- [Último job de simulador](https://github.com/Aless-sz/WM/actions/runs/48438177874/job/148782447674): compiló y pasó **2/2** pruebas del contenedor. `test01` probó el selector del sistema, que anunciaba WM-Aless como siguiente, sin encontrar el control visible de la extensión. `test02` falló en `WMKeyboardExtensionTests.swift:575` buscando «Add New Keyboard» en Ajustes, antes de ejercitar la predicción. `test03` empezó pero el job fue cancelado antes de terminar. `test10` (campos privados), `test11` (inglés) y `test14` (búsqueda y selección de emoji) no se ejecutaron. No salió evidencia nueva de la extensión.
- Causa documentada: bloqueo del flujo de selección/registro automatizado, no diagnóstico de un fallo del producto. Siguiente prueba dirigida: en un simulador recién iniciado, verificar instalación y activación de WM-Aless desde Ajustes, guardar captura en cada transición del selector y confirmar un control visible y una pulsación antes de lanzar los casos funcionales por separado. Sin repetir la suite larga sin ese control positivo.

## 2026-12-10 · sonda aislada de activación

- Comparados `8f01c06` y `b8109d5`: el [run base iPhone SE 3, iOS 26.2](https://github.com/Aless-sz/WM/actions/runs/48420316466/job/148719472819) también falló en el selector (01 y 10), aunque el proceso arrancó y la siguiente prueba sí escribió. Un tap semántico de una opción identificada como WM-Aless se redirigió a «BackButton». El [último run iPhone 14 Pro, iOS 26.2](https://github.com/Aless-sz/WM/actions/runs/48438177874/job/148782447674) fue cancelado antes de guardar el diagnóstico posterior. No hay prueba de una caída de la extensión ni comparación dinámica equivalente.
- Sin cambios en identidad, plist de la extensión, enlace Rust ni negociación principal de altura. El render inicial sí ganó decoraciones de barra y etiquetas/constraints; medir antes de atribuir causalidad. La carga del catálogo de emojis se difiere hasta abrir el panel.
- La sonda test00 se ejecuta sola y exige un iPhone 14 Pro recién creado: registro en Ajustes, selección visible, inserción ficticia de ñ y segunda inserción tras relanzar el contenedor. Captura hitos sintéticos de forma cifrada y comparte progreso del proceso en vivo (inicio/render/layout/aparición, PID/RSS muestreados y eventos de sistema); no registra texto. Acota el tap del menú a su punto visible, evitando la navegación de la app. La suite normal excluye la sonda.
- Validación previa a CI: sintaxis Bash y tres fixtures Python (reutilización normal, creación nueva y fallo explícito sin fallback). No hay Xcode en el entorno Linux. CI inicialmente pendiente; no se añaden funciones ni se cambia la lógica de escritura.

## 2026-12-10 · resultado de la primera sonda limpia

- [`cf1d721`, iPhone 14 Pro recién creado / iOS 26.2](https://github.com/Aless-sz/WM/actions/runs/48448178222/job/148817234628): compiló la extensión; política Swift 150/150. Ajustes registró WM-Aless sin Full Access. `test00` falló antes de escribir y relanzar. No se observó PID, muestra RSS, render, geometría ni cierre de la extensión; se registró descubrimiento de PlugInKit, no ejecución. La jerarquía final muestra teclado Apple y un botón «Next keyboard», valor «WM-Aless», bajo una vista hermana de `Keyboard` en la ventana de entrada. Las búsquedas confinadas a `keyboard.buttons/keys` lo omitieron al volver a letras desde el emoji de Apple.
- `1eb4a4c`: cambio únicamente de XCTest para buscar también el globo exacto en la ventana del host, limitado a la zona inferior visible. La captura de fallo se adjunta antes de que XCTest interrumpa el caso. Se repite solo la sonda limpia para comprobar la hipótesis; la extensión y Android quedan intactos.

## 2026-12-10 · selector corregido y arranque de la extensión observado

- [Sonda `1eb4a4c`, iPhone 14 Pro limpio](https://github.com/Aless-sz/WM/actions/runs/48454164675/job/148837715980): el globo de la ventana de entrada y el menú explícito encontraron WM-Aless. Su único PID observado 24254 ejecutó `viewDidLoad`, render inicial, primer layout no nulo (vista raíz transitoria de 393 × 852 pt, no altura final del teclado) y `viewDidAppear` tras elegirlo. El muestreo de RSS del simulador marcó hasta 154.512 KiB (≈151 MiB), no un pico medido ni consumo de un iPhone real. No se observó crash/jetsam de la extensión; el PID seguía muestreándose después del timeout del test.
- XCTest excedió su tope de 180 s antes de completar el selector; no verificó el control visible, la inserción de ñ ni la segunda apertura. Sin nuevas capturas utilizables de la extensión. Política 150/150.
- `cdc98f3` amplía exclusivamente el caso de diagnóstico a 720 s para cubrir el registro lento en Ajustes y las dos inserciones. Mantiene el resto de la suite en 180 s, sin tocar el producto ni Android.

## 2026-12-10 · comparación controlada A/B de activación

- [Sonda `cdc98f3` con margen ampliado](https://github.com/Aless-sz/WM/actions/runs/48462095324/job/148864728788): compiló los objetivos; el job canceló durante el paso de simulador, sin lanzar el caso de forma verificable. No equivale al timeout de 180 s del caso anterior ni diagnostica una caída de la extensión.
- [Workflow aislado `03f4eb3`](https://github.com/Aless-sz/WM/commit/03f4eb3c285e93ce1f08705c539cac045e011e23): línea base `8f01c06` y actual `c13b5f1`, cada una en iPhone SE (3.ª generación) e iPhone 14 Pro recién creados; mismo runtime iOS 26.2, Xcode 16.4 (16F6), runner Intel estándar, misma prueba XCTest y mismo instrumentado de proceso y geometría. La compilación de pruebas termina antes de arrancar el simulador. Se registran etapas de Ajustes/selector/teclado y escritura de ñ con capturas cifradas. Una sonda por combinación, sin suite completa ni cambios del producto o ramas Android.
- Validación previa: YAML, Bash y sintaxis de los fragmentos Python. La ejecución y la comparación de imágenes siguen pendientes de los cuatro jobs.

## Comparación controlada completada — 2026-12-10

[Cuatro simuladores nuevos](https://github.com/Aless-sz/WM/actions/runs/48471983141), iOS 26.2 / Xcode 16.4 (16F6), mismo hash SHA-256 de la prueba en los cuatro jobs. Todos registraron WM-Aless sin Full Access.

| Versión / dispositivo | Proceso y mayor muestra RSS | Resultado |
| --- | --- | --- |
| Actual, SE 3 | PID 27979; 158.596 KiB; layout final 375 × 270 pt | Aprobó: ñ, reapertura, segunda ñ. Capturas revisadas. |
| Base, SE 3 | Sin PID observado | Falló en selector, sin escritura. |
| Actual, 14 Pro | PID 22773; 143.460 KiB; solo layout transitorio 393 × 852 pt | Captura de fallo sin teclado ni cursor en el campo. No escribió. |
| Base, 14 Pro | PID 19607; 155.796 KiB; layout final 393 × 270 pt | Teclado visible y valor exacto ñ en una lectura posterior. Falso negativo de XCTest por timeout; no llegó a reapertura. |

No se observó un crash en las muestras/registro; RSS del simulador, no pico ni consumo de un iPhone físico. La captura actual del 14 Pro indica falta de foco durante ese intento, no un teclado dibujado fuera de pantalla. No se atribuye a regresión del producto con una muestra por celda.

- `c3b75cd`: solo XCTest. Si la espera expira, la comprobación acepta solo una lectura fresca e idéntica de un campo existente. La detección acepta un control propio del teclado o su tecla «a» dentro del viewport; la escritura exige siempre las pulsaciones y el valor exacto. Se permite un reenfoque separado después de elegir WM-Aless si el sistema ocultó el teclado y aún no aparece un control. Se imprimen marcos del host y controles si falla.
- [Retest dirigido en 14 Pro limpio](https://github.com/Aless-sz/WM/actions/runs/48475831686), no suite completa.

## 2026-12-10 · retest 14 Pro aprobado

- [`c3b75cd`, iPhone 14 Pro nuevo, iOS 26.2](https://github.com/Aless-sz/WM/actions/runs/48475831686/job/148911036774): activación, primera ñ, relanzamiento del contenedor y segunda ñ aprobadas. El reenfoque separado se ejecutó después de intentar seleccionar WM-Aless. La primera inserción activó la corrección de falso negativo: una lectura fresca confirmó exactamente ñ tras el deadline. Segunda inserción confirmada de forma independiente tras reabrir.
- PID observado 38082, render y `viewDidAppear` antes y después de reabrir, sin cierre inesperado documentado. Mayor muestra RSS: 162.436 KiB (≈159 MiB; no pico ni iPhone real). El log de 393 × 852 pt es la vista raíz transitoria, no altura final. Se generaron capturas de las transiciones, primera escritura y reapertura. No se lanzó la suite completa.

## 2026-12-10 · cuatro pruebas funcionales dirigidas

- [Idioma y emoji](https://github.com/Aless-sz/WM/actions/runs/48482020643/job/148931673032): **2/2** en iPhone 14 Pro, iOS 26.2. Teclado inglés escribió `hello`. Al buscar `cat`, el campo anfitrión siguió vacío y solo tocar el resultado insertó 🐈. Capturas reales revisadas.
- [Escritura y privacidad](https://github.com/Aless-sz/WM/actions/runs/48482020643/job/148931672372): 03 y 10 se bloquearon en el mismo prerrequisito de Ajustes, no en corrección o campos seguros. XCTest pulsó la fila «Corregir al pulsar espacio» en (196,5; 783,0) y no verificó el cambio de estado. Ese Y queda junto a la zona de controles del sistema en 14 Pro. El test anterior recortaba contra la app entera, no contra la región de desplazamiento de Ajustes.
- `2167b13`: identificador de accesibilidad para esa región y gesto/punto calculado en la intersección visible de la fila y el scroll. Una lectura fresca sigue exigiendo el texto exacto; si no cambia, registra ambos estados, marco y resultado. Se repiten 03 y 10 solamente, sin alterar lógica de autocorrección ni privacidad.

## 2026-12-10 · retest de escritura y privacidad

- [`2167b13`, iPhone 14 Pro / iOS 26.2](https://github.com/Aless-sz/WM/actions/runs/48489472298/job/148956524258): las dos pruebas superaron el prerrequisito de Ajustes con hit de autocorrección en (196,5; 750,5), dentro del área del scroll. [Política Swift](https://github.com/Aless-sz/WM/actions/runs/48489472303/job/148956524578): **150/150**; simulador completo omitido.
- **03 autocorrección:** con sugerencias desactivadas, el teclado escribió y conservó `gracais ` al pulsar espacio, no `gracias `. Este fallo ya no es el selector ni un falso negativo de valor. Falta identificar si el documento no ofreció contexto derecho conocido o si el motor no devolvió un único candidato válido. No se relajó ninguna comprobación de privacidad.
- **10 privacidad:** completó el gesto de ocultar. Al entrar al campo URL, iOS lo marcó enfocado pero XCTest vio el teclado del sistema fuera de la pantalla (y=924 en viewport de 852 pt). No reactivó WM-Aless, por lo que no llegó a probar supresión en URL/correo ni campo seguro. No hubo capturas de resultado.
- Se detienen repeticiones sin diagnóstico. Siguiente verificación: comprobar esa consulta exacta en el corpus empaquetado y medir solo la razón de exclusión de la corrección, sin registrar texto; dividir la prueba de contraseña del recorrido URL/correo y comprobar reactivación de esos campos independientemente.

## 2026-12-10 · iconos circulares, diagnóstico de corrección y pruebas separadas

- Los SVG Material sí están empaquetados y aparecen en la barra no circular. Los círculos de la barra normal eran vistas opacas dentro de UIButton, que controla su propia jerarquía. Ahora el círculo y el botón transparente son hermanos en un contenedor, con el botón sobre el círculo. Se conservan área táctil, accesibilidad, recursos, formas y colores configurados.
- Sonda Debug de autocorrección: registra únicamente la disponibilidad del contexto derecho (vacío, no vacío, no disponible) y si el motor devolvió cero, uno o varios candidatos y el filtro autorizó la corrección. No registra texto, longitud, selección, candidatos ni añade lecturas. La política para contexto desconocido, selección y campos especializados queda intacta.
- Casos distintos para gesto, URL, correo y contraseña. Contraseña exige teclado del sistema, ausencia de WM-Aless y un valor simulado enmascarado. El selector reconoce «teclado del sistema» fuera del área visible como motivo de reenfoque.
- Prueba AMOLED «Todo negro»: selecciona la galería real, activa fila numérica, confirma una tecla y el carácter secundario accesible, revisa controles de barra y pide capturas de letras y símbolos. Corre solo en el iPhone 14 Pro de CI junto con los dos grupos pertinentes, sin suite completa.

- Diagnóstico Rust local con el corpus AOSP original empaquetado (50.000 palabras; integridad verificada por el empaquetador): en modo solo correcciones, `gracais` devolvió exclusivamente `gracias`; `graicas` devolvió `gracias` y `gráficas`; `gracis`, tres candidatos. La comprobación exacta pasó. Falta constatar qué estado entrega UIKit en la pulsación real. [CI focalizado](https://github.com/Aless-sz/WM/actions/runs/48550295753) para diagnóstico, campos separados y evidencia AMOLED.

## 2026-12-10 · causa de autocorrección confirmada en simulador

- [Caso 03](https://github.com/Aless-sz/WM/actions/runs/48550295753/job/149165180116): iOS entregó contexto derecho no disponible al pulsar espacio. El filtro conservador dejó `gracais ` sin invocar el diccionario. Rust local sí tiene una corrección única, por lo que los resultados distinguen la guardia del producto del motor. No se cambia el tratamiento de `nil` ni se vuelve a correr 03 sin una forma segura de confirmar el final.
- [Casos 15/16/17](https://github.com/Aless-sz/WM/actions/runs/48550295753/job/149165180440): el URL no logró seleccionar WM-Aless; correo y contraseña se bloquearon al intentar llevar su campo a la zona visible. No acreditan ni refutan la protección de esos campos. Se prueban por separado sin el teclado anterior cubriendo el campo.
- [Caso 18](https://github.com/Aless-sz/WM/actions/runs/48550295753/job/149165179708): activó fila numérica, pero el waiter advirtió timeout aun reportando marco visible para Ajustes (264,502,60,40). Se permite continuar únicamente con nueva comprobación de marco. Sin fotografías AMOLED todavía. Política 150/150.

## 2026-12-10 · cierre del retest AMOLED y campos privados

- [AMOLED](https://github.com/Aless-sz/WM/actions/runs/48560544766/job/149201383013): el proceso de la extensión arrancó y la prueba llegó a buscar la tarjeta «Todo negro». XCTest perdió el elemento de accesibilidad de la galería durante el desplazamiento; no se verificó selección del tema ni se exportaron fotos de letras o símbolos. No hay confirmación visual de la barra corregida.
- [URL, correo y contraseña](https://github.com/Aless-sz/WM/actions/runs/48560544766/job/149201383803): el runner de XCTest agotó la espera de la notificación de accesibilidad durante su inicialización. Ejecutó cero casos; no es un fallo de las protecciones del teclado.
- [Política Swift](https://github.com/Aless-sz/WM/actions/runs/48560544531/job/149201383064): 150/150. Suite de simulador completa no lanzada. Siguiente verificación útil: navegar la colección de temas por su propio viewport y probar los tres campos en un simulador interactivo o un runner que complete su arranque AX.

## 2026-12-10 · galería dirigida y diseño de composición

- La galería tiene un identificador de accesibilidad propio; la búsqueda de «Todo negro» desplaza solamente su área visible y verifica intersección de la tarjeta antes del toque. Se confirma el tema al volver a Ajustes. La prueba captura también la barra clara antes del cambio, como evidencia independiente si falla la selección AMOLED.
- El grupo de campos permite un solo reinicio del simulador si XCTest registra exactamente «Timed out waiting for AX loaded notification» y no empezó ningún caso. No se reintenta ningún fallo funcional. Se conservan tres casos separados.
- Composición estudiada, no habilitada: estado opt-in de memoria (máximo 32 grafemas), con generación, identificador de documento e idioma. Solo registra las letras que emite el teclado y nunca lee contexto al pulsar una letra. Se invalida ante otros cambios de texto, selección, cursor, documento, idioma, campo o ciclo de vida; no persiste ni se transfiere. El estado sombra no demuestra el final ni que todavía se posea el prefijo. Una corrección destructiva exige la misma sesión, sin selección, prefijo exacto, término completo, contexto derecho vacío conocido y candidato transpuesto único. `nil` sigue bloqueando la corrección automática.
- Vía posterior para `nil`: prototipo independiente de precomposición, con vista previa local y confirmación explícita, que inserte una palabra una sola vez sin borrar contenido del anfitrión. No se implementa como predeterminado: hay que validar accesibilidad, deshacer, movimientos de cursor y pérdida de foco sin enviar composición a otro campo. Evitar `setMarkedText` como atajo para eludir privacidad: no hay comprobación de rango marcado por el proxy suficiente para garantizar propiedad.

Referencias: [interacción y notificaciones del teclado en UIKit](https://developer.apple.com/documentation/uikit/handling-text-interactions-in-custom-keyboards) y [UITextDocumentProxy](https://developer.apple.com/documentation/uikit/uitextdocumentproxy).

### 10 de diciembre · Resultado del reintento dirigido de AMOLED y campos

- [Política Swift](https://github.com/Aless-sz/WM/actions/runs/48571704308/job/149241182961): **150/150** al probar `639a4a8`. No se ejecutó la suite completa de interfaz.
- [AMOLED, iPhone 14 Pro/iOS 26.2](https://github.com/Aless-sz/WM/actions/runs/48571704370/job/149241183227): proceso de la extensión iniciado, primer render y layout registrados. El caso 18 agotó el tiempo en la consulta general de XCTest al menú del globo (línea 775), antes de llegar al tema y a la captura clara. No volvió a fallar en la búsqueda de `allBlack`: no llegó a ella. Sin imágenes verificables de este intento.
- [Campos, iPhone 14 Pro/iOS 26.2](https://github.com/Aless-sz/WM/actions/runs/48571704370/job/149241184090): se iniciaron los tres casos, de modo que no se activó el reinicio reservado al fallo de arranque AX. URL agotó el tiempo; correo perdió un elemento remoto de accesibilidad (línea 622); contraseña no confirmó el teclado del sistema (línea 386). Ninguno valida la función ni demuestra un fallo de privacidad. No hay artefactos descargables ni capturas etiquetadas en los logs.
- Siguiente sonda: aislar activación y captura de la galería y de los otros campos. Guardar la primera imagen al confirmar la extensión visible, antes de cambiar ajustes. Usar el iPhone SE de 3.ª generación como control gratuito si sigue fallando el 14 Pro. Para contraseña, enfocar directamente el campo y verificar teclas visibles del sistema y entrada enmascarada; para URL/correo, aislar la política de tipo de campo de la autocorrección desactivada por la app anfitriona. No repetir el grupo sin un cambio dirigido. La composición transitoria sigue como diseño; si el contexto derecho es `nil`, se conserva la escritura literal.

### Prueba mínima de teclado sin ajustes

La matriz `[wm-minimal]` ejecuta solo `test19MinimalKeyboardEvidence` en simuladores limpios de iPhone 14 Pro y iPhone SE (3.ª generación). Registra el teclado con los controles públicos del sistema, usa el globo con pulsaciones directas y no abre el menú por pulsación larga ni la galería. No toca los ajustes de WM-Aless. Captura la pantalla completa inmediatamente después de pulsar `ñ`; solo exporta la imagen `MINIMALTYPED` si el campo ficticio contiene exactamente esa letra. El resultado queda pendiente del CI; las pruebas de AMOLED y de campos son independientes.

### 10 de diciembre · Cancelación de infraestructura y reintento con un solo runner

El [run 48585062992](https://github.com/Aless-sz/WM/actions/runs/48585062992) terminó en 15 min 2 s. GitHub anotó que ninguno de los dos trabajos pudo ser adquirido por un runner hospedado y reportó un error interno (`de74ada4-d3e3-4a94-99ea-f0341aa69971`). No arrancó XCTest; no hay capturas nuevas. No hay grupo `concurrency` que cancele este flujo ni evidencia de cuota agotada. El límite publicado de macOS estándar en GitHub Free es de cinco en paralelo; el estado global de Actions figuraba operativo al verificar, lo que no certifica disponibilidad de la cola Intel. La nueva prueba consume un solo runner estándar y prioriza el SE 3 como control, sin repetir ambos jobs en paralelo.

La sonda AMOLED independiente exige `DEBUG`, destino simulador y el flag de compilación `WM_UI_FIXTURE_AMOLED`. Si el flag se introduce accidentalmente en Release o dispositivo, la compilación falla. El preset y la fila se aplican solo al render: no se escriben preferencias, no se modifica Info.plist, no se cambia Full Access. El flujo comprueba el diagnóstico de compilación para ambos intentos prohibidos antes de ejecutar pruebas. Validación dinámica y capturas pendientes; no se afirma que se probó una compilación Release o un iPhone físico.

### 10 de diciembre · Resultado del control individual

El [control único SE 3](https://github.com/Aless-sz/WM/actions/runs/48597270952) del commit `6a2c314` también se canceló a los 15 min 2 s, sin que un runner hospedado tomara el trabajo (error interno `e6e185de-1af8-4266-bb34-a25b4bf2f548`). Reducir la concurrencia a uno no resolvió la asignación en este intento. No hubo compilación macOS, ejecución de XCTest ni capturas. La [política Swift](https://github.com/Aless-sz/WM/actions/runs/48597270886/job/149333282571) en Linux aprobó 150/150, pero no ejecuta el control Release/dispositivo. Se detienen reintentos equivalentes. Retomar la captura mínima cuando exista un runner macOS estándar disponible y realizar AMOLED por separado; no usar un runner pagado. Las pruebas de contraseña, URL y correo siguen pendientes.

### 10 de diciembre · Tramo Linux sin cambiar de infraestructura

- Port local: `%` en el hueco del teclado de calculadora, con los porcentajes contextuales del [original](https://github.com/wasi-master/wmkeyboard/wiki/Utility-tools); calcula con Decimal y no accede al documento. La inserción sigue siendo explícita. Cinco regresiones nuevas.
- Búsqueda de emojis: retiene como máximo 48 candidatos intermedios en lugar de hasta 240, con el mismo rango y orden estable. Cobertura nueva con 1.923 entradas sintéticas; no implica una reducción medida de RSS en iOS.
- Auditoría: el control reproducible de Linux comprueba manifiestos, configuración de entitlements y puntos de entrada sensibles conocidos. Pasó en el árbol base y detectó dos regresiones sintéticas inyectadas en una copia temporal. No mide tráfico ni entitlements firmados. Se mantiene el veto a reemplazar texto si el contexto derecho es desconocido.
- La [matriz](FEATURE_MATRIX.md) resume evidencias vigentes separadas del historial. [Alternativas macOS](MACOS_RUNNER_OPTIONS.md) estudiadas sin cambio de infraestructura. El commit activa solo la política Linux existente; permanecen pendientes la captura actual, AMOLED y los tres casos de campos aislados.

[CI Linux 48669957631](https://github.com/Aless-sz/WM/actions/runs/48669957631/job/149593057587): **156/156 Swift**, más control estático de permisos. Simulador omitido. Las tres ramas Android se verificaron intactas en `8fec6306`; no se ejecutaron pruebas de iOS ni se cambió el runner macOS.

### 10 de diciembre · Personalización y herramientas privadas desde Linux

- Altura de teclado independiente en vista vertical compacta, siguiendo la idea de ajustes por pantalla de Android WM. Predeterminado: seguir el ajuste general. Sin esta selección no cambia la geometría existente; rotación, control visual y persistencia UIKit pendientes.
- Primera etapa del diccionario personal y atajos: pantalla exclusiva de la app, desactivada inicialmente, entradas y guardado manuales, 64 entradas y 64 KiB, previa exacta y opción de revocar y borrar. El archivo privado usa la protección de archivos de iOS y se marca para exclusión de respaldos. No se comparte con la extensión, no aprende ni expande texto en otras apps.
- Motor: la autocorrección Rust convierte a UTF-16 en un búfer de pila acotado (128 bytes) y materializa en UTF-8 solo los candidatos que devuelve. Elimina asignaciones temporales del puente, no modifica el ranking, evita retener texto entre consultas y no reduce por sí solo el tamaño del diccionario o workspace. Prueba de paridad con 54 comparaciones contra la ruta previa.
- IA: contratos simulados separados para local y online, disponibles solo en pruebas Linux Debug con bandera explícita; compilación negativa fuera de Debug. Ambas rutas siguen no disponibles en iOS, sin proveedor, red, acceso al texto, modelo ni descarga.
- [Plan Apple Silicon](MACOS_RUNNER_OPTIONS.md), sin cambiar de runner. Pendientes la comparación visual AMOLED y las pruebas iOS aisladas de contraseña, URL y correo. Sin cambios al manejo conservador del contexto desconocido.

[CI Swift Linux](https://github.com/Aless-sz/WM/actions/runs/48674160558/job/149607675090): **173/173**; comprobaciones estáticas de permisos y rechazo deliberado de dobles de IA fuera de Debug. Simulador omitido. Las tres ramas Android permanecen en `8fec6306`.

[CI Rust/C/Swift del puente](https://github.com/Aless-sz/WM/actions/runs/48674160555/job/149607674656): **9/9** con fixtures básicos y **11/11** con diccionarios, incluido el caso de 54 comparaciones byte a byte con la ruta anterior. Pasaron el ABI C y las llamadas Swift al motor con corpus y glide sintético. Son pruebas Linux: no miden memoria ni latencia en un iPhone.

### 11 de diciembre · Transferencia visual, pulsación larga y glide desde Linux

- Importar/exportar apariencia de la **app contenedora**: tema (incluido AMOLED), contraste y escala de grises. JSON versionado de hasta 2 KiB, campos autorizados y tipos comprobados; el archivo se elige en Archivos, se previsualiza y no se aplica hasta confirmación. Se rechazan documentos detectados como ubicuos; para uso local elegir «En mi iPhone». No se exportan ajustes ni colores RGB de la extensión, diccionario, atajos, credenciales o texto escrito. Selector del sistema y aplicación visual pendientes en iOS.
- Duración de alternativos: 200/300/450/600 ms, con 300 ms existente por defecto. Elección local acotada, fallback en preferencias inválidas y sin afectar la ruta de accesibilidad. Gestos reales pendientes.
- Glide: quita una asignación temporal del trayecto (128 muestras: 2 KiB de pila en ARM64/x64) y el vector intermedio de salida, conserva límites, resultado y política. Añade 30 comparaciones contra la ruta anterior; esto no es una medida de RSS.
- [IA Android y contrato iOS](AI_ROADMAP.md): inventario fijado de adaptadores y motores, sin conectarlos. [Aislamiento de diccionario y atajos](PERSONAL_LEXICON_SHARING.md): el contenedor privado de la app no se lee desde el teclado; no se añade App Group, Full Access, portapapeles ni canal de transferencia.
- El piloto Apple Silicon queda como plan ya preparado, sin ejecutarlo ni cambiar el runner. Tampoco se relanzaron AMOLED ni los tres casos de campos privados.

[Linux Swift: 179/179](https://github.com/Aless-sz/WM/actions/runs/48744202392/job/149843632406) y control estático de permisos. [Rust: 12/12 con diccionarios](https://github.com/Aless-sz/WM/actions/runs/48744202414/job/149843632759), con el caso de 30 comparaciones exactas de glide y los puentes C/Swift aprobados. Simulador omitido; siguen pendientes los selectores de archivo, la pulsación real, AMOLED y los campos privados. Ramas Android intactas en `8fec6306`.

### 11 de diciembre · Aislamiento local y paridad desde Linux

- `76bbc29`: JSON de apariencia de la app ahora se valida como objeto plano UTF-8 de cuatro claves únicas (incluidas claves duplicadas escapadas), tipos exactos y versión entera canónica. Lector acotado a 2.049 bytes para verificar el límite de 2 KiB y sin conservar URLs. La vista aclara que un ítem no ubicuo no prueba almacenamiento exclusivamente local. [Swift 6.4.3 Linux: 185/185, 0 fallos](https://github.com/Aless-sz/WM/actions/runs/48880091097/job/150319043074), seis regresiones nuevas; no ejecutó el selector de iOS.
- Segundo tramo: entradas del teclado en su sandbox, independientes de las de la app. Aceptación explícita, editor por botones internos, 64 entradas/64 KiB, listado de ocho por página; confirmación para borrar y revocar. La vista previa y la inserción son acciones separadas, sin aprendizaje, reemplazo, lecturas de contexto, App Groups ni Full Access. Se requiere el mismo documento, no se inserta con selección informada ni cuando iOS indica campo privado/especial, y se invalida ante cambios de host. El conjunto de caracteres de edición es deliberadamente acotado; el flujo UIKit todavía no está verificado.
- Personalización: 21 colores opacos por rol del editor RGB original (15 base y 6 neutros), con vista previa y selección accesible. Valores y orden cotejados contra el pin Android; no hay comparación visual nueva.
- Motor: completa con el mismo recorrido del trie pero serializa directamente en UTF-8 y reutiliza una clave UTF-16 de pila (128 bytes) para completar y comprobar palabras conocidas. 45 comparaciones byte a byte del ABI, incluidos empates, Unicode y límites. No cambia glide en este tramo ni mide latencia/RSS en iOS.
- Investigación: [transferencia visual aislada](ISOLATED_VISUAL_TRANSFER.md), [precomposición no destructiva](TRANSIENT_PRECOMPOSITION.md) y [IA original](AI_ROADMAP.md). Son decisiones y pruebas futuras, no funciones activadas. `nil` no se interpreta como final ni se autorizan borrados.
- Pendiente en iOS: escritura real, selector, edición/uso de entradas personales y comparación 14 Pro. Se conservan independientes las sondas AMOLED, autocorrección y contraseña/URL/correo; se deja Apple Silicon sin ejecutar. No se cambia runner, red, permisos ni modelos.

En `e12a5ef`, [Swift 6.4.3 · 190/190](https://github.com/Aless-sz/WM/actions/runs/48880411216/job/150320151671) en Ubuntu, incluidas cinco verificaciones nuevas de paleta y diccionarios aislados; también pasó el control estático de permisos. [Rust 1.100.1 · 11/11 con fixtures básicos, 13/13 con diccionarios](https://github.com/Aless-sz/WM/actions/runs/48880411178/job/150320151970), sin fallos; pasaron C y Swift, integración de los diccionarios originales y glide sintético. Simulador omitido. `git ls-remote --heads` verificó Main-WM, WM-Aless y WM-Testing intactas en `8fec6306` después de los cambios. No se probó la UI en iOS, la exclusión real de copia de seguridad ni memoria/latencia en A16.

### 12 de diciembre · Primer checkpoint desde Linux

- `ea690d4`: glide prepara la geometría en 536 bytes de pila; conserva el orden y la tolerancia de alias, límites de muestras/teclas y rechaza geometría inválida antes de crear el mapa propio del decodificador. Siete casos de geometría contra la ruta anterior (cuatro comparaciones exactas, tres rechazos) y 30 comparaciones de la salida con geometría/trayecto previos. No es una medida de latencia ni RSS en iOS. [Rust 1.100.1 Linux: 12/12 con fixtures y 14/14 con diccionarios, C/Swift y glide sintético aprobados](https://github.com/Aless-sz/WM/actions/runs/48949498805/job/150553077301).
- [Fixture de precomposición](TRANSIENT_PRECOMPOSITION.md) independiente: [48/48 en Linux](https://github.com/Aless-sz/WM/actions/runs/48949498830/job/150553077299), además de 190/190 de política y dos compilaciones negativas (sin Debug y sin bandera explícita). Ninguna integración con la extensión ni cambios en la autocorrección de producción.

- Segundo tramo: token de acción por render/documento; se invalida en cambios de texto y selección antes de redibujar, derrota pulsaciones viejas y protege la vista previa al ocultar/cambiar el teclado. Conserva la única inserción explícita, sin inspección del contexto ni borrado. Seis sondas UIKit independientes en `WMKeyboardExtensionTests` (consentimiento/edición, persistencia/inserción, revocación/borrado, foco, documento y atajo). Solo usan almacenes de simulador limpios y datos ficticios. Preparadas, no ejecutadas.
- [Código visual v1](ISOLATED_VISUAL_TRANSFER.md) puro: 40 caracteres canónicos; 11 familias, seis roles RGB y cinco radios acotados; CRC para errores de copia, sin autenticación. Sin panel ni escrituras. [Registro visual](VISUAL_PARITY.md): pivote de apertura acotado como el original; se documentan brechas de rueda, alfa y chips/popup AMOLED. Faltan comparaciones reales del 14 Pro.
- [IA original](AI_ROADMAP.md): preflight de memoria y límites antes de una futura carga, sin truncamiento/reintento silencioso; una única respuesta remota acotada y verificable si se autoriza más adelante. No se habilitó red, modelos, proveedores, Full Access o App Groups. Apple Silicon no ejecutado, sin cambios de runner.

[Swift 6.4.3 Linux en `427114d`: **201/201** y fixture aislado **48/48**, sin fallos](https://github.com/Aless-sz/WM/actions/runs/48949663464/job/150553605957). Pasó el control estático de permisos, el parseo de fuentes UIKit/XCTest y las dos compilaciones negativas. El simulador quedó omitido: no hay nuevas capturas, compilación UIKit ni prueba de memoria de iPhone. Confirmadas las ramas Main-WM, WM-Aless y WM-Testing en `8fec6306` después de publicar el código. Próximo orden: sonda mínima, diccionario aislado, captura AMOLED del 14 Pro y casos separados de autocorrección/campos privados cuando haya un entorno macOS autorizado.

### 12 de diciembre · Superficies AMOLED, máscara y política de selección

- Pitch black y All black: colores Android diferenciados para sugerencias `#15171B` y alternativos `#24262C`; no se altera el código visual v1. Apertura de panel con máscara nueva que no conserva contenido saliente y respeta Reducir movimiento. [Detalles y brechas](VISUAL_PARITY.md).
- La inserción de entradas personales falla de forma segura si UIKit no confirma una selección vacía; no lee contexto para aclararla. Prueba preparada de cancelación explícita. Algunos hosts pueden bloquear inserción normal si informan `nil`; no se modifica el resto del diccionario.
- Se documentaron el [alcance de layouts](LAYOUT_EDITOR_SCOPE.md) y [límites del bucle de herramientas IA](AI_ROADMAP.md); no se activa carga/inferencia, red o proveedores. La precomposición sigue siendo aislada; su testigo sintético no prueba una capacidad de UIKit. No se cambia ni se ejecuta Apple Silicon.
- Editor cromático: rueda HSV, brillo, hex local con 3/6/8 dígitos (AARRGGBB para ocho) y muestra de alfa sobre ajedrez. La transparencia se previsualiza, pero no se guarda ni se aplana: solo se aplica un valor opaco para conservar v1. UIKit y los contrastes en el 14 Pro quedan pendientes.
- Rust: geometría de proximidad de teclas ES/EN/FR inmutable e iniciada al primer uso; no se conservan texto ni candidatos. El benchmark opcional compara, en el mismo binario y con orden alternado, reconstrucción contra reutilización. Véase `ios/Engine/README.md`; latencia end-to-end y consumo del iPhone no medidos.

- Flujo v1 en **Ajustes → Editor de tema → Códigos visuales**: generación, entrada manual acotada, vista previa, confirmación y restauración separada. Activo y anterior se reemplazan juntos en un solo archivo de hasta 4 KiB del sandbox de la extensión. Sin dependencia de la app, portapapeles o datos anfitriones. La protección de iOS y la sonda UIKit 28 están pendientes; la sonda comprueba generación/entrada inválida sin ensayar una importación completa.

[Primer checkpoint `3ceb0d6`: Swift Linux 210/210, precomposición 48/48](https://github.com/Aless-sz/WM/actions/runs/48954043747/job/150567730810). [Rust 1.100.1: 13/13 con fixtures y 15/15 con corpus + puentes C/Swift](https://github.com/Aless-sz/WM/actions/runs/48954043729/job/150567730705); el benchmark manual se omite en CI a propósito y no decide el aprobado. Medición local release Linux x86_64 (AMD EPYC 9V74), 9 muestras alternadas de 4096 consultas calentadas por idioma: mediana sin caché → con caché: ES 23.596 → 20.896 ns, EN 28.005 → 24.569 ns, FR 43.076 → 35.953 ns. Mismo corpus y resultado; es una corrida reproducible del puente, no prueba de latencia, memoria ni arranque en iOS.

[Primera ejecución del panel, `64a4e51`](https://github.com/Aless-sz/WM/actions/runs/48954184697/job/150568189934): 218/220. El fixture de entrada trataba por error `L` como inválida; esa letra sí forma parte del alfabeto v1. Un caso posterior heredó ese carácter del borrador. Se corrigió el fixture sin cambiar el códec ni sus límites. No se repitió la misma ejecución.
