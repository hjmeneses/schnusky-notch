# Schnusky Notch for OBS

Notch / isla dinámica para **OBS Studio**: un shader que dibuja la forma y recorta el contenido, animado con resortes estilo iOS desde [Schnusky Shader Dock](https://github.com/hjmeneses/shader-dock).

![Notch pasando por Reposo, Actividad, Abierto, HUD y Aviso con sus resortes](images/notch.gif)

## Requisitos

- OBS Studio
- Plugin [obs-shaderfilter](https://github.com/exeldro/obs-shaderfilter)
- Plugin [Schnusky Shader Dock](https://github.com/hjmeneses/shader-dock): lleva el estado y anima los resortes (un shader no guarda nada entre cuadros)

## Archivos

| Archivo | Qué hace |
|---|---|
| `notch.shader` | Dibuja el notch (pegado arriba, con orejas cóncavas) o la isla (pastilla flotante) y recorta la escena donde se aplica con esa forma, con el cuerpo negro detrás. |

## Instalación

1. Crea una escena **Notch** (del tamaño del lienzo). Pon adentro el contenido: texto, iconos, la portada de la canción…
2. Clic derecho en la escena → **Filtros** → **+** → **User-defined shader** → **Load shader text from file** → `notch.shader`.
3. Agrega la escena **Notch** como fuente encima de tus escenas.
4. Abre el dock **Shaders** (Docks → Shaders): el filtro aparece con un botón por estado, el estilo (notch o isla), la escala y el alto de la barra.

## Estados

| Estado | Notch (pt) | Qué es |
|---|---|---|
| Oculto | 129 × ½ barra, opacidad 0 | No se ve |
| Reposo | 184 × barra | El notch quieto |
| Actividad | 208 × barra | Música, timer: crece unos puntos de cada lado |
| HUD | 220 × barra | Volumen, brillo; vuelve solo al estado base |
| Aviso | 344 × barra + 50 | Notificación; vuelve sola al estado base |
| Abierto | 338 × barra + 106 | El panel desplegado |

En el dock, **Escala** pasa los puntos a píxeles (1.5 va bien a 1080p) y **Barra** fija la altura del notch cerrado. Se guardan en el propio filtro.

Los resortes: abrir rebota (respuesta 0.5 s, amortiguamiento 0.64), cerrar casi no (0.42 / 0.86) y entre estados chicos es firme (0.36 / 0.72).

## Contenido por estado

Dentro de la escena **Notch**, una fuente o grupo llamado `Notch: Reposo`, `Notch: Abierto`, etc. se muestra solo en ese estado. Para que aparezcan con fundido, usa **Transición al mostrar/ocultar** en cada elemento.

## Atajos y control externo

El dock registra los atajos: en **Ajustes → Atajos de teclado** aparecen `Notch: Reposo`, `Notch: Aviso`… y `Notch: abrir/cerrar`. Desde StreamerBot o cualquier cliente del WebSocket de OBS se disparan con `TriggerHotkeyByName` (por ejemplo `notch_aviso`).

## Licencia

[MIT](LICENSE)

*Inspirado en la Dynamic Island y el notch de Apple. Proyecto independiente, sin relación con Apple Inc.*
