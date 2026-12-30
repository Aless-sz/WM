### WM Keyboard EQ 561 · Android ARM64

**Base WM Keyboard 0.6.9rc1 · Edición EQ.2**

- **Música y video.** El mismo interruptor da prioridad al reproductor que comparte una sesión de audio compatible. Ahora se admiten también sesiones de video. Si falta una sesión útil, WM solicita el efecto sobre la mezcla global. Al apagar el EQ, libera los efectos.
- **Estado del EQ.** «EQ global solicitado» significa que Android aceptó la solicitud. Algunas salidas pueden ignorarla y otras pueden incluir sonidos de otras aplicaciones. Si el sistema la rechaza, WM sigue esperando una sesión compatible. La detección de una canción por sí sola no confirma que el audio cambie.
- **Indicadores flotantes.** Abre Herramientas → Indicadores flotantes en el teclado. Puedes fijar el acceso en la barra, elegir los indicadores del teléfono y de WM, y ocultarlos o recuperarlos juntos. El engranaje abre Recursos. El primer uso requiere permiso para aparecer sobre otras aplicaciones.
- **Vista previa.** Prueba el aspecto del indicador en la propia ventana. Guardar conserva la última posición a la que la arrastraste. Cancelar recupera el estado anterior.
- **Temperatura.** CPU y GPU muestran la mediana de los sensores reconocidos que Android permite leer. Si no hay una lectura adecuada verás un guion.

Instala esta versión sobre WM Keyboard EQ 560 sin desinstalar ni borrar datos. También puedes buscarla desde el actualizador de la 560. Si todavía usas la 550, abre la APK de esta publicación directamente. Las ediciones ES, Lab, Curva y WM original son independientes.

### Historial de WM Keyboard EQ

- **560** incorporó el editor compartido, los indicadores de Recursos, las ayudas interactivas, la comparación A/B y el actualizador de esta edición.
- **550** añadió el editor flotante independiente y el acceso desde Multimedia en la misma ventana. El gráfico permite desplazar cada banda en frecuencia y ganancia. Puedes guardar varios presets con nombre.
- **520** incorporó a Pulso el editor del teclado con bandas verticales, gráfico y Mi sonido. El efecto permanece separado de la vista del teclado.

### Novedades originales de WM Keyboard 0.6.9rc1

