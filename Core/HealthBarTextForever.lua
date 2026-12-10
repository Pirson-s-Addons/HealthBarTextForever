-- Health Bar Text Forever: la vida y el poder (mana, ira, energia...) del jugador,
-- su mascota, su objetivo, su foco y el objetivo de ambos siempre visibles en sus barras,
-- solo para WoW Forever.
--
-- Forever trae la opcion de Blizzard "Texto de estado", pero por defecto en
-- "Ninguno" (el texto solo sale al pasar el raton) y con otros formatos: su
-- "Ambos" pone el % a la izquierda y el valor actual a la derecha, sin el maximo.
-- Este addon pinta su propio texto encima y oculta el de Blizzard.
--
-- Valores secretos: en Forever UnitHealth, UnitPower y sus Percent son secretos
-- para los addons en combate, y los maximos pueden serlo segun la unidad
-- (SecretWhenUnitHealthMaxRestricted / ...PowerMaxRestricted). Aqui NO se hace
-- ninguna cuenta ni comparacion con ellos: el porcentaje lo calcula el cliente
-- (curva CurveConstants.ScaleTo100) y los numeros solo se formatean
-- (BreakUpLargeNumbers, AbbreviateNumbers, string.format) para pasarlos a SetText.
-- Contrastado con Gethe/wow-ui-source, rama "forever".

local ADDON_NAME, ns = ...

-- Marcos que se pueden activar y personalizar por separado (clave = unidad)
-- "party": los cuatro marcos de grupo clasicos (party1-4) comparten ajustes
local FRAMES = { "player", "pet", "target", "targettarget", "focus", "focustarget", "party" }
ns.FRAMES = FRAMES
local KINDS = { "health", "power" }
local SCALE = CurveConstants.ScaleTo100

-- Que leer para cada tipo de barra
local SOURCES = {
    health = {
        value = function(unit) return UnitHealth(unit) end,
        max = function(unit) return UnitHealthMax(unit) end,
        percent = function(unit) return UnitHealthPercent(unit, true, SCALE) end,
        blizzardTexts = { "HealthBarText", "TextString", "CenterText", "LeftText", "RightText" },
    },
    power = {
        value = function(unit) return UnitPower(unit) end,
        max = function(unit) return UnitPowerMax(unit) end,
        percent = function(unit) return UnitPowerPercent(unit, nil, false, SCALE) end,
        blizzardTexts = { "ManaBarText", "TextString", "CenterText", "LeftText", "RightText" },
    },
}

local function Numeric(src, unit)
    return BreakUpLargeNumbers(src.value(unit)) .. " / " .. BreakUpLargeNumbers(src.max(unit))
end

-- "13mil / 14mil". Por debajo de 1.000 AbbreviateNumbers deja el numero tal
-- cual ("999 / 1mil"): no hace falta comparar el valor, que puede ser secreto.
local function Short(src, unit)
    return AbbreviateNumbers(src.value(unit)) .. " / " .. AbbreviateNumbers(src.max(unit))
end

local function Percent(src, unit)
    return string.format("%.0f%%", src.percent(unit))
end

