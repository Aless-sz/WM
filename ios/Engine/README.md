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
