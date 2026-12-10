# Alternativas de runner macOS · 10 de diciembre de 2026

No se cambia de infraestructura ni se relanzan las pruebas pendientes. El trabajo sigue en las pruebas Linux ya existentes.

| Opción | Compatibilidad documentada | Decisión |
| --- | --- | --- |
| Seguir en `macos-15-intel` | Mantiene arquitectura x86_64, Xcode exacto 16.4 (16F6), y la receta de simulador iOS 26.2 que se usó previamente. Dos runs recientes no recibieron runner; no es un hallazgo de XCTest. | Primera opción cuando la asignación se recupere. Probar un solo SE 3, después AMOLED separado. |
| `macos-15` estándar, Apple Silicon | La [imagen oficial](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md) lista Xcode 16.4 e iOS 26.2 y SE 3; no confirma el 14 Pro precreado. | Mejor alternativa a evaluar si se autoriza el cambio: ajustar Rust a ARM64, guardias de arquitectura y probar `simctl list runtimes/devicetypes` antes de compilar. No asumir que la disponibilidad de la imagen garantiza un runner o que los resultados son A/B idénticos. |
| `macos-26-intel` estándar | La [imagen Intel](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md) lista iOS 26.2 y Xcode 26.2/26.3, no Xcode 16.4 ni el SE 3/14 Pro precreado. | Solo respaldo separado: preserva x86_64, pero requiere otro Xcode y comprobar perfiles; no reemplaza la comparación controlada. |
| Mac propio con Xcode o CI externo | No se detectó Mac autorizado. Las cuotas, privacidad y condiciones de proveedores externos no están validadas para este repositorio. | No registrar nuevos runners ni cuentas. No usar runners grandes, planes de pago ni publicar el proyecto. |

Los runners **estándar** son [gratuitos en repositorios públicos](https://docs.github.com/en/actions/reference/runners/github-hosted-runners#standard-runners-for-public-repositories); esa regla no garantiza capacidad inmediata. [Límites de Actions](https://docs.github.com/en/actions/reference/limits#job-concurrency-limits-for-github-hosted-runners): GitHub Free publica cinco jobs macOS simultáneos; no se comprobó saturación de cuota. Verificaciones al reanudar: un job, confirmar arquitectura, Xcode, runtime y tipo de dispositivo, ejecutar una sola prueba, conservar captura real y recién entonces lanzar AMOLED.
