# Prompt para Claude Code

Copia todo lo que está dentro del recuadro y pégalo en Claude Code.

```
Quiero instalar PanelFn en mi Mac: una app gratis y de código abierto para manejar brillo, volumen, botones y atajos desde el trackpad mientras sostengo la tecla Fn. El código está en https://github.com/juanjllou/panelfn

Hazlo paso a paso y explícame todo en palabras simples, porque no soy programador:

1. Revisa que tenga macOS 13 o más nuevo y las herramientas de Apple (xcode-select -p). Si faltan, corre xcode-select --install y espera a que yo termine de instalarlas.
2. Descarga el código de https://github.com/juanjllou/panelfn/releases/latest/download/panelfn.zip y descomprímelo en mi carpeta de usuario: queda en ~/PanelFn. Si esa carpeta ya existe, pregúntame antes de tocarla.
3. Antes de compilar, lee el código y dime en pocas líneas qué hace, si guarda lo que escribo y si manda algo a internet. Si ves algo raro, detente y dime.
4. Corre ./compilar.sh pruebas. Si algo falla, no sigas: muéstrame el error.
5. Corre ./compilar.sh instalar. Si ya tenía PanelFn, avísame antes: reemplaza la versión anterior y hay que volver a dar sus dos permisos.
6. Guíame para dar los dos permisos que pide la app, Accesibilidad y Monitoreo de entrada. Esos los doy yo. La app no sale en el Dock: su ícono está arriba a la derecha, en la barra de menú.
7. Cuando la app diga "Listo", pídeme que mantenga Fn y pruebe el volumen en el borde derecho del trackpad.
8. Ayúdame a hacerlo mío. Pregúntame qué IA prefiero, qué apps uso más y qué quiero en los botones, las letras y las barras de los lados (volumen, brillo, desplazar o ninguna), y dime cómo ponerlo en Ajustes, sin cambiar el código.
9. Si quiero algo que Ajustes no tiene, como otra barra, otro botón u otros colores, cambia el código, corre las pruebas y vuelve a instalar. Nunca quites las salidas de emergencia que liberan el cursor (Guardian.swift y Maquina.swift).

No uses sudo ni cambies ningún otro ajuste de mi Mac.
```
