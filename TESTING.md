# Pruebas / Testing

[Español](#español) · [English](#english)

---

## Español

Cómo se prueban los shaders de **Schnusky Notch for OBS** antes de publicar. Las herramientas están en [Schnusky Plugin Tools](https://github.com/hjmeneses/schnusky-plugin-tools).

1. **Compilar:** `check-shader.ps1 .` compila cada shader para Direct3D (Windows) y OpenGL (macOS y Linux) como lo hace obs-shaderfilter, sin abrir OBS. glslang es tan estricto como macOS y Mesa: si pasa ahí, pasa en las tres plataformas.
2. **Cargar en OBS:** `check-obs.ps1 .` los carga con el libobs y el obs-shaderfilter instalados, en OpenGL y Direct3D.
3. **Antes de subir:** el hook `pre-push` corre `plugin-gates.ps1`: compilan, sin casts estilo C (`(float)x`), sin nombres reservados de GLSL (`sample`, `input`…), sin `Sample()` en bucles de vueltas por píxel (lo rechaza el compilador de D3D; el gate dice si usar `SampleLevel` o `SampleGrad`). `git push --no-verify` para saltarlo.
4. **Script:** `notch.lua` se revisa con el LuaJIT de OBS (`lua51.dll`, `luaL_loadfile`: compila sin ejecutar). Toda fuente o filtro que obtiene se libera, o OBS se traba al cerrar.
5. **Prueba visual:** en un OBS portátil aparte, con obs-shaderfilter: cada estado, atajos y `TriggerHotkeyByName` por websocket.

**Shaders revisados:** `notch.shader`

---

## English

How **Schnusky Notch for OBS**'s shaders are tested before publishing. The tools live in [Schnusky Plugin Tools](https://github.com/hjmeneses/schnusky-plugin-tools).

1. **Compile:** `check-shader.ps1 .` compiles every shader for Direct3D (Windows) and OpenGL (macOS and Linux) the way obs-shaderfilter does, without opening OBS. glslang is as strict as macOS and Mesa: if it passes there, it passes on all three platforms.
2. **Load in OBS:** `check-obs.ps1 .` loads them with the installed libobs and obs-shaderfilter, in OpenGL and Direct3D.
3. **Before pushing:** the `pre-push` hook runs `plugin-gates.ps1`: they compile, with no C-style casts (`(float)x`), reserved GLSL names (`sample`, `input`…) or `Sample()` in loops whose iteration count varies per pixel (the D3D compiler rejects it; the gate says whether to use `SampleLevel` or `SampleGrad`). `git push --no-verify` to skip.
4. **Script:** `notch.lua` is checked with OBS's LuaJIT (`lua51.dll`, `luaL_loadfile`: compiles without running). Every source or filter it gets is released, or OBS hangs on exit.
5. **Visual test:** in a separate portable OBS, with obs-shaderfilter: every state, hotkeys and `TriggerHotkeyByName` over websocket.

**Shaders checked:** `notch.shader`
