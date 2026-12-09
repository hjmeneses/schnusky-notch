--[[
  notch.lua — anima el filtro notch.shader con resortes y cambia el contenido según el estado.

  Por qué un script: un shader de obs-shaderfilter no guarda nada entre cuadros, así que no puede
  llevar la velocidad de un resorte. Este script integra los resortes en cada cuadro (script_tick)
  y escribe el ancho, el alto, los radios y la opacidad en el filtro.

  Uso:
    1. Crea una escena "Notch" y aplícale el filtro "User-defined shader" con notch.shader.
    2. Herramientas → Scripts → "+" → este archivo. Elige el filtro en la lista.
    3. Cambia de estado con los botones del script o con atajos (Ajustes → Atajos de teclado →
       "Notch: …"). Desde StreamerBot u otra herramienta: TriggerHotkeyByName del WebSocket de OBS.

  Contenido (opcional): dentro de la escena "Notch", las fuentes o grupos que se llamen
  "<prefijo><estado>" (por defecto "Notch: Reposo", "Notch: Abierto"…) se muestran solo en ese
  estado. Usa las transiciones de mostrar/ocultar de OBS si quieres que aparezcan con fundido.

  Estados: Oculto, Reposo, Actividad (música/timer), HUD (volumen; vuelve solo), Aviso (vuelve solo)
  y Abierto. Medidas en puntos, como en macOS; "Escala" las pasa a píxeles.
]]

obs = obslua

local SHADER_FILTER_ID = "shader_filter"

local STATES = { "Oculto", "Reposo", "Actividad", "HUD", "Aviso", "Abierto" }
local TEMPORARY = { HUD = "hud_secs", Aviso = "aviso_secs" }   -- vuelven solos al estado base
local BIG = { Aviso = true, Abierto = true }

-- ---------------------------------------------------------------- ajustes
local g = {
    target = "",          -- "fuente\tfiltro"
    style = 0,            -- 0 notch, 1 isla
    scale = 1.5,
    bar = 30.0,
    prefix = "Notch: ",
    hud_secs = 1.5,
    aviso_secs = 4.0,
    content_delay = 0.06,
    reduce_motion = false,
}

-- ---------------------------------------------------------------- estado
local base_state = "Reposo"
local state = "Reposo"
local state_until = 0.0         -- fin del estado temporal (segundos del reloj del script)
local clock = 0.0
local spring_kind = 0           -- 0 entre estados chicos, 1 abriendo, 2 cerrando
local pending_content = nil     -- { name = estado, at = segundos }
local hotkeys = {}
local dirty = true

-- Resorte estilo SwiftUI: response (s) = periodo sin amortiguar; damping 1 = sin rebote.
local function spring(x)
    return { x = x, v = 0.0, t = x }
end
local sp = { w = spring(0), h = spring(0), rt = spring(0), rb = spring(0), top = spring(0), a = spring(0) }

local function spring_step(s, dt, response, damping, eps)
    local wn = 2.0 * math.pi / response
    local k, c = wn * wn, 4.0 * math.pi * damping / response
    local left = dt
    -- Pasos de 2 ms: con el cuadro entero (16–33 ms) el resorte rígido se vuelve inestable
    while left > 0.0 do
        local h = math.min(left, 0.002)
        s.v = s.v + (-k * (s.x - s.t) - c * s.v) * h
        s.x = s.x + s.v * h
        left = left - h
    end
    if math.abs(s.x - s.t) < eps and math.abs(s.v) < eps * 10.0 then
        s.x, s.v = s.t, 0.0
        return false
    end
    return true
end

-- ---------------------------------------------------------------- medidas (pt)
-- w, h, orejas, esquinas de abajo, margen superior
local function size_of(st)
    local bar = g.bar
    if g.style == 0 then
        local W = 184.0
        if st == "Oculto"    then return W * 0.7, bar * 0.5, 4, 6, 0 end
        if st == "Reposo"    then return W, bar, 6, 9, 0 end
        if st == "Actividad" then return W + 24, bar, 6, 9, 0 end
        if st == "HUD"       then return W + 36, bar, 6, 9, 0 end
        if st == "Aviso"     then return 344, bar + 50, 12, 20, 0 end
        return 338, bar + 106, 19, 24, 0                                   -- Abierto
    end
    local top = math.max((bar - 22) / 2, 0)
    if st == "Oculto"    then return 90, 14, 0, 7, top + 4 end
    if st == "Reposo"    then return 112, 22, 0, 11, top end
    if st == "Actividad" then return 150, 22, 0, 11, top end
    if st == "HUD"       then return 176, 22, 0, 11, top end
    if st == "Aviso"     then return 320, 54, 0, 20, top end
    return 300, 134, 0, 24, top                                            -- Abierto
end

