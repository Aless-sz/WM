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
