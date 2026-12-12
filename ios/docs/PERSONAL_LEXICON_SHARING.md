# Diccionario y atajos: opciones sin debilitar el aislamiento

## Estado actual

La app y el teclado tienen almacenes independientes con consentimiento propio. La extensión no lee ni sincroniza el contenedor privado de la app. `RequestsOpenAccess=false`; el proyecto no declara App Groups ni otras capacidades nuevas. Compartir **código** de validación entre targets no comparte **datos**.

| Ruta | Cómo respeta el alcance | Decisión |
| --- | --- | --- |
| Dos almacenes y entrada manual en la extensión | Cada proceso conserva su sandbox; la persona tendría que agregar entradas explícitamente dentro de los ajustes del propio teclado. Puede reusarse el validador sin reusar la ruta de disco. | Primer escalón implementado; no equivale a sincronización. La edición manual en el panel usa sus propios botones, sin foco, lecturas ni escrituras de texto del anfitrión. Pendiente probar en UIKit. |
| Sustitución de texto del sistema | El usuario administra sus entradas en Ajustes de iOS; [la API de léxico](https://developer.apple.com/documentation/uikit/uiinputviewcontroller/requestsupplementarylexicon(completion:)) no publica nuestros datos ni escribe en ese diccionario. Apple documenta que el léxico también puede incluir nombres del usuario; su consumo ampliaría el alcance de datos. | No se activa ni se consulta en este cambio. No se ofrece como importación automática de entradas de WM-Aless. |
| App Group, lectura desde la extensión | [UIKit](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard) documenta lectura de contenedores de grupo con el sandbox predeterminado, sin acceso de escritura desde la extensión. [Xcode](https://developer.apple.com/documentation/xcode/configuring-app-groups) exige capacidad y entitlement en los dos targets para que exista ese contenedor. No es acceso al sandbox privado actual. | Posibilidad técnica futura separada de Full Access, no autorizada ahora: no añadir entitlement, código de grupo ni aprovisionamiento. Verificar en iOS firmado antes de considerar su despliegue. No asumir igualdad en runtimes antiguos a partir de la guía archivada. |
| Portapapeles, archivo leído en segundo plano o rutas privadas | Añadirían un canal de datos no autorizado o dependen de capacidades que el teclado no tiene. | Fuera del diseño. |

## Límites de la primera extensión local

- Opt-in independiente y revocable; 64 entradas/64 KiB como techo inicial, bytes limitados antes de decodificar, claves normalizadas, sin aprendizaje desde escrituras ajenas. No registrar, exportar sin solicitud, sincronizar ni guardar contraseñas.
- Al seleccionar una palabra o un atajo de manera explícita se ofrece vista previa; no sustituir un token del anfitrión cuando no se puede verificar identidad, selección y contexto. Para no borrar texto ajeno, el primer piloto debe insertar solo por una acción separada y explícita, en campo normal. Cancelar al salir, cambiar campo/documento o ante contexto no permitido. Nada en campos seguros, URL o correo.
- No usar el mismo archivo para todas las preferencias. Si App Group se aprueba en el futuro, publicar en él solo una copia mínima y borrable de las entradas seleccionadas (cifrado/protección, límites y exclusión de respaldo comprobables). Probar con datos ficticios lectura sin Full Access, ausencia de escritura por la extensión, revocación y borrado con el teclado ya abierto. No es trabajo ejecutado en este tramo.

## Prueba dirigida pendiente en iOS

En un campo de prosa ficticio, abrir Herramientas → Entradas personales y comprobar que aún no hay consentimiento, incluso si ya existen entradas en la app. Aceptar explícitamente; crear `eco` y un atajo para «Mensaje de prueba.» desde el panel, editar una entrada, volver a abrir el teclado y repetir. Abrir la vista previa y verificar que el campo no cambia; únicamente «Insertar en este campo» debe insertar. Repetir con una selección y después de cambiar de documento, y verificar que no se inserta. Comprobar que contraseña, URL, correo y código de un solo uso no ofrecen esta ruta. Revocar y comprobar que no reaparece tras reiniciar ni afecta el almacén de la app. No reemplaza las sondas privadas independientes. El editor actual ofrece un conjunto LATAM/EN/FR y puntuación básica, no una entrada Unicode general.

### 12 de diciembre · Sesión vinculada al campo y sondas separadas

Las acciones quedan ligadas a un token nuevo por render, un documento y una ventana visible con traits normales conocidos. Un botón retenido de la vista anterior no funciona tras redibujar/reabrir. Ante cambios de texto/selección, pérdida de foco, ocultación o aviso de memoria se cancela la sesión, se oculta el contenido y su accesibilidad y se descarta la vista previa. Para confirmar se comprueba si el host informa selección activa; no se interpreta contexto derecho `nil` como fin de texto, no se lee el contexto circundante ni se invocan borrado/marcado. Los [callbacks de texto y selección](https://developer.apple.com/documentation/uikit/handling-text-interactions-in-custom-keyboards) son APIs públicas; sigue pendiente verificar cuáles envían los distintos hosts iOS.

Sondas nuevas en `WMKeyboardExtensionTests.swift`: 21 consentimiento/edición, 22 persistencia y acción explícita, 23 revocación y borrado, 24 pérdida de foco, 25 cambio de documento, 26 inserción de la frase de un atajo. Ejecutar cada una con `-only-testing:WMAlessUITests/WMKeyboardExtensionTests/<método>` en un simulador de pruebas limpio, sin datos del usuario; no se toca un almacén preexistente. Nada de esto sustituye los casos de AMOLED, autocorrección o campos privados. Linux solo puede validar lógica y sintaxis de estas fuentes.

### Selección no confirmada

El acto de insertar exige que UIKit informe una cadena de selección explícitamente vacía. `nil` y selección no vacía se rechazan; esto no usa ni interpreta el contexto derecho, ni afecta editar, guardar, previsualizar o revocar entradas. Algunos hosts ordinarios podrían devolver `nil` incluso con el cursor sin selección; si ocurre, las sondas verifican que el texto quedó intacto y registran la inserción como no demostrada, no como un éxito. Nueva sonda independiente `test27PersonalExplicitCancelLeavesHostUntouched`; pendiente de simulador.

### Por qué no relajar la selección sin una prueba real

El [proxy público](https://developer.apple.com/documentation/uikit/uitextdocumentproxy/selectedtext) expone selección como cadena opcional, no un rango ni un diagnóstico de por qué falta. El UUID del documento y un cambio notificado no certifican por sí solos que el cursor no tenga selección. No reinterpretar `nil` como vacío, no buscar señales laterales y no usar el testigo sintético de precomposición como capacidad iOS. Caracterizar por separado SwiftUI TextEditor, UIKit UITextField/UITextView y WebKit con texto ficticio, solo salida categórica (vacía explícita/activa/no informada y éxito/bloqueo). Un bloqueo seguro en un host normal significa que inserción queda sin comprobar, no que debamos eliminar el control; edición, persistencia y revocación siguen disponibles.