local function set_targets(snap)
    local w, h, rt, rb, top = size_of(state)
    local k = g.scale
    sp.w.t, sp.h.t, sp.rt.t, sp.rb.t, sp.top.t = w * k, h * k, rt * k, rb * k, top * k
    sp.a.t = (state == "Oculto") and 0.0 or 1.0
    if snap then
        for _, s in pairs(sp) do s.x, s.v = s.t, 0.0 end
    end
    dirty = true
end

-- ---------------------------------------------------------------- filtro
local function with_filter(fn)
    local sname, fname = g.target:match("^(.-)\t(.*)$")
    if not sname or sname == "" then return end
    local src = obs.obs_get_source_by_name(sname)
    if src == nil then return end
    local filter = obs.obs_source_get_filter_by_name(src, fname)
    if filter ~= nil then
        fn(filter, src)
        obs.obs_source_release(filter)
    end
    obs.obs_source_release(src)
end

local function write_filter()
    with_filter(function(filter)
        local s = obs.obs_data_create()
        obs.obs_data_set_int(s, "notch_style", g.style)
        obs.obs_data_set_double(s, "notch_w", math.max(sp.w.x, 0))
        obs.obs_data_set_double(s, "notch_h", math.max(sp.h.x, 0))
        obs.obs_data_set_double(s, "radius_top", math.max(sp.rt.x, 0))
        obs.obs_data_set_double(s, "radius_bottom", math.max(sp.rb.x, 0))
        obs.obs_data_set_double(s, "notch_top", math.max(sp.top.x, 0))
        obs.obs_data_set_double(s, "notch_alpha", math.min(math.max(sp.a.x, 0), 1))
        obs.obs_source_update(filter, s)
        obs.obs_data_release(s)
    end)
end

-- Muestra solo el contenido del estado indicado (nil = ninguno)
local function show_content(name)
    with_filter(function(_, src)
        local scene = obs.obs_scene_from_source(src)
        if scene == nil then return end
        for _, st in ipairs(STATES) do
            local item = obs.obs_scene_find_source_recursive(scene, g.prefix .. st)
            if item ~= nil then
                obs.obs_sceneitem_set_visible(item, st == name)
            end
        end
    end)
end

-- ---------------------------------------------------------------- cambio de estado
local function go(st)
    if st == state and not TEMPORARY[st] then return end
    local was_big, big = BIG[state], BIG[st]
    spring_kind = big and 1 or (was_big and 2 or 0)
    if TEMPORARY[st] then
        state_until = clock + g[TEMPORARY[st]]
    else
        base_state = st
        state_until = 0.0
    end
    state = st
    show_content(nil)
    -- El contenido nuevo entra un poco después, cuando la forma ya empezó a crecer
    pending_content = { name = st, at = clock + (big and 0.0 or g.content_delay) }
    if was_big and not big then pending_content.at = clock + 0.11 end
    set_targets(false)
end

local function toggle_open()
    if state == "Abierto" then go(base_state ~= "Abierto" and base_state or "Reposo")
    else go("Abierto") end
end

function script_tick(seconds)
    clock = clock + seconds
    if state_until > 0.0 and clock >= state_until then
        state_until = 0.0
        go(base_state == state and "Reposo" or base_state)
    end
    if pending_content and clock >= pending_content.at then
        show_content(pending_content.name)
        pending_content = nil
    end

    local resp, damp
    if spring_kind == 1 then resp, damp = 0.50, 0.64         -- abrir: con rebote
    elseif spring_kind == 2 then resp, damp = 0.42, 0.86     -- cerrar: casi sin rebote
    else resp, damp = 0.36, 0.72 end
    if g.reduce_motion then resp, damp = 0.20, 1.0 end

    local dt = math.min(math.max(seconds, 0.001), 0.05)
    local moving = false
    for _, key in ipairs({ "w", "h", "rt", "rb", "top" }) do
        if spring_step(sp[key], dt, resp, damp, 0.05) then moving = true end
    end
    if spring_step(sp.a, dt, 0.25, 1.0, 0.004) then moving = true end

    if moving or dirty then
        write_filter()
        dirty = false
    end
end

-- ---------------------------------------------------------------- interfaz
local function scan_source(src, list)
    local sname = obs.obs_source_get_name(src)
    local filters = obs.obs_source_enum_filters(src)
    if filters == nil then return end
    for _, f in ipairs(filters) do
        if obs.obs_source_get_unversioned_id(f) == SHADER_FILTER_ID then
            local fs = obs.obs_source_get_settings(f)
            local file = (obs.obs_data_get_string(fs, "shader_file_name") or ""):lower()
            obs.obs_data_release(fs)
            if file:find("notch", 1, true) then
                local fname = obs.obs_source_get_name(f)
                obs.obs_property_list_add_string(list, sname .. "  →  " .. fname, sname .. "\t" .. fname)
            end
        end
    end
    obs.source_list_release(filters)