-- Estilos del valor ("NONE" = oculto) y posiciones de cada texto
local VALUES = {
    FULL = Numeric,
    SHORT = Short,
    CURRENT = function(src, unit) return BreakUpLargeNumbers(src.value(unit)) end,
    CURRENT_SHORT = function(src, unit) return AbbreviateNumbers(src.value(unit)) end,
}
ns.VALUE_STYLES = { "FULL", "SHORT", "CURRENT", "CURRENT_SHORT", "NONE" }
ns.POSITIONS = { "LEFT", "CENTER", "RIGHT", "OUTLEFT", "OUTRIGHT" }
-- { punto del texto, punto de la barra, x }: dentro de la barra o pegado a su lado
local ANCHORS = {
    LEFT = { "LEFT", "LEFT", 4 },
    CENTER = { "CENTER", "CENTER", 0 },
    RIGHT = { "RIGHT", "RIGHT", -4 },
    OUTLEFT = { "RIGHT", "LEFT", -4 },
    OUTRIGHT = { "LEFT", "RIGHT", 4 },
}
-- Fuentes: las de LibSharedMedia (las del juego para el idioma del cliente y las
-- que registren otros addons: SharedMedia, Details, ElvUI...) mas Goodmountain.
-- "DEFAULT" = la de la plantilla. Goodmountain solo tiene letras latinas: LSM no la
-- registra en los clientes en ruso, coreano y chino.
local LSM = LibStub("LibSharedMedia-3.0")
ns.LSM = LSM
LSM:Register("font", "Goodmountain", [[Interface\AddOns\HealthBarTextForever\Art\Fonts\Goodmountain\Goodmountain-Regular.otf]], LSM.LOCALE_BIT_western)

-- Cada barra (vida y poder de cada marco): que valor, si lleva %, y donde va cada uno
-- Diseno (pestana Diseno): color del texto (el de la plantilla, el de la clase o uno propio),
-- contorno y sombra; y por marco, la barra de vida con el color de la clase
local function DefaultBar()
    return { value = "FULL", valuePos = "CENTER", percent = false, percentPos = "LEFT", font = "DEFAULT", size = 0,
        color = "DEFAULT", rgb = { r = 1, g = 1, b = 1 }, outline = "DEFAULT", shadow = false, x = 0, y = 0 }
end
function ns.DefaultFrame()
    return { show = true, hover = false, classBar = false, health = DefaultBar(), power = DefaultBar() }
end
ns.COLOR_MODES = { "DEFAULT", "CLASS", "CUSTOM" }
-- "DEFAULT" = el contorno de la plantilla
local OUTLINES = { DEFAULT = true, NONE = "", OUTLINE = "OUTLINE", THICKOUTLINE = "THICKOUTLINE" }
ns.OUTLINES = { "DEFAULT", "NONE", "OUTLINE", "THICKOUTLINE" }

-- Color de clase de un personaje jugador; nil para PNJ, mascotas, sin unidad o si
-- el cliente lo devuelve secreto (no se puede usar como clave de tabla)
local function Secret(v) return issecretvalue and issecretvalue(v) end
function ns.ClassFramesLoaded()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ClassFramesForever") or false
end
local function PlayerClassColor(unit)
    if not UnitExists(unit) then return end
    local isPlayer = UnitIsPlayer(unit)
    if Secret(isPlayer) or not isPlayer then return end
    local _, class = UnitClass(unit)
    if class == nil or Secret(class) then return end
    local c = (C_ClassColor and C_ClassColor.GetClassColor(class)) or RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
end
-- Formato unico de las versiones anteriores: { valor, % }, los dos en el centro
local LEGACY = { NUMERIC = { "FULL", false }, SHORT = { "SHORT", false }, PERCENT = { "NONE", true }, BOTH = { "FULL", true } }

-- Una entrada por barra: { unit, kind, bar, valueText, percentText }
local bars = {}

-- Ajustes de una barra: los de su marco (party1-4 usan los de "party")
local function Cfg(entry)
    return HealthBarTextForeverDB.frames[entry.key]
end

local function IsEnabled(entry)
    return Cfg(entry).show and (entry.kind == "health" or HealthBarTextForeverDB.showPower)
end

-- ClassicUI Forever deja invisibles (alpha 0) las barras de Blizzard, y con ellas
-- nuestros textos, y pinta las suyas encima: frame.fcui.host.fcui.health / power,
-- con los textos de Blizzard en un marco suyo por encima del arte. En el objetivo
-- del objetivo, totFrame.fcui.totHealth / totPower bajo su artHolder.
-- Devuelve su barra y el marco que tiene que quedar por debajo de nuestros textos.
local function ClassicUIBar(entry)
    local own = entry.frame and entry.frame.fcui
    if not own then return end
    if entry.tot then
        local bar = own[entry.kind == "health" and "totHealth" or "totPower"]
        if bar and own.artHolder then return bar, own.artHolder end
        return
    end
    local bars, ts = own.host and own.host.fcui, entry.bar.TextString
    if bars and bars[entry.kind] and ts then return bars[entry.kind], ts:GetParent() end
