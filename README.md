# PanelFn

Por [@soy.zima](https://www.instagram.com/soy.zima/).

Sostén **Fn** y usa el trackpad como mesa de mandos: brillo y volumen en los bordes, tus botones arriba y, en el centro, letras que abren tus apps.

> **Antes de instalar:** PanelFn es un proyecto gratuito y experimental. Usa funciones privadas de Apple y pide permisos de Accesibilidad y Monitoreo de entrada. Lee [Funciones privadas de Apple](#funciones-privadas-de-apple) y [Sin garantía](#sin-garantía).

| Zona del trackpad | Qué hace |
|---|---|
| Borde izquierdo | De fábrica, brillo: desliza arriba o abajo |
| Borde derecho | De fábrica, volumen: desliza arriba o abajo |
| Franja de arriba | Botones: Chrome (o Safari si no tienes Chrome), Mail, Notas, Calendario, Claude (o tu IA favorita), Captura |
| Centro | Traza una letra sin levantar el dedo |
| Abajo al medio (⚙) | Un toque corto abre los ajustes |

Letras de fábrica: **C** Calendario, **G** Google Chrome, **M** Mail, **N** Notas, **S** Spotify, **W** WhatsApp. L, O, V y Z están libres.

## Instalar con Claude Code

Copia el texto de [PROMPT.md](PROMPT.md) y pégalo en Claude Code. Él descarga el código, lo revisa contigo, lo instala y te guía con los permisos.

## Instalar a mano

Necesitas macOS 13 o más nuevo, un trackpad y las herramientas de Apple (`xcode-select --install`). No hace falta Xcode. Si dice que ya están instaladas pero la instalación no las encuentra, actualízalas en Ajustes del Sistema › General › Actualización de software.

```
curl -fL https://github.com/juanjllou/panelfn/releases/latest/download/panelfn.zip -o /tmp/panelfn.zip
unzip -q /tmp/panelfn.zip -d ~
cd ~/PanelFn
./compilar.sh pruebas     # opcional: pruebas de la lógica
./compilar.sh instalar    # compila, copia a Aplicaciones y abre la app
```

En la ventana de la app, da los dos permisos:

- **Accesibilidad**: para dejar quieto el cursor mientras mantienes la tecla.
- **Monitoreo de entrada**: para saber cuándo oprimes y sueltas la tecla.

Cuando diga "Listo", mantén Fn. Si no pasa nada, ciérrala (ícono de la barra de menú › **Salir de PanelFn**) y ábrela otra vez desde Aplicaciones. No sale en el Dock.

Si al soltar Fn se abren los emojis o el dictado: Ajustes del Sistema › Teclado › "Presionar la tecla 🌐 para" › **No hacer nada**.

## Hazlo tuyo

Personalízalo como quieras. Lo más común se cambia en **Ajustes** (el ⚙ del panel o el ícono de la barra de menú), sin tocar el código:

- **Botones**: de 4 a 6. Pueden abrir tu IA (Claude, ChatGPT, Gemini, Copilot, Perplexity o Grok), una app o un enlace, correr un Atajo de Apple, oprimir teclas, abrir una Terminal nueva o pausar los Sonos. Las apps se escriben como las conoces: "Notas", "Chrome", "Spotify".
  - Por ejemplo, para copiar y pegar: elige "Oprimir teclas" y escribe `cmd+c` en un botón y `cmd+v` en otro. Las teclas se envían al soltar Fn.
- **Barras de los lados**: volumen, brillo, desplazar la página o ninguna.
- **Gestos**: qué abre cada letra. **Grabar** le enseña tu forma de trazarla y **Agregar y grabar** suma cualquier otra letra o número.
- **General**: la tecla (Fn u Option) y cuánto hay que sostenerla.

¿Quieres algo que no está en Ajustes? El código es abierto: abre Claude Code en la carpeta `~/PanelFn` y pídeselo con tus palabras. Por ejemplo:

- "Agrega una barra que haga zoom."
- "Pon un botón que abra mi lista de música favorita."
- "Cambia el azul del panel por verde."

Después de un cambio así, corre `./compilar.sh pruebas` y `./compilar.sh instalar`, y vuelve a dar los dos permisos.

## Privacidad

- PanelFn no guarda lo que escribes. No tiene cuentas, publicidad ni estadísticas, y no le envía datos a su autor.
- Mientras sostienes la tecla, retiene el mouse para que el cursor no se mueva. Del teclado solo mira si oprimes **Esc** u otra tecla, para cerrar el panel.
- No se conecta a internet por su cuenta. Lo que tú abres desde el panel (tu IA, un enlace, un Atajo o una app) sí puede hacerlo.
- La acción de Sonos usa la red de tu casa (sin cifrar) y pide el permiso de **Red local**.
- Tus ajustes quedan en `~/Library/Application Support/PanelFn/` y en `~/Library/Preferences/co.myzima.panelfn.plist`.
- Si instalas o cambias PanelFn con Claude Code, lo que escribas y lo que Claude lea lo procesa Anthropic según [sus condiciones de privacidad](https://privacy.claude.com/en/articles/10023580-is-my-data-used-for-model-training).
- Antes de pegar `config.json` o una captura en un reporte público, borra enlaces y nombres personales.

## Si el cursor no responde

Suelta la tecla o presiona **Esc**. Además, la app suelta el cursor sola a los 15 s sin tocar el trackpad, a los 60 s en total, al dormir o bloquear el Mac, si se congela más de 1 s o si se cierra.

## Límites conocidos

- El trackpad y el brillo dependen de [funciones privadas de Apple](#funciones-privadas-de-apple). Si la app no puede iniciar la lectura del trackpad, no bloquea el cursor; si se cierra, macOS lo libera.
- Mientras mantienes la tecla también se detiene el mouse externo.
- Los gestos del sistema con 3 o 4 dedos pueden seguir funcionando.
- Cada vez que la compilas de nuevo, macOS pide los dos permisos otra vez. Cambiar los ajustes no los afecta.

## Desinstalar

1. En Ajustes, apaga "Abrir PanelFn al iniciar sesión" si lo tenías prendido.
2. Ícono de la barra de menú › **Salir de PanelFn**, y bórrala de Aplicaciones.
3. Quítala de Accesibilidad y de Monitoreo de entrada.
4. Borra `~/Library/Application Support/PanelFn` y `~/Library/Preferences/co.myzima.panelfn.plist`.

## Funciones privadas de Apple

PanelFn usa `MultitouchSupport` (posición de los dedos) y `DisplayServices` (brillo), dos componentes de macOS que Apple no documenta ni garantiza para terceros. Por eso:

- Puede dejar de funcionar, o fallar, con cualquier actualización de macOS.
- No está en el Mac App Store.
- Apple no la ha revisado, aprobado ni notarizado. Se compila en tu propio Mac.

## Sin garantía

PanelFn se entrega "tal cual", sin garantías, en los términos de la [licencia MIT](LICENSE). Instálala y úsala bajo tu propio criterio. Mientras sostienes la tecla, la app retiene el mouse: si algo falla, suelta la tecla o presiona **Esc**. Nada de este aviso limita los derechos que la ley no permite limitar.

## Marcas y afiliación

Apple, Mac, macOS y Safari, entre otros nombres de productos de Apple, son marcas de Apple Inc., registradas en EE. UU. y otros países y regiones. Sonos, Google Chrome, WhatsApp, Spotify, Claude, Claude Code, ChatGPT, Gemini, Copilot, Perplexity y Grok son marcas de sus respectivos titulares y se mencionan solo para explicar con qué funciona PanelFn. PanelFn es un proyecto independiente: no está afiliado, patrocinado ni avalado por Apple ni por ninguna de esas empresas.

## Licencia

[MIT](LICENSE). Puedes usarlo, cambiarlo y compartirlo, conservando el aviso de copyright y el texto de la licencia.
