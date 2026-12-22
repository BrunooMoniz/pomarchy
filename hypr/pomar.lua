-- Pomarchy para Hyprland: gestos, atalhos, animações e regras que deixam o
-- Omarchy com jeito de Mac.
--
-- Carregado pelo bloco "pomar" do ~/.config/hypr/hyprland.lua logo depois dos
-- padrões do Omarchy, então o que a pessoa escreve em ~/.config/hypr/*.lua
-- continua valendo por cima. Só age com um tema Pomarchy ativo (ou com
-- "alwaysOn" nos ajustes): ao trocar de tema o Omarchy recarrega o Hyprland e
-- tudo isto some sozinho.
--
-- Os plugins do shell recebem os gestos e atalhos como eventos no socket2
-- ("pomar>>alvo:verbo:arg"), sem abrir processo nenhum, o que deixa o gesto ao
-- vivo do Mission Control acompanhar o dedo.

local M = {}

local home = os.getenv("HOME") or ""
local here = (debug.getinfo(1, "S").source or ""):match("^@(.+)/[^/]+$") or "."
local json = dofile(here .. "/json.lua")

M.MINIMIZED = "special:pomar-minimized"

-- Espelho de shared/Defaults.js; tests/test_contract.py confere os dois.
M.DEFAULTS = {
  version = 1,
  alwaysOn = false,
  language = "auto",
  dock = {
    enabled = true, position = "bottom", iconSize = 54, magnification = true,
    magnifiedSize = 82, autohide = false, minimizeEffect = "genie",
    minimizeToApp = false, animateOpening = true, showIndicators = true,
    showRunning = true, showMinimized = true, showTrash = true,
    trashSound = true, seeded = false, favorites = {},
  },
  launchpad = { enabled = true, hidden = {} },
  mission = { enabled = true },
  switcher = { enabled = true },
  menubar = { enabled = true },
  windowControls = { enabled = true, showTitle = true, doubleClick = "zoom" },
  sounds = { enabled = true, trash = true, alert = "tink", volume = 80 },
  trackpad = {
    customized = false, naturalScroll = true, tapToClick = true, scrollFactor = 0.6,
    sensitivity = 0.4, clickfinger = true, disableWhileTyping = true, drag3fg = false,
    accelProfile = "adaptive", devices = {},
  },
  mouse = {
    customized = false, sensitivity = 0.0, accelProfile = "adaptive",
    naturalScroll = false, leftHanded = false, scrollFactor = 1.0, followMouse = true,
  },
  keyboard = {
    customized = false, layout = "", variant = "", repeatRate = 40, repeatDelay = 250, numlock = false,
  },
  gestures = { enabled = true, spacesFingers = 3, missionFingers = 3, launchpadPinch = true },
  keys = { cmdTab = true, missionControl = true, launchpad = true, minimize = true, dockToggle = true },
  welcome = { seen = false },
}

local function read(path)
  local file = io.open(path, "r")
  if not file then return nil end
  local text = file:read("*a")
  file:close()
  return text
end

local function copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do out[k] = copy(v) end
  return out
end

local function is_list(value)
  return type(value) == "table" and (next(value) == nil or value[1] ~= nil)
end

-- Mesma regra do Defaults.js: valor de tipo errado é ignorado, não derruba nada.
local function merge(target, source)
  if type(source) ~= "table" then return target end
  for key, incoming in pairs(source) do
    local current = target[key]
    if current == nil then
      target[key] = copy(incoming)
    elseif type(current) == "table" and not is_list(current) then
      if type(incoming) == "table" and not is_list(incoming) then merge(current, incoming) end
    elseif is_list(current) then
      if is_list(incoming) then target[key] = copy(incoming) end
    elseif type(incoming) == type(current) then
      target[key] = incoming
    end
  end
  return target
end

function M.load_settings(path)
  local decoded = json.decode(read(path) or "")
  return merge(copy(M.DEFAULTS), type(decoded) == "table" and decoded or nil)
end

function M.current_theme()
  return ((read(home .. "/.local/state/omarchy/current/theme.name") or ""):gsub("%s+$", ""))
end

function M.is_active(theme, settings)
  return (theme or ""):sub(1, 5) == "pomar" or (settings and settings.alwaysOn == true)
end

local function fingers(value, fallback)
  local n = math.floor(tonumber(value) or fallback)
  if n < 3 or n > 5 then return fallback end
  return n
end

function M.emit(message)
  hl.dispatch(hl.dsp.event("pomar>>" .. message))
end

local emit = M.emit

local function live(target)
  return {
    start = function() emit(target .. ":begin") end,
    update = function(e)
      if target == "launchpad" then
        if e and e.scale then emit(string.format("launchpad:scale:%.4f", e.scale)) end
      elseif e and e.delta then
        emit(string.format("%s:delta:%.2f", target, e.delta.y or 0))
      end
    end,
    finish = function(e) emit(target .. ":end:" .. ((e and e.cancelled) and "1" or "0")) end,
  }
end

-- Minimizar: o Dock recebe a posição da janela e começa o efeito "gênio" com a
-- imagem ao vivo dela; 70 ms depois a janela de verdade sai de cena por baixo
-- do efeito. Sem o Dock no ar, a janela só some (o evento não tem quem ouça).
function M.minimize_active()
  local w = hl.get_active_window()
  if not w or not w.address then return end
  local address = tostring(w.address)
  local at, size = w.at or {}, w.size or {}
  local ws = w.workspace and w.workspace.id or nil
  if not ws and hl.get_active_workspace then
    local active = hl.get_active_workspace()
    ws = active and active.id or nil
  end
  emit(string.format("dock:minimizing:%s,%d,%d,%d,%d", address, at.x or 0, at.y or 0, size.x or 0, size.y or 0))
  local function hide()
    hl.dispatch(hl.dsp.window.move({ window = "address:" .. address, workspace = M.MINIMIZED, follow = false }))
    -- Sem devolver o foco à mesa de origem, o Hyprland 0.57 deixa o foco na
    -- janela minimizada e a próxima janela aberta cai na mesa escondida.
    if ws and tonumber(ws) and tonumber(ws) > 0 and hl.dsp.focus then
      hl.dispatch(hl.dsp.focus({ workspace = tostring(ws) }))
    end
    emit("dock:minimized:" .. address)
  end
  if hl.timer then hl.timer(hide, { timeout = 70, type = "oneshot" }) else hide() end
end

-- Com o Pomarchy desligado não há Dock para devolver as minimizadas: elas
-- voltam sozinhas para a mesa ativa, senão ficariam escondidas para sempre.
function M.release_minimized()
  if not hl.get_windows then return end
  local ok, windows = pcall(hl.get_windows)
  if not ok or type(windows) ~= "table" then return end
  local active = hl.get_active_workspace and hl.get_active_workspace()
  local target = active and active.id and tostring(active.id) or "1"
  for _, w in ipairs(windows) do
    local ws = w.workspace
    if ws and tostring(ws.name) == M.MINIMIZED then
      hl.dispatch(hl.dsp.window.move({ window = "address:" .. tostring(w.address), workspace = target, follow = false }))
    end
  end
end

function M.apply_look()
  hl.curve("pomarOut", { type = "bezier", points = { { 0.22, 1 }, { 0.36, 1 } } })
  hl.curve("pomarInOut", { type = "bezier", points = { { 0.45, 0 }, { 0.2, 1 } } })
  -- Fechar acelera para fora, como no Mac: começa devagar e some rápido.
  hl.curve("pomarIn", { type = "bezier", points = { { 0.5, 0 }, { 0.75, 0.25 } } })
  -- Crescer para tela cheia ou maximizar: sai rápido e pousa macio, sem quique.
  hl.curve("pomarZoom", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })

  -- Abrir: zoom curto de 90% para 100% com a janela aparecendo (~300 ms).
  hl.animation({ leaf = "windowsIn", enabled = true, speed = 3.0, bezier = "pomarOut", style = "popin 90%" })
  hl.animation({ leaf = "fadeIn", enabled = true, speed = 2.2, bezier = "pomarOut" })
  -- Fechar: encolhe um pouco e some depressa (~180 ms).
  hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.8, bezier = "pomarIn", style = "popin 86%" })
  hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.6, bezier = "pomarIn" })
  -- Mover, redimensionar, tela cheia e maximizar (~380 ms, sem quique).
  hl.animation({ leaf = "windowsMove", enabled = true, speed = 3.8, bezier = "pomarZoom" })
  hl.animation({ leaf = "workspaces", enabled = true, speed = 4.6, bezier = "pomarOut", style = "slide" })
  hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4, bezier = "pomarOut", style = "slidevert" })
  hl.animation({ leaf = "fadeSwitch", enabled = true, speed = 2.4, bezier = "pomarOut" })
  hl.animation({ leaf = "fadeShadow", enabled = true, speed = 2.4, bezier = "pomarOut" })

  hl.config({
    decoration = {
      rounding = 12,
      rounding_power = 3.0,
      blur = {
        enabled = true, size = 12, passes = 3, vibrancy = 0.22, vibrancy_darkness = 0.15,
        brightness = 1.0, contrast = 1.0, noise = 0.012, new_optimizations = true, popups = true,
      },
      shadow = {
        enabled = true, range = 32, render_power = 3, offset = { 0, 8 },
        color = "rgba(0000004d)", color_inactive = "rgba(00000026)",
      },
    },
    general = { gaps_in = 5, gaps_out = 10, border_size = 1 },
  })

  -- Desfoque atrás da barra de menus e das superfícies do Pomarchy.
  -- ignore_alpha deixa de fora as áreas transparentes e as sombras, só o vidro
  -- recebe o desfoque.
  hl.layer_rule({ match = { namespace = "^omarchy-bar$" }, blur = true, ignore_alpha = 0.2 })
  hl.layer_rule({ match = { namespace = "^pomar-(dock|menu|switcher|tooltip)$" }, blur = true, ignore_alpha = 0.3, no_anim = true, animation = "none" })
  hl.layer_rule({ match = { namespace = "^pomar-settings$" }, blur = true, ignore_alpha = 0.02, no_anim = true, animation = "none" })
  hl.layer_rule({ match = { namespace = "^pomar-window-controls$" }, no_anim = true, animation = "none" })
  -- Launchpad e Mission Control desenham o próprio fundo opaco (papel de parede),
  -- então desfocar o que está atrás seria trabalho de GPU jogado fora.
  hl.layer_rule({ match = { namespace = "^pomar-(launchpad|mission)$" }, no_anim = true, animation = "none" })
end

-- O Omarchy 4.6 registra estes gestos padrão em default/hypr/gestures.lua; o
-- Hyprland 0.57 rejeita tanto um gesto repetido quanto um "unset" de um gesto
-- que não existe, então só limpamos exatamente os que o módulo carregou.
local OMARCHY_DEFAULT_GESTURES = {
  spaces = { [3] = { "left", "right" }, [4] = { "left", "right" } },
  mission = { [3] = { "up", "down" }, [4] = { "down" } },
}

local function unset_omarchy_gestures(axis, count)
  if not (package and package.loaded and package.loaded["default.hypr.gestures"]) then return end
  local dirs = OMARCHY_DEFAULT_GESTURES[axis] and OMARCHY_DEFAULT_GESTURES[axis][count]
  if not dirs then return end
  for _, dir in ipairs(dirs) do
    pcall(hl.gesture, { fingers = count, direction = dir, action = "unset" })
  end
end

function M.apply_input(settings)
  local tp = type(settings.trackpad) == "table" and settings.trackpad or {}
  local natural_scroll = tp.naturalScroll ~= false
  local tap_to_click = tp.tapToClick ~= false
  local scroll_factor = tonumber(tp.scrollFactor)
  if not scroll_factor or scroll_factor < 0.1 or scroll_factor > 3.0 then
    scroll_factor = 0.6
  end

  hl.config({
    input = {
      -- Rolagem "natural" e parâmetros do trackpad vindos dos ajustes do Pomarchy.
      -- O que a pessoa puser em hypr/input.lua vence.
      touchpad = {
        natural_scroll = natural_scroll,
        tap_to_click = tap_to_click,
        clickfinger_behavior = true,
        disable_while_typing = true,
        scroll_factor = scroll_factor,
      },
    },
    gestures = {
      workspace_swipe_distance = 360,
      workspace_swipe_cancel_ratio = 0.3,
      workspace_swipe_min_speed_to_force = 20,
      workspace_swipe_create_new = false,
      workspace_swipe_forever = false,
    },
  })

  local g = settings.gestures
  _G._pomar_gestures = {}
  if not g.enabled then return end

  local spaces_n = fingers(g.spacesFingers, 3)
  unset_omarchy_gestures("spaces", spaces_n)
  hl.gesture({ fingers = spaces_n, direction = "horizontal", action = "workspace" })
  _G._pomar_gestures[spaces_n .. ":horizontal"] = true
  if settings.mission.enabled then
    local mission_n = fingers(g.missionFingers, 3)
    unset_omarchy_gestures("mission", mission_n)
    hl.gesture({ fingers = mission_n, direction = "vertical", action = live("mission") })
    _G._pomar_gestures[mission_n .. ":vertical"] = true
  end
  if g.launchpadPinch and settings.launchpad.enabled then
    hl.gesture({ fingers = 4, direction = "pinch", action = live("launchpad") })
    _G._pomar_gestures["4:pinch"] = true
  end
end

-- Alternador de apps (o Cmd+Tab do Mac) no ALT+TAB: no teclado de PC o Alt
-- fica onde o Cmd fica no Mac, então a mão de quem vem do Mac já vai para lá,
-- e o SUPER+TAB continua sendo o "próxima mesa" do Omarchy. ALT+TAB abre e
-- avança, soltar o ALT escolhe. Um submapa segura as teclas enquanto o alternador está aberto. Sem
-- "catchall" de propósito: ele pegaria o SHIFT de ALT+SHIFT+TAB. As saídas
-- são soltar o ALT, ESC, ENTER, o clique no alternador e um tempo-limite no
-- próprio plugin, que também devolve o submapa ao normal.
-- Tira o atalho do Omarchy para pôr o nosso. O Omarchy estável (4.0.6) não
-- tem o.rebind; a trilha dev e a 4.5 têm, com esta mesma implementação.
-- Atenção: o hl.unbind do Hyprland apaga o acorde em TODOS os submapas, então
-- ele tem de vir antes de qualquer define_submap que use o mesmo acorde.
local function unbind(keys)
  if hl.unbind then hl.unbind(keys) end
end

local function rebind(keys, description, dispatcher, options)
  unbind(keys)
  o.bind(keys, description, dispatcher, options)
end

function M.apply_switcher()
  local function enter(verb)
    return function()
      emit("switcher:" .. verb)
      hl.dispatch(hl.dsp.submap("pomar-switcher"))
    end
  end

  -- O "focar próxima janela" do Omarchy sai primeiro: se saísse depois do
  -- submapa, levaria junto o TAB repetido de dentro do alternador.
  unbind("ALT + TAB")
  unbind("ALT + SHIFT + TAB")

  hl.define_submap("pomar-switcher", function()
    local function stay(verb)
      return function() emit("switcher:" .. verb) end
    end
    local function leave(verb)
      return function()
        emit("switcher:" .. verb)
        hl.dispatch(hl.dsp.submap("reset"))
      end
    end
    hl.bind("ALT + TAB", stay("next"), { repeating = true })
    hl.bind("ALT + SHIFT + TAB", stay("prev"), { repeating = true })
    hl.bind("ALT + grave", stay("prev"), { repeating = true })
    hl.bind("ALT + RIGHT", stay("next"), { repeating = true })
    hl.bind("ALT + LEFT", stay("prev"), { repeating = true })
    hl.bind("ALT + Q", stay("quit"))
    -- Soltar o ALT confirma. release + transparent é o par que o Hyprland usa
    -- para Alt+Tab: dispara no soltar e nenhum outro atalho encobre.
    hl.bind("ALT + Alt_L", leave("commit"), { release = true, transparent = true })
    hl.bind("ALT + Alt_R", leave("commit"), { release = true, transparent = true })
    hl.bind("Alt_L", leave("commit"), { release = true, transparent = true })
    hl.bind("Alt_R", leave("commit"), { release = true, transparent = true })
    hl.bind("ALT + RETURN", leave("commit"))
    hl.bind("RETURN", leave("commit"))
    hl.bind("ALT + ESCAPE", leave("cancel"))
    hl.bind("ESCAPE", leave("cancel"))
  end)

  -- A entrada vem depois do submapa: se ele falhar, nada entra nele.
  o.bind("ALT + TAB", "Alternar entre apps", enter("next"))
  o.bind("ALT + SHIFT + TAB", "Alternar entre apps (voltar)", enter("prev"))
end

function M.apply_keys(settings)
  local k = settings.keys
  if k.missionControl and settings.mission.enabled then
    o.bind("SUPER + CTRL + UP", "Mission Control", function() emit("mission:toggle") end)
    o.bind("SUPER + CTRL + DOWN", "Todas as janelas do app", function() emit("mission:expose") end)
  end
  if k.launchpad and settings.launchpad.enabled then
    rebind("SUPER + ALT + SPACE", "Launchpad", function() emit("launchpad:toggle") end)
  end
  if k.minimize then
    rebind("SUPER + M", "Minimizar para o Dock", M.minimize_active)
  end
  if k.dockToggle and settings.dock.enabled then
    o.bind("SUPER + ALT + D", "Ocultar ou mostrar o Dock", function() emit("dock:autohide-toggle") end)
  end
  if k.cmdTab and settings.switcher.enabled then
    M.apply_switcher()
  end
end

-- Altura do espaço em cima de cada janela, onde o Dock desenha os botões de
-- fechar, minimizar e zoom (WindowControls.qml usa o mesmo valor).
M.TITLE_GAP = 28

local function as_edges(value)
  if type(value) == "table" then return value end
  if type(value) == "number" then return { top = value, right = value, bottom = value, left = value } end
  return nil
end

local function is_dark_theme(theme)
  if theme == "pomarchy-escuro" or theme == "pomar-escuro" then return true end
  if theme == "pomarchy" or theme == "pomar" then return false end
  local colors = read(home .. "/.local/state/omarchy/current/theme/colors.toml") or ""
  return colors:match('mode%s*=%s*["\']dark["\']') ~= nil
end

-- A config da pessoa (hypr/looknfeel.lua) carrega depois do Pomarchy e pode
-- definir os espaços entre janelas. Terminada a carga, só o lado de cima cresce
-- até caber os botões; os outros lados ficam como a pessoa quis.
function M.ensure_title_gap()
  if not hl.get_config then return end
  local inner, outer = as_edges(hl.get_config("general.gaps_in")), as_edges(hl.get_config("general.gaps_out"))
  if not inner or not outer then return end
  local top_in = math.max(inner.top or 0, M.TITLE_GAP - (inner.bottom or 0))
  local top_out = math.max(outer.top or 0, M.TITLE_GAP)
  if top_in == inner.top and top_out == outer.top then return end
  hl.config({ general = {
    gaps_in = { top = top_in, right = inner.right, bottom = inner.bottom, left = inner.left },
    gaps_out = { top = top_out, right = outer.right, bottom = outer.bottom, left = outer.left },
  } })
end

-- No Omarchy 4.6, default/hypr/toggles.lua carrega depois do pomar.lua e pode
-- aplicar cantos de 6 px (corners-rounded.lua), desfoque mais escuro (glass.lua)
-- e barras de título estilo Omarchy em janelas flutuantes (hyprbars). Este passo
-- pós-carga preserva o visual Mac sem sobrescrever escolhas explícitas como
-- corners-sharp.lua (rounding = 0).
local unpack_list = table.unpack or unpack

M.TITLEBARS_PLUGIN = "/usr/lib/omarchy-hyprland-titlebars/titlebars.so"

local function file_exists(path)
  local f = io.open(path, "r")
  if f then f:close(); return true end
  return false
end

local function add_mac_buttons(add_fn)
  if type(add_fn) ~= "function" then return false end
  local win = [[window = "address:%WINDOW%"]]
  local mac_buttons = {
    {
      bg_color = "rgb(ff5f57)", fg_color = "rgb(4d0000)", size = 12,
      icon = "×", shape = "close",
      action = "hyprctl dispatch 'hl.dsp.window.close({ " .. win .. " })'",
    },
    {
      bg_color = "rgb(febc2e)", fg_color = "rgb(995700)", size = 12,
      icon = "−", shape = "minimize",
      action = "hyprctl dispatch 'hl.dsp.event(\"pomar>>dock:minimize:%WINDOW%\")'",
    },
    {
      bg_color = "rgb(28c840)", fg_color = "rgb(006500)", size = 12,
      icon = "+", shape = "maximize",
      action = "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\", " .. win .. " })'",
    },
  }
  for _, spec in ipairs(mac_buttons) do add_fn(spec) end
  return true
end

local function install_hyprbars_button_hook()
  if not (hl.plugin and hl.plugin.hyprbars and type(hl.plugin.hyprbars.add_button) == "function") then
    return false
  end
  if hl.plugin.hyprbars.add_button ~= _G._pomar_wrapped_add_button then
    _G._pomar_raw_add_button = hl.plugin.hyprbars.add_button
  end
  local raw_add = _G._pomar_raw_add_button
  local wrapper = function(button)
    if type(button) == "table" and (button.shape == "close" or button.shape == "tile"
        or button.shape == "maximize" or button.shape == "minimize") then
      if button.shape == "close" and not _G._pomar_buttons_added then
        _G._pomar_buttons_added = true
        add_mac_buttons(raw_add)
      end
      return
    end
    return raw_add(button)
  end
  local ok = pcall(function()
    hl.plugin.hyprbars.add_button = wrapper
    _G._pomar_wrapped_add_button = wrapper
  end)
  return ok
end

function M.hook_mac_titlebars()
  if not hl.plugin then return end
  _G._pomar_buttons_added = false
  install_hyprbars_button_hook()
  if type(hl.plugin.load) == "function" then
    if hl.plugin.load ~= _G._pomar_wrapped_plugin_load then
      _G._pomar_raw_plugin_load = hl.plugin.load
    end
    local raw_load = _G._pomar_raw_plugin_load
    local load_wrapper = function(...)
      local res = { raw_load(...) }
      install_hyprbars_button_hook()
      return unpack_list(res)
    end
    pcall(function()
      hl.plugin.load = load_wrapper
      _G._pomar_wrapped_plugin_load = load_wrapper
    end)
  end
end

function M.unhook_mac_titlebars()
  if _G._pomar_raw_plugin_load and hl.plugin and hl.plugin.load == _G._pomar_wrapped_plugin_load then
    pcall(function() hl.plugin.load = _G._pomar_raw_plugin_load end)
  end
  _G._pomar_wrapped_plugin_load = nil
  if _G._pomar_raw_add_button and hl.plugin and hl.plugin.hyprbars
      and hl.plugin.hyprbars.add_button == _G._pomar_wrapped_add_button then
    pcall(function() hl.plugin.hyprbars.add_button = _G._pomar_raw_add_button end)
  end
  _G._pomar_wrapped_add_button = nil
  _G._pomar_buttons_added = false
end

local function clamp_num(val, low, high, fallback)
  local n = tonumber(val)
  if not n or n ~= n then return fallback end
  if n < low then return low end
  if n > high then return high end
  return n
end

function M.apply_input_overrides(settings)
  local tp = type(settings.trackpad) == "table" and settings.trackpad or {}
  local ms = type(settings.mouse) == "table" and settings.mouse or {}
  local kb = type(settings.keyboard) == "table" and settings.keyboard or {}
  if not (tp.customized or ms.customized or kb.customized) then return end

  local input_cfg = {}
  if ms.customized then
    input_cfg.sensitivity = clamp_num(ms.sensitivity, -1.0, 1.0, 0.0)
    input_cfg.accel_profile = (ms.accelProfile == "flat" or ms.accelProfile == "adaptive") and ms.accelProfile or "adaptive"
    input_cfg.natural_scroll = ms.naturalScroll == true
    input_cfg.left_handed = ms.leftHanded == true
    input_cfg.scroll_factor = clamp_num(ms.scrollFactor, 0.1, 4.0, 1.0)
    input_cfg.follow_mouse = ms.followMouse == false and 2 or 1
  end
  if kb.customized then
    if type(kb.layout) == "string" and kb.layout ~= "" then input_cfg.kb_layout = kb.layout end
    if type(kb.variant) == "string" then input_cfg.kb_variant = kb.variant end
    input_cfg.repeat_rate = math.floor(clamp_num(kb.repeatRate, 10, 100, 40))
    input_cfg.repeat_delay = math.floor(clamp_num(kb.repeatDelay, 100, 1000, 250))
    input_cfg.numlock_by_default = kb.numlock == true
  end
  if tp.customized then
    input_cfg.touchpad = {
      natural_scroll = tp.naturalScroll ~= false,
      tap_to_click = tp.tapToClick ~= false,
      clickfinger_behavior = tp.clickfinger ~= false,
      disable_while_typing = tp.disableWhileTyping ~= false,
      scroll_factor = clamp_num(tp.scrollFactor, 0.1, 3.0, 0.6),
      drag_3fg = tp.drag3fg == true and 1 or 0,
    }
    if not ms.customized then
      input_cfg.sensitivity = clamp_num(tp.sensitivity, -1.0, 1.0, 0.4)
      input_cfg.accel_profile = (tp.accelProfile == "flat" or tp.accelProfile == "adaptive") and tp.accelProfile or "adaptive"
    end
  end
  pcall(hl.config, { input = input_cfg })

  -- Reaplica por dispositivo (vencendo zz-local-touchpads.lua) para todos os
  -- touchpads salvos pela tela de Ajustes.
  if tp.customized and type(hl.device) == "function" and type(tp.devices) == "table" then
    local accel = (tp.accelProfile == "flat" or tp.accelProfile == "adaptive") and tp.accelProfile or "adaptive"
    for _, dev_name in ipairs(tp.devices) do
      if type(dev_name) == "string" and dev_name ~= "" then
        pcall(hl.device, {
          name = dev_name,
          natural_scroll = tp.naturalScroll ~= false,
          tap_to_click = tp.tapToClick ~= false,
          clickfinger_behavior = tp.clickfinger ~= false,
          disable_while_typing = tp.disableWhileTyping ~= false,
          scroll_factor = clamp_num(tp.scrollFactor, 0.1, 3.0, 0.6),
          sensitivity = clamp_num(tp.sensitivity, -1.0, 1.0, 0.4),
          accel_profile = accel,
        })
      end
    end
  end
end

function M.polish_after_toggles(theme, settings)
  M.apply_input_overrides(settings)
  local native_bars = settings.windowControls.enabled and hl.plugin and hl.plugin.hyprbars
  -- Só abre o vão extra de 28 px no topo quando o plugin nativo hyprbars não
  -- estiver disponível (fallback de WindowControls.qml). Com hyprbars nativo,
  -- a barra faz parte da janela e os vãos ficam 100% simétricos nos 4 lados.
  if settings.windowControls.enabled and not native_bars then
    M.ensure_title_gap()
  end
  if not hl.get_config then return end

  -- Se o toggle corners-rounded.lua do Omarchy esmagou o arredondamento para 6,
  -- devolve o squircle do Mac (12). Cantos retos (0) continuam respeitados.
  local corners_rounded = read(home .. "/.local/state/omarchy/toggles/hypr/corners-rounded.lua") ~= nil
  local rounding = hl.get_config("decoration.rounding")
  if corners_rounded and rounding == 6 then
    hl.config({ decoration = { rounding = 12, rounding_power = 3.0 } })
  end

  -- Se glass.lua (bar-glassy / window-glassy) escureceu o blur para 0.75,
  -- mantém o vidro claro do Mac.
  local brightness = hl.get_config("decoration.blur.brightness")
  if type(brightness) == "number" and brightness < 0.9 then
    hl.config({
      decoration = {
        blur = {
          enabled = true, size = 12, passes = 3, vibrancy = 0.22, vibrancy_darkness = 0.15,
          brightness = 1.0, contrast = 1.0, noise = 0.012, new_optimizations = true, popups = true,
        },
      },
    })
  end

  -- Barra de título nativa estilo macOS em TODOS os aplicativos (tiled e
  -- flutuantes) via workspace_tag = "", integrada ao rounding e borda única.
  if native_bars then
    local wc = type(settings.windowControls) == "table" and settings.windowControls or {}
    local dark = is_dark_theme(theme)
    local has_app_icon = hl.get_config("plugin.hyprbars.bar_app_icon") ~= nil
    local has_workspace_tag = hl.get_config("plugin.hyprbars.workspace_tag") ~= nil
    local win = [[window = "address:%WINDOW%"]]
    local dbl = wc.doubleClick or "zoom"
    local on_double_click = ""
    if dbl == "zoom" then
      on_double_click = "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\", " .. win .. " })'"
    elseif dbl == "minimize" then
      on_double_click = "hyprctl dispatch 'hl.dsp.event(\"pomar>>dock:minimize:%WINDOW%\")'"
    end
    local opts = {
      enabled = true,
      bar_height = M.TITLE_GAP,
      bar_color = dark and "rgb(28282a)" or "rgb(ececef)",
      bar_color_inactive = dark and "rgb(1c1c1e)" or "rgb(f6f6f8)",
      col = { text = dark and "rgb(f5f5f7)" or "rgb(1d1d1f)" },
      bar_text_font = "Adwaita Sans",
      bar_text_size = 12,
      bar_text_weight = "semibold",
      bar_text_align = "center",
      bar_title_enabled = wc.showTitle ~= false,
      bar_buttons_alignment = "left",
      bar_part_of_window = true,
      bar_precedence_over_border = true,
      bar_padding = 12,
      bar_button_padding = 8,
      button_rounding = -1,
      button_border_size = 1,
      button_border_color = dark and "rgba(ffffff24)" or "rgba(0000001f)",
      icon_on_hover = true,
      inactive_button_color = dark and "rgb(4b4b50)" or "rgb(d4d4d8)",
      on_double_click = on_double_click,
    }
    if has_app_icon then opts.bar_app_icon = false end
    if has_workspace_tag then opts.workspace_tag = "" end
    pcall(hl.config, { plugin = { hyprbars = opts } })
  elseif not settings.windowControls.enabled and hl.plugin and hl.plugin.hyprbars then
    local has_workspace_tag = hl.get_config("plugin.hyprbars.workspace_tag") ~= nil
    if has_workspace_tag then
      pcall(hl.config, { plugin = { hyprbars = { workspace_tag = "omarchy-titlebar" } } })
    end
  end
end

function M.apply(settings, theme)
  M.apply_look()
  M.apply_input(settings)
  M.apply_keys(settings)
  if settings.windowControls.enabled then
    M.hook_mac_titlebars()
  else
    M.unhook_mac_titlebars()
  end
  if hl.timer then
    hl.timer(function() M.polish_after_toggles(theme or "", settings) end, { timeout = 1, type = "oneshot" })
  end
end

function M.run()
  local settings = M.load_settings(home .. "/.config/pomar/settings.json")
  local theme = M.current_theme()
  M.active = M.is_active(theme, settings)
  if M.active then
    M.apply(settings, theme)
  else
    _G._pomar_gestures = {}
    M.unhook_mac_titlebars()
    if hl.plugin and hl.plugin.hyprbars and hl.get_config
        and hl.get_config("plugin.hyprbars.workspace_tag") ~= nil then
      pcall(hl.config, { plugin = { hyprbars = { workspace_tag = "omarchy-titlebar" } } })
    end
    if hl.timer then
      -- Depois de a config terminar de carregar, não no meio dela.
      hl.timer(M.release_minimized, { timeout = 250, type = "oneshot" })
    end
  end
  return M.active
end

if type(hl) == "table" and not _G.POMAR_NO_AUTORUN then
  M.run()
end

return M
