# Schnusky Notch for OBS

Notch / isla dinámica para **OBS Studio**: un shader que dibuja la forma y recorta el contenido, y un script que la anima con resortes estilo iOS.

![Notch pasando por Reposo, Actividad, Abierto, HUD y Aviso con sus resortes](images/notch.gif)

## Requisitos

- OBS Studio
- Plugin [obs-shaderfilter](https://github.com/exeldro/obs-shaderfilter)

## Archivos

| Archivo | Qué hace |
|---|---|
| `notch.shader` | Dibuja el notch (pegado arriba, con orejas cóncavas) o la isla (pastilla flotante) y recorta la escena donde se aplica con esa forma, con el cuerpo negro detrás. |
| `notch.lua` | Anima ancho, alto, radios, margen y opacidad con resortes; cambia de estado con botones o atajos y muestra el contenido de cada estado. |

## Instalación

1. Crea una escena **Notch** (del tamaño del lienzo). Pon adentro el contenido: texto, iconos, la portada de la canción…
2. Clic derecho en la escena → **Filtros** → **+** → **User-defined shader** → **Load shader text from file** → `notch.shader`.
3. Agrega la escena **Notch** como fuente encima de tus escenas.
4. **Herramientas → Scripts → +** → `notch.lua`, y elige el filtro en la lista.

## Estados

| Estado | Notch (pt) | Qué es |
|---|---|---|
| Oculto | 129 × ½ barra, opacidad 0 | No se ve |
| Reposo | 184 × barra | El notch quieto |
| Actividad | 208 × barra | Música, timer: crece unos puntos de cada lado |
| HUD | 220 × barra | Volumen, brillo; vuelve solo al estado base |
| Aviso | 344 × barra + 50 | Notificación; vuelve sola al estado base |
| Abierto | 338 × barra + 106 | El panel desplegado |

**Escala** pasa los puntos a píxeles (1.5 va bien a 1080p) y **Alto de la barra** fija la altura del notch cerrado.

Los resortes: abrir rebota (respuesta 0.5 s, amortiguamiento 0.64), cerrar casi no (0.42 / 0.86) y entre estados chicos es firme (0.36 / 0.72). **Reducir movimiento** los quita.

## Contenido por estado

Dentro de la escena **Notch**, una fuente o grupo llamado `Notch: Reposo`, `Notch: Abierto`, etc. se muestra solo en ese estado (el prefijo se cambia en el script). Para que aparezcan con fundido, usa **Transición al mostrar/ocultar** en cada elemento.

## Atajos y control externo

En **Ajustes → Atajos de teclado** aparecen `Notch: Reposo`, `Notch: Aviso`… y `Notch: abrir/cerrar`. Desde StreamerBot o cualquier cliente del WebSocket de OBS se disparan con `TriggerHotkeyByName` (por ejemplo `notch_aviso`).

## Licencia

[MIT](LICENSE)

*Inspirado en la Dynamic Island y el notch de Apple. Proyecto independiente, sin relación con Apple Inc.*