end

-- BetterBlizzFrames hace lo mismo con la barra de vida (jugador, objetivo, foco): la de
-- Blizzard queda con alpha 0 y pinta una copia (mirror.bar) con los textos en mirror.text.
-- Se puede encender y apagar en caliente, asi que se mira en cada Update.
local function BetterBlizzBar(entry)
    local bbf = BBF and BBF.GetHealthbarMirror
    local mirror = bbf and entry.kind == "health" and not entry.tot and entry.frame and bbf(entry.frame)
    if mirror and mirror.bar and mirror.text then return mirror.bar, mirror.text end
end

-- Barra sobre la que van nuestros textos si otro addon tapa la de Blizzard, y el marco
-- que tiene que quedar por debajo de ellos
local function HostBar(entry)
    local bar, below = ClassicUIBar(entry)
    if bar then return bar, below end
    return BetterBlizzBar(entry)
end

local Layout, PlaceTexts

-- Color del texto. "Clase" en un PNJ o mascota deja el de la plantilla.
local function ApplyTextColor(entry)
    local cfg, r, g, b = Cfg(entry)[entry.kind]
    if cfg.color == "CLASS" then
        r, g, b = PlayerClassColor(entry.unit)
    elseif cfg.color == "CUSTOM" then
        r, g, b = cfg.rgb.r, cfg.rgb.g, cfg.rgb.b
    end
    if not r then r, g, b = entry.textColor[1], entry.textColor[2], entry.textColor[3] end
    entry.valueText:SetTextColor(r, g, b)
    entry.percentText:SetTextColor(r, g, b)
end

-- Barra de vida con el color de la clase (solo personajes jugadores). La textura de
-- Blizzard es verde: se desatura y se tine. Se guarda como estaba para devolverla al
-- apagar la opcion o al pasar a un PNJ. Si Blizzard le pone otro color, el gancho de
-- AddBar la vuelve a tenir.
local function ApplyBarColor(entry)
    if entry.kind ~= "health" then return end
    local bar = entry.bar
    local r, g, b
    -- Con Class Frames Forever cargado, la barra es suya: los dos tinendo la misma barra se
    -- repintarian el uno al otro
    if Cfg(entry).classBar and not ns.ClassFramesLoaded() then
        r, g, b = PlayerClassColor(entry.unit)
    end
    entry.painting = true
    if r then
        if not entry.barOrig then
            local or_, og, ob, oa = bar:GetStatusBarColor()
            entry.barOrig = { or_, og, ob, oa, bar.GetStatusBarDesaturated and bar:GetStatusBarDesaturated() }
        end
        if bar.SetStatusBarDesaturated then bar:SetStatusBarDesaturated(true) end
        bar:SetStatusBarColor(r, g, b)
    elseif entry.barOrig then
        local o = entry.barOrig
        entry.barOrig = nil
        if bar.SetStatusBarDesaturated then bar:SetStatusBarDesaturated(o[5] or false) end
        bar:SetStatusBarColor(o[1], o[2], o[3], o[4])
    end
    entry.painting = false
end

