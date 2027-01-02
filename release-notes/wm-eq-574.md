### WM Keyboard EQ 574 · Android ARM64

**Base WM Keyboard 0.6.9rc1 · Edición EQ.15**

- Vuelve a quedar una sola burbuja de porcentaje de RAM. Se conserva el indicador opcional de memoria disponible en GiB.
- En Recursos → Comparar RAM, pulsa «Medir en 10 s» y cambia al panel del sistema. Regresa sin cerrar el cuadro para ver la hora y el desglose de Linux. Shizuku sigue siendo opcional.
- Las barras y el gráfico del ecualizador permiten ajustar décimas a ambos lados de cero en todos los rangos. Al entrar en cero se solicita una sola vibración si el sistema la permite.

### WM Keyboard EQ 573 · Android ARM64

**Base WM Keyboard 0.6.9rc1 · Edición EQ.14**

- En Recursos → Comparar RAM puedes ver juntas las cifras de Android y Linux sin activar Shizuku. Actualizar toma dos lecturas nuevas.
- En los indicadores del teléfono puedes activar RAM Linux (RAM L) junto a RAM. Solo consulta el sistema cuando la usas. Si el teléfono restringe la lectura, verás un guion.
- La burbuja RAM conserva su cálculo de Android. Shizuku queda como opción manual para consultar los procesos en caché.

### WM Keyboard EQ 572 · Android ARM64

**Base WM Keyboard 0.6.9rc1 · Edición EQ.13**

- El ecualizador reutiliza las etiquetas del gráfico y evita cálculos repetidos mientras ajustas una banda.
- Los indicadores numéricos evitan redibujar valores idénticos. El historial y las alertas siguen activos. Se reduce el trabajo de lectura de CPU y se comprueba el permiso de superposición fuera del hilo de la interfaz.
- Incluye los cambios de la 571 descritos a continuación. Puedes actualizar directamente desde la 570.

### WM Keyboard EQ 571 · Android ARM64

**Base WM Keyboard 0.6.9rc1 · Edición EQ.12**

- Plano deja todas las bandas en 0 dB. Graves y Suave también ajustan las bandas adicionales. Tus presets guardados se conservan.
- Al reducir la cantidad se conserva el primer control de graves. La fila vuelve al inicio al cambiar la cantidad.
- Las barras y el gráfico se ajustan a 0 dB cerca del centro, con un toque de vibración si el sistema lo permite. También puedes tocar el valor en dB sobre una barra para ponerla en cero. El editor numérico y los botones del gráfico conservan el paso de 0,1 dB.

### WM Keyboard EQ 570 · Android ARM64

**Base WM Keyboard 0.6.9rc1 · Edición EQ.11**

- Ajusta las bandas en pasos de 0,1 dB y elige entre 3 y 20 bandas. Si reduces la cantidad, WM aproxima la curva. Si vuelves a la cantidad inicial sin editar en la misma sesión, recuperas sus valores.
- El gráfico deja la curva despejada. Abre los presets y toca el lápiz para gestionarlos. Confirma antes de reemplazar un preset.
- Los indicadores recuerdan cuáles estaban activos cuando Android reinicia el servicio. Puedes configurar avisos de temperatura. Las lecturas y la recuperación tras el bloqueo dependen del teléfono.

### WM Keyboard EQ 569 · Android ARM64

**Base WM Keyboard 0.6.9rc1 · Edición EQ.10**

- Cada indicador tiene una sola paleta. Puedes elegir un tono del sistema cuando esté disponible, usar la rueda de color o escribir un código hexadecimal. «Auto» recupera el color del tema.
- En Recursos → Comparar RAM puedes consultar cuánta memoria está disponible, cuánto reconoce Android y si avisa de memoria baja. La lectura corresponde al teléfono completo.
- La nueva burbuja DISP. muestra la RAM disponible en GiB. Puedes activarla por separado. Comparte la lectura con RAM y conserva el cálculo de la 568.
- Si ya autorizaste Shizuku, puedes solicitar un desglose puntual de caché. Es opcional, no cambia las burbujas y puede diferir de las cifras del fabricante.