end

local function fill_targets(list)
    obs.obs_property_list_clear(list)
    obs.obs_property_list_add_string(list, "(elige el filtro con notch.shader)", "")
    local scenes = obs.obs_frontend_get_scenes()
    if scenes ~= nil then
        for _, s in ipairs(scenes) do scan_source(s, list) end
        obs.source_list_release(scenes)
    end
    local sources = obs.obs_enum_sources()
    if sources ~= nil then
        for _, s in ipairs(sources) do scan_source(s, list) end
        obs.source_list_release(sources)
    end
end

function script_description()
    return "<b>Schnusky Notch</b><br>Anima notch.shader con resortes: Oculto, Reposo, Actividad, " ..
           "HUD, Aviso y Abierto. Los atajos están en Ajustes → Atajos de teclado (\"Notch: …\")."
end

function script_properties()
    local p = obs.obs_properties_create()
    local list = obs.obs_properties_add_list(p, "target", "Filtro", obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING)
    fill_targets(list)
    obs.obs_properties_add_button(p, "refresh", "Actualizar lista", function(props)
        fill_targets(obs.obs_properties_get(props, "target"))
        return true
    end)

    local style = obs.obs_properties_add_list(p, "style", "Estilo", obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_INT)
    obs.obs_property_list_add_int(style, "Notch (pegado arriba, con orejas)", 0)
    obs.obs_property_list_add_int(style, "Isla (pastilla flotante)", 1)

    obs.obs_properties_add_float_slider(p, "scale", "Escala (px por punto)", 0.5, 4.0, 0.05)
    obs.obs_properties_add_float_slider(p, "bar", "Alto de la barra (pt)", 16.0, 60.0, 0.5)
    obs.obs_properties_add_text(p, "prefix", "Prefijo del contenido", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_float_slider(p, "hud_secs", "Duración del HUD (s)", 0.3, 10.0, 0.1)
    obs.obs_properties_add_float_slider(p, "aviso_secs", "Duración del aviso (s)", 0.5, 30.0, 0.5)
    obs.obs_properties_add_bool(p, "reduce_motion", "Reducir movimiento (sin rebote)")

    for _, st in ipairs(STATES) do
        obs.obs_properties_add_button(p, "go_" .. st, "→ " .. st, function() go(st) return false end)
    end
    return p
end

function script_defaults(s)
    obs.obs_data_set_default_int(s, "style", 0)
    obs.obs_data_set_default_double(s, "scale", 1.5)
    obs.obs_data_set_default_double(s, "bar", 30.0)
    obs.obs_data_set_default_string(s, "prefix", "Notch: ")
    obs.obs_data_set_default_double(s, "hud_secs", 1.5)
    obs.obs_data_set_default_double(s, "aviso_secs", 4.0)
    obs.obs_data_set_default_bool(s, "reduce_motion", false)
end

function script_update(s)
    g.target = obs.obs_data_get_string(s, "target")
    g.style = obs.obs_data_get_int(s, "style")
    g.scale = obs.obs_data_get_double(s, "scale")
    g.bar = obs.obs_data_get_double(s, "bar")
    g.prefix = obs.obs_data_get_string(s, "prefix")
    g.hud_secs = obs.obs_data_get_double(s, "hud_secs")
    g.aviso_secs = obs.obs_data_get_double(s, "aviso_secs")
    g.reduce_motion = obs.obs_data_get_bool(s, "reduce_motion")
    set_targets(false)     -- cambiar estilo o escala también se anima
end

function script_load(s)
    local actions = {}
    for _, st in ipairs(STATES) do
        actions[#actions + 1] = { id = "notch_" .. st:lower(), desc = "Notch: " .. st, fn = function() go(st) end }
    end
    actions[#actions + 1] = { id = "notch_toggle", desc = "Notch: abrir/cerrar", fn = toggle_open }

    for _, a in ipairs(actions) do
        local id = obs.obs_hotkey_register_frontend(a.id, a.desc, function(pressed)
            if pressed then a.fn() end
        end)
        local arr = obs.obs_data_get_array(s, a.id)
        obs.obs_hotkey_load(id, arr)
        obs.obs_data_array_release(arr)
        hotkeys[a.id] = id
    end

    script_update(s)
    -- Al cargar, el notch nace oculto y entra con el resorte a Reposo
    state = "Oculto"
    set_targets(true)
    go("Reposo")
end

function script_save(s)
    for key, id in pairs(hotkeys) do
        local arr = obs.obs_hotkey_save(id)
        obs.obs_data_set_array(s, key, arr)
        obs.obs_data_array_release(arr)
    end
end
