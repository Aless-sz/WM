# WM-iOS: piloto de puente nativo

El crate no modifica Android y reutiliza `native/wm-engine`: normalización Unicode,
autocompletado por frecuencia y el buscador de correcciones sobre el trie. El
contrato C y el module map permiten probar el enlace por separado de UIKit. El
corpus de 11 palabras es un fixture hecho a mano con pesos arbitrarios, no un
diccionario distribuible. No hay contexto entre palabras, aprendizaje, red ni
persistencia. Las correcciones son sugerencias, no reemplazos automáticos.

Desde `ios/Engine`, en Linux:

```sh
cargo test --locked
cargo build --locked
cc -std=c11 -Wall -Wextra -Werror -Iinclude tests/abi.c target/debug/libwm_ios_engine.a -ldl -lpthread -lm -o target/wm-ios-abi
target/wm-ios-abi
```

El lock de este crate fija `serde_json 1.0.157`, corregido según
[RUSTSEC-2026-0650](https://rustsec.org/advisories/RUSTSEC-2026-0650.html).
No es una auditoría completa de dependencias. El motor incluye recursos AVRO y
CJK desde el árbol Android y datos de Khipro/Myanmar bajo su propia ruta; los
checkout reducidos deben preservarlos. No se empaqueta nada en Xcode.

Siguiente etapa: auditar licencias y el contenido/tamaño del binario;
verificar build para `aarch64-apple-ios-sim`, `aarch64-apple-ios` y (si
corresponde) `x86_64-apple-ios`. Luego, probar la llamada Swift a este ABI en
un simulador antes de enlazar a la extensión. En el teclado, requerir opt-in
local y aceptar la sugerencia explícitamente; no leer contexto en campos
especializados ni retener texto al cambiar de campo. No habilitar reemplazo
automático o aprender palabras hasta validar privacidad, exactitud y memoria.

## Puente iOS y diccionario español original

`bash ios/Engine/prepare-es.sh /tmp/es_aosp.wmdict` obtiene el `es_aosp.txt.gz` original de WM Keyboard en la revisión
`801f31a4e314999b586ca6f5162396f65de17bc0`. Verifica SHA-256 antes y después de descomprimir. Conserva
50.000 entradas por rango original y normaliza minúsculas a NFC; descarta
caracteres fuera de la ortografía española y duplicados. Son datos de AOSP
LatinIME en español general, bajo Apache-2.0 ([aviso](AOSP-NOTICE.txt)).
Las frecuencias se conservan como rangos AOSP: predecir por prefijo no equivale
a predecir la siguiente palabra, ni el cálculo de errores es idéntico a Android.

En un Mac con Xcode, XcodeGen, cargo y rustup, desde la raíz:

```sh
bash ios/Engine/build-apple.sh simulator
cd ios
xcodegen generate
xcodebuild -project WMAless.xcodeproj -scheme WMAless -configuration Debug \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO ARCHS="$(uname -m)" build
```

La ruta de build para dispositivo usa `build-apple.sh device` y `ARCHS=arm64`;
no hay verificación de dispositivo ni firma. Limpiar `ios/Engine/Build` antes
de cambiar de destino si no se va a regenerar el archivo. La carpeta es
generada y no se versiona. Sin archivo local, Xcode compila sin las sugerencias.
La extensión no descarga ni acepta paquetes externos. No se incluyen el
corpus OpenSubtitles, Wiktionary ni n-gramas. Al enlazar para iOS, revisar
atribuciones transitivas y huella de memoria antes de distribuir.

## Medición repetible de corrección (Linux, opcional)

La corrección por proximidad reutiliza como máximo tres mapas inmutables
(de las filas fijas de cada idioma), inicializados al primer error que
requiera búsqueda difusa. Cada consulta conserva por separado su texto,
candidatos y espacio de trabajo; no se cachea ninguno de ellos. El costo de
mantener la geometría en memoria es independiente del documento y su texto.

Desde `ios/Engine`, para comparar la reconstrucción anterior con la caché:

```sh
rustc --version
cargo test --release --locked --lib tests::correction_proximity_benchmark -- \
  --ignored --exact --test-threads=1 --nocapture
```

Para repetirlo con diccionarios originales, preparar primero los tres archivos
con `bash prepare-es.sh`, `bash prepare-extra.sh en` y `bash prepare-extra.sh fr`
indicando sus archivos de salida; exportar sus rutas absolutas como
`WM_IOS_ES_DICT`, `WM_IOS_EN_DICT` y `WM_IOS_FR_DICT`. Sin ellos el informe marca
`corpus=demo`; no comparar ese resultado con `corpus=production`. Debe usarse la
misma toolchain y máquina al comparar mediciones.

Las dos variantes se ejecutan en el mismo binario, verifican paridad de salida
antes de medir (lo que también las calienta), y alternan su orden de ejecución
durante nueve bloques de 4096 consultas por idioma. El resultado informa
mínimo/mediana/máximo en nanosegundos por consulta: son tiempos de todo el camino
Rust de corrección, no solo de la tabla, y no incluyen la primera carga,
Swift/ABI, latencia de pulsación ni consumo de memoria en iOS. No se fija
un umbral de rendimiento en CI.

### Lower-case ASCII token path

For ES/EN/FR, 1–32 ASCII letters `a…z` are already lowercase and NFC.
The bridge borrows that short token during the call instead of allocating a
normalized key. It still stack-encodes UTF-16 for the dictionary; all mixed
case/non-ASCII and rejected inputs follow the same previous normalization
and locale validation. No input is retained, mode 0 still owns its result,
and dictionary decoding, ranking and output ABI are unchanged.

Optional same-binary, single-thread release comparison (no CI time threshold):

```sh
cargo test --release --locked --lib tests::ascii_key_query_benchmark -- \
  --exact --ignored --nocapture --test-threads=1
```

Run from `ios/Engine`; provide the checksum-verified `WM_IOS_ES_DICT` output
from `prepare-es.sh` to use the original Spanish corpus rather than the tiny
demo corpus. Warms both routes and alternates measurement order over nine
samples of 32,768 queries each, reporting min/median/max of sample mean
ns/query. This covers refreshed ASCII prefix queries, not cold dict loads,
whole-process RSS, autocorrection/glide timings, or an iPhone.

### First-call and peak RSS probe (Linux host only)

Build with all three checksum-verified original corpora (see preparation
commands above, with their respective `WM_IOS_*_DICT` absolute paths exported).
Then, from `ios/Engine`:

```sh
rustc --version
cargo build --release --locked --lib
cc -O2 -std=c11 -Wall -Wextra -Werror -Iinclude tests/cold_probe.c \
  target/release/libwm_ios_engine.a -ldl -lpthread -lm -o target/wm-cold-probe
python3 tests/cold_probe.py target/wm-cold-probe --runs 21
```

One fresh process per operation (ES/EN/FR prefix, ES correction, ES glide,
and idle without an engine call), with the case order rotated and reversed.
Glide fixtures use 27 Spanish key centers (including ñ) plus the six accent
aliases, with hola, mañana, año, café, pingüino and an uneven/sparsified mañana
trajectory. Results are synthetic, not a sample of user gestures.
The timed first call starts after process setup; no engine warm-up occurs.
Then it measures 63 same-input calls, requires byte-identical nonempty
outputs, and reports the distribution of per-process warm medians. The
driver also checks full output equality across processes. Only synthetic
input is used; the printed summary does not include the candidate contents.

The timing distributions are min/p10/median/p90/max, using monotonic
nanoseconds. The separate first-call/warm high-water marks come from Linux
`/proc/self/status` (`VmHWM`, KiB, total resident process memory including
runtime/ABI/monitoring and touched file-backed pages). Do not interpret an
idle-vs-query difference as exact engine allocation or property of every
launch. This is **process-cold**, not a cold disk, app launch, keyboard
startup or iOS benchmark. OS cache is left alone, machine load/CPU placement
can vary, and the measured samples are not CI pass thresholds. Compare only
on the same machine/toolchain and corpus revision.

#### Glide call-stage breakdown (Linux host only)

With the packed Spanish corpus environment from above, run:

```sh
cargo test --release --locked --lib tests::glide_phase_profile -- \
  --exact --ignored --nocapture --test-threads=1
```

An isolated test measures geometry + path preparation, ranked decode (including
resampling and search), finish/rescore, and encoding separately. The warmed
dictionary is read-only; each measured iteration builds a new decoder as the
production path does. Cases 1–6 are hola, mañana, año, café, pingüino and
uneven mañana. Each case has 21 samples in rotating/reversing order. Output
bytes must exactly equal the normal non-instrumented glide path and the effort
counters must be stable. Counters are states popped, search cells, remaining-cost
cells, and children skipped. Timings are min/p10/median/p90/max and no CI timing
threshold applies. This does not measure per-stage allocations, disk cold
starts, or iOS. The separate process probe reports illustrative process-memory
high-water marks, not per-stage scratch or bytes solely attributable to glide.

#### Detailed glide search, trie and allocation probe (Linux host only)

From the repository root with the checksum-verified Spanish corpus prepared
as above and its absolute `WM_IOS_ES_DICT` path exported:

```sh
python3 ios/Engine/tests/glide_profile_detail.py
```

The script runs two release builds from one disposable source snapshot. It
records the stock decoder before adding hooks strictly to that snapshot;
it never writes to the checkout's shared engine. The stock run still uses
the test allocator wrapper with recording inactive; it is not a timing of
the production binary without any wrapper. Hook anchors must still
match exactly. It checks the entire ordered C ABI output against the stock
decoder for all six prior synthetic fixtures, warms the dictionary before
measurement, and rotates/reverses the fixture order for 21 observations
each. It prints min/p10/median/p90/max, not pass/fail time targets.

Times: the whole C bridge, stroke resampling, cost/dwell/loop/remainder
tables, search, direct trie child enumeration and child frequency-bound
lookups, DP column advance, candidate materialization/emission/floor,
initial candidate collection/sort, and final shape rescoring. The direct
trie measurements do not cover every trie-related instruction. DP, direct
trie operations and materialization are *inside* search, not additive
to it. Per-call search residual subtracts those four disjoint child
measurements and includes heap/frontier work, terminal lookups and
unclassified scoring/control flow, as well as instrumentation overhead.
Each small timer can materially perturb the operation being measured;
compare stock and instrumented whole-call ranges and use the phase
measurements to select follow-up probes, not to claim speedups.

The allocator wrapper samples Rust heap requests made on the same thread by
the warmed C bridge. It counts successful allocation/reallocation
requests, cumulative requested bytes (full new size on reallocation), and
peak incremental live requested bytes above the start of the call (net
growth only on reallocation). Phase totals include nested requests. This
does not measure allocator bookkeeping, stack memory, retained allocator
pages, C allocations, page/Disk cache, RSS, or memory on an iPhone. Use
the process-cold probe separately for Linux VmHWM.

[Example result: 2026-12-13, Debian 13 x86_64, EPYC 9V74, Rust 1.99.1](tests/glide_profile_evidence/2026-12-13-linux-x86_64.txt).
The two builds agreed on all six ordered outputs; the 126 traced calls
also matched. No production algorithm change was measured or made.

## Experimento glide A/B · Linux, no integrado

Reproducir desde el repositorio (el script usa la misma preparación y corpus
de la sonda detallada, no cambia el checkout ni el motor Android):

```sh
export WM_IOS_ES_DICT=/ruta/absoluta/es_aosp.wmdict
python3 ios/Engine/tests/glide_experiment.py
```

En B se agrupan tres cambios: cuatro tablas limitadas al número de muestras
del gesto y transpuestas con ese mismo stride, avance DP leyendo la zona
contigua de la tecla próxima (orden aritmético sin cambios), y reserva exacta
de las columnas de búsqueda al crecer 1,5× en vez de 2×. Las
transformaciones tienen anclas exactas y solo afectan a un snapshot temporal.
La métrica de heap registra los bytes solicitados vivos atribuibles al
intervalo del ABI y excluye memoria de pila, metadatos del asignador y RSS.
El tamaño acumulado pedido incluye el tamaño completo de las reasignaciones,
por lo que puede subir aunque baje el pico vivo.

Stock y candidato se ejecutaron en release, orden A1/B1/B2/A2 de 21 casos
repetidos por palabra, luego una ejecución instrumentada por variante. El
orden de las seis palabras se rota e invierte. Hardware de servidor Linux
Debian 13 x86_64 AMD EPYC 9V45, Rust 1.99.1, sin afinidad fijada y con
diccionario español AOSP empaquetado de 50.000 entradas
SHA-256 `02d74b63ff14b40927a9113c25b627efd9dcb592de59e66bdd66b48b3e18111d`.
Las medidas no representan ejecución en iPhone, memoria real del sistema ni
perfiles de usuario; las salidas incluyen únicamente consultas ficticias.
La variante no se incorpora al puente, no se compila en CI de producción y
no cambia algoritmos publicados.

| Caso | p50 A1 → B1, ms | p50 A2 → B2, ms | p90 A1 → B1, ms | p90 A2 → B2, ms | Pico vivo A → B, KiB | Solicitudes A → B | Bytes acumulados A → B |
| --- | --- | --- | --- | --- | --- | --- | --- |
| hola | 2.579 → 2.609 | 2.557 → 2.665 | 2.789 → 2.648 | 2.714 → 2.838 | 176.6 → 133.2 | 204.0 → 209.0 | 314760.0 → 321008.0 |
| mañana | 3.234 → 3.221 | 3.220 → 3.256 | 5.288 → 3.253 | 3.264 → 3.423 | 307.9 → 259.7 | 283.0 → 289.0 | 582421.0 → 672001.0 |
| año | 3.575 → 3.621 | 3.553 → 3.651 | 3.597 → 3.696 | 3.615 → 3.772 | 303.5 → 255.3 | 232.0 → 238.0 | 574736.0 → 664316.0 |
| café | 0.857 → 0.867 | 0.855 → 0.877 | 0.877 → 0.887 | 0.876 → 0.896 | 113.0 → 93.4 | 215.0 → 220.0 | 184413.0 → 214313.0 |
| pingüino | 1.666 → 1.677 | 1.665 → 1.691 | 1.694 → 1.696 | 1.745 → 1.733 | 176.1 → 169.2 | 221.0 → 227.0 | 313697.0 → 431921.0 |
| mañana irregular | 4.445 → 4.440 | 4.447 → 4.441 | 6.428 → 4.526 | 4.583 → 4.550 | 563.8 → 405.5 | 305.0 → 311.0 | 1106847.0 → 1055155.0 |

La salida ordenada del ABI C coincidió exactamente en los seis casos y
se mantuvo durante 504 llamadas sin instrumentación temporal y 252 con
traza (756 en total; el asignador de prueba inactivo en las primeras).
No se validan puntajes internos ocultos ni una cobertura de corpus completo.

El pico vivo mediano de heap Rust disminuyó en seis de seis trayectorias
(3,9–28,1 %), pero se registraron 5–6 solicitudes más en cada gesto y
cuatro de seis medianas de latencia empeoraron en ambas tandas (máximo
+4,3 %). El p90 fue mixto: la mejora grande de la primera tanda en
mañana no se repitió. No hay mejora reproducible conjunta de latencia
y memoria: no se incorpora el candidato. Las tres transformaciones
van juntas y no se puede asignar causalidad individual.
Próximo ensayo útil: cambiar solo el crecimiento de `cols` o, por separado,
compactar las tablas conservando el acceso DP original; comparar en el mismo
diseño pareado y ampliar casos de regresión antes de tomar decisiones.

## Glide · tres factores aislados en Linux

Desde el checkout, preparar el corpus español fijado con las instrucciones de arriba y ejecutar:

```sh
WM_IOS_ES_DICT=/ruta/absoluta/es.wmdict python3 ios/Engine/tests/glide_factors.py
```

El script compila cuatro binarios release a partir de una copia temporal: stock, compactación de tablas con stride por muestra y DP original, DP leyendo las tablas transpuestas del stock y reserva exacta de columnas a 1,5×. Cada factor parte de stock. No cambia el checkout ni el motor Android. Mismo ejecutable por factor para dos tandas de latencia (orden stock/compact/DP/reserve y el inverso) y una de heap; las tandas de latencia no activan el rastreador. Las de heap solo instrumentan el ABI y no los bucles. 21 llamadas por trayectoria y tanda, orden de trayectorias rotado/invertido. No hubo afinidad fijada: dos tandas en un host son evidencia exploratoria, no generalización a iPhone.

Se conservan las seis trayectorias de la sonda anterior y se añaden sí, extraordinariamente, lluvia, perro, acción, rápidamente, mañana con 128 puntos y última marca de 8.000 ms, y pingüino zigzag. Nueve controles por tanda: límite admitido con un candidato máximo, buffer sin espacio, límites de candidatos 0 y 4, ancho NaN, dos puntos, exceso temporal, exceso de puntos y coordenada infinita; los rechazos conservan el buffer. Coinciden retorno y bytes del buffer de salida en las 14 trayectorias en cada una de las 12 tandas: 2.352 llamadas medidas de latencia, 1.176 trazadas para heap y 108 controles de límites adicionales. El rastreo observó delta vivo cero al retorno en cada llamada trazada. Debian 13 Linux x86_64, AMD EPYC 9V45, Rust 1.99.1, corpus ES 50.000 entradas SHA-256 `02d74b63ff14b40927a9113c25b627efd9dcb592de59e66bdd66b48b3e18111d`. [Métricas brutas y digest de paridad](tests/glide_profile_evidence/2026-12-13-factors-linux-x86_64.txt).

- **Tablas compactas:** pico mediano vivo de heap Rust de 0,16 % a 18,18 % menor en 14/14, pero p50 de la segunda tanda subió hasta 6,01 %; no hay avance conjunto reproducible.
- **Lecturas contiguas DP:** pico vivo esencialmente igual (solo unos bytes de diferencia entre tandas por variación del heap), p50 y p90 mixtas. No aporta la mejora de memoria exigida.
- **Reserva 1,5×:** pico de −24,47 % a +17,86 % para distintas trayectorias (8 mejoran, 6 empeoran), con latencia mixta. Evitar incorporación general.
- **Decisión:** ninguna se adopta. La compactación conservó mejor su efecto sobre memoria, pero deberá demostrarse también mejora de latencia sin regresión y en entorno representativo. Heap solicitado no equivale a RSS, energía ni tiempos de iPhone.

Para criterios, límites y motivos para no conservar el workspace entre gestos,
ver la [revisión de reutilización y privacidad](../docs/GLIDE_WORKSPACE_PRIVACY.md).