-- Sin cuentas ni comprobaciones sobre los textos (pueden ser secretos): las
-- ramas solo miran la configuracion.
local function Update(entry)
    -- ClassicUI monta sus barras al entrar (o al salir de combate) y BetterBlizzFrames las
    -- enciende y apaga: si cambia la barra de debajo, se mudan
    if HostBar(entry) ~= entry.host then return Layout(entry) end
    if entry.pending then PlaceTexts(entry) end
    local valueText, percentText, unit = entry.valueText, entry.percentText, entry.unit
    -- Con cada cambio de unidad (otro objetivo) cambia la clase
    ApplyBarColor(entry)
    ApplyTextColor(entry)
    -- Sin unidad no hay nada que pintar, y con la unidad muerta Blizzard ya pone
    -- su "Muerto" (DeadText, que no se toca) en el centro de la barra. La barra
    -- del jugador no tiene DeadText: ahi se sigue viendo el 0.
    if not IsEnabled(entry) or not UnitExists(unit) or (unit ~= "player" and UnitIsDeadOrGhost(unit)) then
        valueText:SetText("")
        percentText:SetText("")
        return
    end
    local cfg = Cfg(entry)[entry.kind]
    local src, value = SOURCES[entry.kind], VALUES[cfg.value]
    if value and cfg.percent and cfg.valuePos == cfg.percentPos then
        -- En el mismo sitio, una sola linea: "86% 1.203 / 1.500"
        valueText:SetText(Percent(src, unit) .. " " .. value(src, unit))
        percentText:SetText("")
        return
    end
    if value then valueText:SetText(value(src, unit)) else valueText:SetText("") end
    if cfg.percent then percentText:SetText(Percent(src, unit)) else percentText:SetText("") end
end

local function UpdateUnit(unit, kind)
    for _, entry in ipairs(bars) do
        if entry.unit == unit and (not kind or entry.kind == kind) then Update(entry) end
    end
end

-- Los textos de Blizzard se hacen invisibles en vez de ocultarse: su codigo los
-- vuelve a mostrar con cada actualizacion, pero no toca su alpha. Con la barra
-- desactivada se les devuelve el alpha y queda el comportamiento de Blizzard.
local function ApplyBlizzardTexts(entry)
    local alpha = IsEnabled(entry) and 0 or 1
    for _, key in ipairs(SOURCES[entry.kind].blizzardTexts) do
        if entry.bar[key] then entry.bar[key]:SetAlpha(alpha) end
    end
end

-- "Solo al pasar el raton": los textos se siguen actualizando, invisibles, y la
-- barra que tiene el raton encima los enseña. Solo mira la configuracion.
-- Con la interfaz de mando no hay raton que pase por encima: "solo al pasar el raton"
-- dejaria el texto oculto siempre, asi que se ve
local function GamepadUI()
    local T = Enum and Enum.InputDeviceInterfaceType
    local style = C_InputInterfaceStyle and C_InputInterfaceStyle.GetCurrentStyle
    return T and T.Gamepad and style and style() == T.Gamepad or false
end

local function ApplyHover(entry)
    local alpha = (entry.hovered or GamepadUI() or not Cfg(entry).hover) and 1 or 0
    entry.valueText:SetAlpha(alpha)
    entry.percentText:SetAlpha(alpha)
end

-- Izquierda y derecha, sobre el LeftText / RightText de Blizzard si la barra lo
-- tiene: llevan el margen de cada barra (la de poder del objetivo mide 134 px y
-- su RightText va a -13, porque el final queda bajo el borde del marco)
local BLIZZARD_SIDE = { LEFT = "LeftText", RIGHT = "RightText" }

-- Tamano: el de la plantilla (8 en las barras pequenas) mas el ajuste del panel; mismo contorno.
-- Una fuente que ya no esta registrada (se quito su addon) o que no carga deja la de la plantilla.
ns.SIZE_MIN, ns.SIZE_MAX = -4, 10
local function ApplyFont(entry, cfg)
    local file = cfg.font ~= "DEFAULT" and LSM:Fetch("font", cfg.font, true) or entry.font
    local size = math.max(entry.fontSize + cfg.size, 4)
    local flags = cfg.outline == "DEFAULT" and entry.fontFlags or OUTLINES[cfg.outline]
    for _, text in ipairs({ entry.valueText, entry.percentText }) do
        if not text:SetFont(file, size, flags) then
            text:SetFont(entry.font, size, flags)
        end
        -- Sombra negra marcada, o la de la plantilla
        if cfg.shadow then
            text:SetShadowColor(0, 0, 0, 1)
            text:SetShadowOffset(1, -1)
        else
            local c = entry.shadowColor
            text:SetShadowColor(c[1], c[2], c[3], c[4])
            text:SetShadowOffset(entry.shadowX, entry.shadowY)
        end
    end