Esta edición se basa en la primera versión de prueba de 0.6.9. Agradecemos el trabajo de [wasi-master y los colaboradores de WM Keyboard](https://github.com/wasi-master/WMKeyboard). Consulta las [notas originales con enlaces a las incidencias](https://github.com/wasi-master/WMKeyboard/blob/v0.6.9rc1/release-notes/0.6.9rc1.md).

### Escritura y autocorrección

- Un doble espacio después de una coma, punto y coma, dos puntos o un signo entre comillas ya no añade un punto.
- Se corrigió el espacio extra en navegadores al escribir signos en mitad de una oración y la escritura de atajos en distribuciones con teclas compartidas.
- El bloqueo de mayúsculas activado al cambiar las mayúsculas de una palabra con Mayús se desactiva cuando el cursor sale de ella.
- Puedes acelerar el borrado al mantener pulsada la tecla. Al borrar secuencias largas de letras, el texto ya no reaparece.
- Las sugerencias sustituyen la palabra completa en contracciones inglesas con apóstrofo.
- Los pares de palabras se adaptan a tus correcciones. Puedes trasladar palabras aprendidas a otro idioma, solas o en grupo.
- Puedes editar la lista de aplicaciones que numeran sus propias listas para evitar que el teclado duplique la numeración.
- Copiar y Cortar pueden abarcar todo el campo si no hay selección. Deshacer recupera el contenido cortado.
- Se puede desactivar el arrastre desde ?123 y ABC. En Bijoy (Borno), la Z mayúscula escribe য-ফলা y oZ produce অ্য.

### Escritura por deslizamiento

- Continúa el gesto más allá del selector para elegir entre alternativas como «to» y «too». Un círculo en la última letra la duplica.
- Si levantas el dedo sobre Borrar después de descartar una palabra, no se escribe nada.
- El tiempo de espera admite hasta cinco segundos. Se reconocen mejor las palabras que escribes a menudo aunque aparezcan poco en el diccionario.

### Sugerencias y accesos rápidos

- Con cinco o seis espacios, la mejor sugerencia se sitúa en el centro. Mantén pulsada una sugerencia inteligente para ocultarla.
- En Avro, las fechas dejan las sugerencias de palabras a su lado.
- Se recuerdan las direcciones de correo que escribes. Los correos de contactos aparecen después de las palabras, salvo en campos de correo.
- Se pueden sugerir fragmentos al escribir el comienzo de su texto.

### Voz

- Puedes elegir cómo graba el micrófono y probarlo. Los activadores de fragmentos se expanden durante el dictado y permiten corregir términos que el motor reconoce mal.
- Todos los motores terminan el dictado al detectar silencio. Los modelos de voz que has decidido mantener cargados resisten mejor los avisos de memoria de Android.
- Puedes importar un modelo propio de Whistle.

### Inteligencia artificial

- En las ediciones GitHub y F-Droid, las sugerencias y respuestas con IA pueden leer la conversación en pantalla. El teclado puede mostrar una continuación tenue junto al cursor.
- La acción Emoji añade emojis relacionados con el texto. La acción personalizada conserva las instrucciones recientes.
- Se añadieron LFM3 1.7B y Bonsai 2 4B al catálogo de modelos.
- El teclado explica por qué se cerró si falla repetidamente. Puedes continuar una pregunta desde la sugerencia de IA. Las traducciones muestran los idiomas en su propia escritura y se recuerda la opción de quitar Markdown.

### Herramientas

- Pueden flotar hasta tres herramientas a la vez. El panel que sustituye a las teclas sigue visible cuando otra herramienta se abre en una ventana flotante.
- Los botones personalizados pueden escribir texto y alternar la fila de emojis.
- Las solicitudes de permiso incluyen la opción de no volver a preguntar. Se pueden buscar y ordenar las aplicaciones en Accesos directos. La herramienta Aplicaciones muestra también las herramientas del teclado.
- Al mantener pulsada una herramienta se indica que se abrirán sus ajustes. La burbuja desaparece al soltarla.
- El calendario muestra los festivos del mes y permite elegir el primer día de la semana. Por defecto utiliza el del teléfono.
- El reloj permite crear alarmas para un día concreto y controlar con un interruptor las que comparten etiqueta. La próxima alarma del panel de notificaciones abre el reloj. Se corrigió el gesto para detener la alarma.
- Los artículos de Wikipedia sin conexión muestran imágenes. Los paquetes de GIF sin conexión indican cuándo no se puede compartir un archivo y ocultan las categorías vacías.
- En el portapapeles, el botón de borrar conserva su tamaño y las dos opciones para fijar con un gesto muestran primero la izquierda.
- La distribución de la prueba de escritura se utiliza solo mientras dura la prueba.

### Sonido, emojis y apariencia

- Importa sonidos de pulsación desde una carpeta o un ZIP de Keypress. Puedes variar el tono, subir el volumen hasta el 200 %, reproducir MP3 importados y eliminar el sonido en uso.
- Las primeras pulsaciones ya reproducen el sonido elegido.
- Los emojis favoritos pueden tener su propia pestaña. Palabras como «on» ya no buscan emojis por nombre.
- Hay un tema negro con una tecla Intro sencilla. Los colores se adaptan al cambiar de aplicación y Android deja de forzar el modo oscuro en los ajustes y el teclado.
- Las herramientas sobre las teclas omiten el tema de la capa de letras. Las etiquetas grandes se ajustan sin agrandarse antes.

### Distribuciones e idiomas

- Se añadió el teclado numérico de estilo Gboard con ABC y !?# en la fila inferior.
- Dvorak coloca la tecla del globo donde está en las demás distribuciones. Las distribuciones con escritura árabe muestran ؟ y ؛.
- En persa se estabilizó la flecha de la barra, se añadió un símbolo para el medio espacio y se amplió la fila inferior.
- El nombre de Taiwán sigue la región del teléfono.

### Correcciones

- Se corrigieron cierres en la pantalla de bloqueo y la recuperación después de desbloquear. Los sonidos funcionan también con el teléfono bloqueado y se evitó que la respuesta de las teclas cerrara el teclado.
- La copia de seguridad automática se reanuda después de reiniciar. Los temas personalizados se guardan en su propio archivo.
- En modo lápiz, el trazo coincide con la punta. La fila inferior queda por encima de la barra del teclado del sistema.
- Los atajos del diccionario de Android aparecen junto a tus palabras y se incluyen en el recuento.
- La sincronización de KDE Connect envía cada archivo una vez. Al añadir paquetes de stickers de Telegram se respeta el tiempo de espera del servicio.