### WM Keyboard EQ 568 · Android ARM64

**Base WM Keyboard 0.6.9rc1 · Edición EQ.9**

- En el teclado y la ventana flotante, toca «Presets ▾» para abrir las herramientas sin ocupar espacio sobre las bandas. Puedes eliminar un preset allí o desde «Elegir o eliminar preset» en Configuración. Se pide confirmación y el sonido actual se conserva.
- Al desbloquear, WM vuelve a comprobar durante unos segundos si Android ya retiró la pantalla de bloqueo para recuperar los indicadores activos.
- En el teclado y el EQ flotante, los nombres de las aplicaciones y los ajustes de Sesión y Shizuku usan el color del tema. Volver y el selector de audio permanecen visibles al recorrer la lista.
- En Apariencia puedes activar la fila de la caja de herramientas para reordenar por arrastre los botones junto a las sugerencias. También puedes ocultar el botón + de la caja.
- En Escritura, si empiezas todas las palabras con mayúscula, puedes hacer lo mismo después de un separador dentro de una palabra. También se aplica al dictado. Esta función empieza desactivada.

### WM Keyboard EQ 567 · Android ARM64

**Base WM Keyboard 0.6.9rc1 · Edición EQ.8**

- Los grupos de configuración vuelven a mostrar por defecto los ajustes ocultos, como Teclas alternativas en Pulsación de tecla. Las preferencias explícitas de visibilidad permanecen.
- Portapapeles permite mostrar simultáneamente los chips del historial y los iconos de entidades de cada elemento, si lo activas. El comportamiento anterior sigue siendo el predeterminado.
- En Apariencia → Barra de herramientas hay un acceso a los ajustes de Sugerencias.
- En Recursos se eliminan únicamente los botones Subir y Bajar del editor de burbujas. Se mantiene el arrastre, los lados, el historial, la animación, la transparencia y el paso de toques. Para mover una burbuja si se dejan pasar los toques, desactiva esa opción temporalmente.
- Se mantienen el EQ, sus presets y preferencias, el paquete y el rango de 20–16.000 Hz.

### Novedades de la 566

- **Actualiza un preset** desde el teclado, el EQ flotante o Configuración. Al editarlo, pulsa Actualizar y confirma su nombre. También puedes guardar una copia con otro nombre.
- **Adaptar bandas** muestra una propuesta antes de aplicar la curva. Al añadir puntos se conserva la ganancia de cada tramo. Reducir bandas puede cambiar el sonido. El preset se conserva hasta que confirmes su actualización.
- A y B recuerdan su selección por separado. El acceso rápido Mi sonido deja espacio a Adaptar bandas. Puedes recuperar el favorito anterior en Configuración si su curva aún no figura entre tus presets.

- En Sesión → Solo apps elegidas puedes probar la detección opcional con Shizuku. Puedes volver a detectar sin reiniciar el EQ. Global evita consultar los datos de los reproductores. Una sesión detectada no garantiza que la salida procese el audio.

- Toca el modo encima de las bandas para abrir sus ajustes. En Recursos puedes colocar cada burbuja desde su editor y ver los cambios antes de guardar. Al soltarla se desliza suavemente al borde más cercano. Toca una burbuja numérica para desplegar su historial y otra vez para cerrarlo.

### Historial de WM Keyboard EQ

- **565** amplió el editor a 20–16.000 Hz e incorporó las bandas de 31 Hz.
- **564** incorporó la selección de apps compatibles en modo Sesión, sin modificar Global.

- **563** corrigió el permiso de audio global desde Android 12, permitió iniciar la mezcla sin esperar a un reproductor e incorporó más información al diagnóstico local.
- **562** incorporó el selector de modo de audio, las bandas fijas de respaldo en Global, la práctica interactiva y los presets con nombre desde el teclado y la ventana flotante.
- **561** añadió el intento automático de mezcla global, el soporte para sesiones de video y los indicadores flotantes del teclado.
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