end

-- Desplazamiento X/Y de cada barra (pestana Diseno): deslizador de 0,1 en 0,1, escrito hasta 0,01
ns.OFFSET_MIN, ns.OFFSET_MAX = -30, 30

-- Fuera de la barra, el texto del poder va en la misma columna que el de la vida: salvo en
-- el jugador, la barra de poder es mas larga (objetivo: 134 px frente a 126, con el final
-- bajo el borde del marco). Sin posicion aun (marco sin pintar) queda pendiente.
local OUT_EDGE = { OUTLEFT = "GetLeft", OUTRIGHT = "GetRight" }
local function OutsideGap(entry, bar, pos)
    local edge = OUT_EDGE[pos]
    if not edge or entry.kind ~= "power" then return 0 end
    local health
    for _, e in ipairs(bars) do
        if e.unit == entry.unit and e.kind == "health" then health = HostBar(e) or e.bar end
    end
    local a, b = health and health[edge](health), bar[edge](bar)
    if not a or not b then
        entry.pending = true
        return 0
    end
    local scale = bar:GetEffectiveScale()
    return (a * health:GetEffectiveScale() - b * scale) / scale
end

local function Place(entry, text, bar, pos, cfg)
    local a, side = ANCHORS[pos], bar[BLIZZARD_SIDE[pos] or ""]
    local x = cfg.x + OutsideGap(entry, bar, pos)
    text:ClearAllPoints()
    if side then
        text:SetPoint(a[1], side, a[1], x, cfg.y)
    else
        text:SetPoint(a[1], bar, a[2], a[3] + x, cfg.y)
    end
end

PlaceTexts = function(entry)
    local cfg = Cfg(entry)[entry.kind]
    entry.pending = nil
    Place(entry, entry.valueText, entry.placedOn, cfg.valuePos, cfg)
    Place(entry, entry.percentText, entry.placedOn, cfg.percentPos, cfg)
end

Layout = function(entry)
    local bar, parent = entry.bar, entry.bar
    local host, below = HostBar(entry)
    entry.host = host
    if host then
        -- Un marco nuestro sobre su barra (se oculta con ella) y por encima de sus textos o su arte
        entry.overlay = entry.overlay or CreateFrame("Frame")
        entry.overlay:SetParent(host)
        entry.overlay:ClearAllPoints()
        entry.overlay:SetAllPoints(host)
        entry.overlay:SetFrameLevel(below:GetFrameLevel() + 1)
        bar, parent = host, entry.overlay
    end
    if parent ~= entry.parent then
        entry.parent = parent
        entry.valueText:SetParent(parent)
        entry.percentText:SetParent(parent)
    end
    local cfg = Cfg(entry)[entry.kind]
    entry.placedOn = bar
    PlaceTexts(entry)
    ApplyFont(entry, cfg)
    ApplyBlizzardTexts(entry)
    ApplyHover(entry)
    Update(entry)
end

local function UpdateAll()
    for _, entry in ipairs(bars) do Layout(entry) end
end
ns.UpdateAll = UpdateAll -- el panel de opciones (UI/Options.lua) lo llama al cambiar algo

-- small: barras de la mascota y del objetivo del objetivo (70x10 y 74x7), con letra mas pequena.
-- Para esas unidades el cliente no manda UNIT_HEALTH: Blizzard las refresca en
-- el OnUpdate del marco, asi que el texto sigue a la propia barra.
-- frame: el marco de unidad, para encontrar las barras de ClassicUI (tot: es un totFrame)
local function AddBar(unit, kind, bar, small, frame, tot)
    if not bar then return end
    local entry = { unit = unit, key = unit:match("^party%d$") and "party" or unit, kind = kind, bar = bar, frame = frame, tot = tot, parent = bar,
        valueText = bar:CreateFontString(nil, "OVERLAY", "TextStatusBarText"),
        percentText = bar:CreateFontString(nil, "OVERLAY", "TextStatusBarText") }
    bars[#bars + 1] = entry
    -- Todas heredan TextStatusBar (enableMouseMotion): Blizzard usa estos mismos scripts
    local function Hover(on)
        return function()
            entry.hovered = on
            ApplyHover(entry)
        end
    end
    bar:HookScript("OnEnter", Hover(true))
    bar:HookScript("OnLeave", Hover(false))
    -- Fuente de la plantilla, para volver a ella con "Por defecto"
    entry.font, entry.fontSize, entry.fontFlags = entry.valueText:GetFont()
    -- Color y sombra de la plantilla, para "Por defecto" y la sombra apagada
    entry.textColor = { entry.valueText:GetTextColor() }
    entry.shadowColor = { entry.valueText:GetShadowColor() }
    entry.shadowX, entry.shadowY = entry.valueText:GetShadowOffset()
    -- Blizzard vuelve a pintar la barra (cambio de objetivo, reaccion...): se tine otra vez
    if kind == "health" then
        hooksecurefunc(bar, "SetStatusBarColor", function()
            if entry.barOrig and not entry.painting then ApplyBarColor(entry) end
        end)
    end
    if small then
        entry.fontSize = 8
        local function Refresh() Update(entry) end
        bar:HookScript("OnValueChanged", Refresh)
        bar:HookScript("OnMinMaxChanged", Refresh)
    end
end

-- Objetivo y foco comparten plantilla (TargetFrameTemplate), y cada uno lleva
-- su "objetivo del objetivo" en totFrame (unidades targettarget / focustarget)
local function AddUnitFrame(unit, frame)
    if not frame then return end
    local main = frame.TargetFrameContent.TargetFrameContentMain
    AddBar(unit, "health", main.HealthBarsContainer.HealthBar, false, frame)
    AddBar(unit, "power", main.ManaBar, false, frame)
    local tot = frame.totFrame
    if tot then
        AddBar(unit .. "target", "health", tot.HealthBar, true, tot, true)
        AddBar(unit .. "target", "power", tot.ManaBar, true, tot, true)
    end
end

local UNIT_EVENTS = {
    "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", -- FREQUENT: el texto sube al ritmo de la barra, UPDATE va a saltos
    "UNIT_DISPLAYPOWER", -- cambio de tipo de poder: forma de druida, objetivo con otra clase...
    "UNIT_TARGET",       -- cambia su objetivo: otro "objetivo del objetivo"
}
local HEALTH_EVENTS = { UNIT_HEALTH = true, UNIT_MAXHEALTH = true }

-- Completa y corrige los ajustes de un perfil (tambien los de versiones anteriores)
local function Normalize(db)
    if db.showPower == nil then db.showPower = true end
    -- Cada marco con su interruptor y, por barra (vida y poder), que valor
    -- muestra, si lleva % y donde va cada uno. Las versiones anteriores
    -- guardaban un formato por marco (f.mode) o uno para todos (db.mode):
    -- se convierte con los dos textos en el centro, como se veia.
    db.frames = db.frames or {}
    for _, unit in ipairs(FRAMES) do
        local f = db.frames[unit] or {}
        if f.show == nil then f.show = true end
        f.hover = f.hover == true
        f.classBar = f.classBar == true
        local old = LEGACY[f.mode] or LEGACY[db.mode]
        for _, kind in ipairs(KINDS) do
            local b = f[kind]
            if type(b) ~= "table" then
                b = old and { value = old[1], valuePos = "CENTER", percent = old[2], percentPos = "CENTER" } or DefaultBar()
            end
            if not VALUES[b.value] and b.value ~= "NONE" then b.value = "FULL" end
            if not ANCHORS[b.valuePos] then b.valuePos = "CENTER" end
            if not ANCHORS[b.percentPos] then b.percentPos = "LEFT" end
            b.percent = b.percent == true
            -- Una fuente aun sin registrar se guarda: su addon puede cargar despues
            if type(b.font) ~= "string" then b.font = "DEFAULT" end
            if type(b.size) ~= "number" then b.size = 0 end
            b.size = math.min(math.max(math.floor(b.size + 0.5), ns.SIZE_MIN), ns.SIZE_MAX)
            if b.color ~= "CLASS" and b.color ~= "CUSTOM" then b.color = "DEFAULT" end
            local c = type(b.rgb) == "table" and b.rgb or {}
            local function Channel(v) return type(v) == "number" and math.min(math.max(v, 0), 1) or 1 end
            b.rgb = { r = Channel(c.r), g = Channel(c.g), b = Channel(c.b) }
            if not OUTLINES[b.outline] then b.outline = "DEFAULT" end
            b.shadow = b.shadow == true
            for _, axis in ipairs({ "x", "y" }) do
                local v = type(b[axis]) == "number" and b[axis] or 0
                b[axis] = math.floor(math.min(math.max(v, ns.OFFSET_MIN), ns.OFFSET_MAX) * 100 + 0.5) / 100
            end
            f[kind] = b
        end
        f.mode = nil
        db.frames[unit] = f
    end
    db.mode = nil
end

-- Perfiles: HealthBarTextForeverProfiles (de la cuenta) guarda cada perfil por su nombre
-- y el que usa cada personaje. HealthBarTextForeverDB apunta al perfil activo, que es lo
-- que leen el resto del addon y el panel; solo se guarda para migrar los ajustes de
-- antes de la 1.16 (pasan al perfil "Default") y se borra al salir.
local DEFAULT_PROFILE = "Default"
local function CharKey() return (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?") end

local function UseProfile(name)
    local store = HealthBarTextForeverProfiles
    store.profiles[name] = store.profiles[name] or {}
    store.chars[CharKey()] = name
    HealthBarTextForeverDB = store.profiles[name]
    Normalize(HealthBarTextForeverDB)
end

local function LoadProfiles()
    local store = HealthBarTextForeverProfiles or {}
    HealthBarTextForeverProfiles = store
    store.profiles = store.profiles or {}
    store.chars = store.chars or {}
    if not next(store.profiles) then
        -- HealthTextForeverDB: ajustes del addon con su nombre antiguo, solo si esa
        -- carpeta sigue instalada (el juego carga las SavedVariables por carpeta).
        store.profiles[DEFAULT_PROFILE] = HealthBarTextForeverDB or HealthTextForeverDB or {}
    end
    local name = store.chars[CharKey()]
    UseProfile(store.profiles[name] and name or DEFAULT_PROFILE)
end

function ns.ProfileNames()
    local names = {}
    for name in pairs(HealthBarTextForeverProfiles.profiles) do names[#names + 1] = name end
    table.sort(names)
    return names
end
function ns.CurrentProfile() return HealthBarTextForeverProfiles.chars[CharKey()] end
function ns.SetProfile(name)
    UseProfile(name)
    UpdateAll()
end
-- Perfil nuevo con los ajustes del actual. Devuelve false si el nombre ya existe.
function ns.NewProfile(name)
    if HealthBarTextForeverProfiles.profiles[name] then return false end
    HealthBarTextForeverProfiles.profiles[name] = CopyTable(HealthBarTextForeverDB)
    ns.SetProfile(name)
    return true
end
-- Copia los ajustes de otro perfil en el actual (la tabla es la misma: el panel la sigue viendo)
function ns.CopyProfile(from)
    local source = HealthBarTextForeverProfiles.profiles[from]
    if not source or source == HealthBarTextForeverDB then return end
    local copy = CopyTable(source)
    wipe(HealthBarTextForeverDB)
    for key, value in pairs(copy) do HealthBarTextForeverDB[key] = value end
    Normalize(HealthBarTextForeverDB)
    UpdateAll()
end
-- Devuelve el perfil actual a los valores por defecto
function ns.ResetProfile()
    wipe(HealthBarTextForeverDB)
    Normalize(HealthBarTextForeverDB)
    UpdateAll()
end
-- Borra un perfil que no sea el actual ni el de por defecto; quien lo usaba vuelve al de por defecto
function ns.DeleteProfile(name)
    local store = HealthBarTextForeverProfiles
    if name == DEFAULT_PROFILE or name == ns.CurrentProfile() or not store.profiles[name] then return end
    store.profiles[name] = nil
    for char, used in pairs(store.chars) do
        if used == name then store.chars[char] = nil end
    end
end
ns.DEFAULT_PROFILE = DEFAULT_PROFILE

local function Setup(self)
    LoadProfiles()
    ns.CreateOptions()
    AddBar("player", "health", PlayerFrame_GetHealthBar(), false, PlayerFrame)
    AddBar("player", "power", PlayerFrame_GetManaBar(), false, PlayerFrame)
    -- Mascota, invocacion (demonio, elemental de agua...): textos de Blizzard en TextString
    AddBar("pet", "health", PetFrameHealthBar, true)
    AddBar("pet", "power", PetFrameManaBar, true)
    AddUnitFrame("target", TargetFrame)
    AddUnitFrame("focus", FocusFrame)
    -- Grupo (marcos clasicos, no los de estilo banda): barras de 70x10 como la mascota,
    -- asi que el texto sigue a la barra (OnValueChanged)
    for i = 1, 4 do
        local m = PartyFrame and PartyFrame["MemberFrame" .. i]
        if m then
            AddBar("party" .. i, "health", m.HealthBarContainer and m.HealthBarContainer.HealthBar, true, m)
            AddBar("party" .. i, "power", m.ManaBar, true, m)
        end
    end
    self:UnregisterEvent("ADDON_LOADED")
    UpdateAll()
end

local function OnEvent(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        Setup(self)
    elseif event == "PLAYER_LOGOUT" then
        HealthBarTextForeverDB = nil -- ya va dentro de HealthBarTextForeverProfiles
    elseif event == "PLAYER_TARGET_CHANGED" then
        UpdateUnit("target")
        UpdateUnit("targettarget")
    elseif event == "PLAYER_FOCUS_CHANGED" then
        UpdateUnit("focus")
        UpdateUnit("focustarget")
    elseif event == "UNIT_PET" then
        UpdateUnit("pet")
    elseif event == "GROUP_ROSTER_UPDATE" then
        for i = 1, 4 do UpdateUnit("party" .. i) end
    elseif event == "PLAYER_ENTERING_WORLD" then
        UpdateAll()
    elseif event == "UNIT_TARGET" then
        UpdateUnit(arg1 .. "target")
    else
        UpdateUnit(arg1, HEALTH_EVENTS[event] and "health" or "power")
    end
end

-- Fuentes que registra otro addon despues que nosotros
LSM.RegisterCallback(ns, "LibSharedMedia_Registered", function(_, mediatype)
    if mediatype == "font" then UpdateAll() end
end)

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("PLAYER_FOCUS_CHANGED")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterUnitEvent("UNIT_PET", "player")
-- RegisterUnitEvent admite dos unidades por marco: el foco va en otro
local focusEvents = CreateFrame("Frame")
for _, event in ipairs(UNIT_EVENTS) do
    frame:RegisterUnitEvent(event, "player", "target")
    focusEvents:RegisterUnitEvent(event, "focus")
end
frame:SetScript("OnEvent", OnEvent)
focusEvents:SetScript("OnEvent", OnEvent)
