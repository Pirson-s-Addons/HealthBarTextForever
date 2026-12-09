local ADDON_NAME, ns = ...
local L = ns.L

-- ==========================================
-- OPCIONES
-- ==========================================
-- Raiz "Acerca de" (UI/About.lua) y, colgando de ella, "General" con los
-- ajustes: panel propio con el mismo aspecto que RGB Cursor. Arriba se elige el
-- marco (jugador, objetivo, foco...) y debajo salen sus ajustes: interruptor y,
-- para la barra de vida y la de poder, valor y porcentaje con su posicion, y su fuente.

local HEADER = "|cffC47FF3"
local LOGO = "Interface\\AddOns\\HealthBarTextForever\\img\\logo_htf"
-- El logo a 16 px es una mancha marron: en las listas va esta version, con las barras ampliadas
local ICON = "Interface\\AddOns\\HealthBarTextForever\\img\\icon_htf"

local function AddTooltip(widget, text)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, nil, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function SetDropdownEnabled(dropdown, on)
    if on then UIDropDownMenu_EnableDropDown(dropdown) else UIDropDownMenu_DisableDropDown(dropdown) end
end

-- Atenuado: SetEnabled (si es un control) + alpha 0.5
local function SetActive(region, on)
    if region.SetEnabled then region:SetEnabled(on) end
    region:SetAlpha(on and 1 or 0.5)
end

-- Panel vacio con los controles que comparten General y Diseno. Cada control se
-- repinta con Refresh (al abrir el panel y tras cada cambio).
local function NewPanel()
    local panel = CreateFrame("Frame")
    panel:Hide()
    local x = 16
    local refreshers = {}
    local function Refresh()
        for _, refresh in ipairs(refreshers) do refresh() end
    end

    -- Desplegable que guarda su valor con set() y repinta el panel y las barras
    local function Dropdown(name, dx, y, width, keys, label, get, set, tooltip)
        local dropdown = CreateFrame("Frame", name, panel, "UIDropDownMenuTemplate")
        dropdown:SetPoint("TOPLEFT", dx, y)
        UIDropDownMenu_SetWidth(dropdown, width)
        AddTooltip(dropdown, tooltip)
        UIDropDownMenu_Initialize(dropdown, function()
            for _, key in ipairs(keys) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = label(key)
                info.value = key
                info.checked = get() == key
                info.func = function()
                    set(key)
                    Refresh()
                    ns.UpdateAll()
                end
                UIDropDownMenu_AddButton(info)
            end
        end)
        refreshers[#refreshers + 1] = function() UIDropDownMenu_SetText(dropdown, label(get())) end
        return dropdown
    end
    local function Checkbox(name, dx, y, text, tooltip, onClick)
        local cb = CreateFrame("CheckButton", name, panel, "InterfaceOptionsCheckButtonTemplate")
        cb:SetPoint("TOPLEFT", dx, y)
        _G[cb:GetName() .. "Text"]:SetText(text)
        cb:SetScript("OnClick", function(self)
            onClick(self:GetChecked() and true or false)
            Refresh()
            ns.UpdateAll()
        end)
        AddTooltip(cb, tooltip)
        return cb
    end
    local function Label(dx, y, text, template)
        local fs = panel:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
        fs:SetPoint("TOPLEFT", dx, y)
        fs:SetText(text)
        return fs
    end
    local function Line(y)
        local line = panel:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(1, 1, 1, 0.1)
        line:SetSize(580, 1)
        line:SetPoint("TOPLEFT", x, y)
    end

    -- Recuadro: fondo oscuro con borde fino, en texturas del propio panel (quedan por
    -- debajo de los controles)
    local function Box(bx, by, w, h)
        local bg = panel:CreateTexture(nil, "BACKGROUND")
        bg:SetColorTexture(0, 0, 0, 0.3)
        bg:SetPoint("TOPLEFT", bx, by)
        bg:SetSize(w, h)
        local edges = { { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 1 },
            { "TOPLEFT", "BOTTOMLEFT", 1, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 } }
        for _, e in ipairs(edges) do
            local line = panel:CreateTexture(nil, "BORDER")
            line:SetColorTexture(1, 1, 1, 0.15)
            line:SetPoint(e[1], bg, e[1])
            line:SetPoint(e[2], bg, e[2])
            if e[3] == 0 then line:SetHeight(e[4]) else line:SetWidth(e[3]) end
        end
    end

    -- Deslizador que guarda su valor redondeado al paso (1 o 0,1); la rueda del raton
    -- lo mueve un paso, para afinar donde arrastrando no se llega. Con typed (0,01), un
    -- cuadro junto al titulo donde escribir el valor ("1,03" o "1.03"), aplicado al teclear.
    local function Slider(name, dx, y, min, max, step, text, title, tooltip, get, set, typed)
        local slider = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
        slider:SetPoint("TOPLEFT", dx, y)
        slider:SetWidth(255)
        slider:SetMinMaxValues(min, max)
        slider:SetValueStep(step)
        slider:SetObeyStepOnDrag(true)
        _G[name .. "Low"]:SetText(text(min))
        _G[name .. "High"]:SetText(text(max))
        local label, input, syncing = _G[name .. "Text"]
        local function Round(v, p) return math.floor(math.min(math.max(v, min), max) / p + 0.5) / (1 / p) end
        -- Repinta deslizador, titulo y cuadro; el cuadro no mientras se escribe en el
        local function Show()
            syncing = true -- SetValue lanza OnValueChanged: no es el jugador arrastrando
            slider:SetValue(get())
            syncing = false
            if input then
                label:SetText(title .. ":")
                if not input:HasFocus() then input:SetText(text(get())) end
            else
                label:SetText(title .. ": " .. text(get()))
            end
        end
        local function Apply(value)
            if value == get() then return end
            set(value)
            Show()
            ns.UpdateAll()
        end
        slider:SetScript("OnValueChanged", function(_, value)
            if not syncing then Apply(Round(value, step)) end
        end)
        slider:EnableMouseWheel(true)
        slider:SetScript("OnMouseWheel", function(self, delta)
            if self:IsEnabled() then Apply(Round(get() + delta * step, typed or step)) end
        end)
        AddTooltip(slider, tooltip)
        if typed then
            input = CreateFrame("EditBox", name .. "Input", slider, "InputBoxTemplate")
            input:SetSize(56, 20)
            input:SetAutoFocus(false)
            input:SetPoint("LEFT", label, "RIGHT", 10, 0)
            -- "-", "1," o texto a medias no valen aun: se espera a que sea un numero
            input:SetScript("OnTextChanged", function(self, userInput)
                local v = userInput and tonumber((self:GetText():gsub(",", ".")))
                if v then Apply(Round(v, typed)) end
            end)
            input:SetScript("OnEnterPressed", input.ClearFocus)
            input:SetScript("OnEscapePressed", input.ClearFocus)
            input:SetScript("OnEditFocusLost", function(self) self:SetText(text(get())) end)
            AddTooltip(input, tooltip)
            slider.input = input
        end
        refreshers[#refreshers + 1] = Show
        return slider
    end

    -- Titulo, logo y version, iguales en los dos paneles
    local function Header()
        Label(x, -16, L.OPTIONS_TITLE, "GameFontNormalLarge")
        local logo = panel:CreateTexture(nil, "ARTWORK")
        logo:SetSize(110, 110)
        logo:SetPoint("TOPRIGHT", -38, -5)
        logo:SetTexture(LOGO)
        local version = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        version:SetPoint("TOP", logo, "BOTTOM", 0, -2)
        version:SetText("v" .. (C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?"))
    end
    panel:SetScript("OnShow", Refresh)
    return panel, { x = x, refreshers = refreshers, Refresh = Refresh, Dropdown = Dropdown, Checkbox = Checkbox,
        Label = Label, Line = Line, Box = Box, Header = Header, Slider = Slider }
end

local function CreateGeneral()
    local panel, k = NewPanel()
    local x, refreshers, Refresh = k.x, k.refreshers, k.Refresh
    local Dropdown, Checkbox, Label, Line, Box = k.Dropdown, k.Checkbox, k.Label, k.Line, k.Box
    local selected = "player" -- marco que se esta editando
    local function Frame() return HealthBarTextForeverDB.frames[selected] end

    k.Header()
    Label(x, -56, HEADER .. L.GENERAL_HEADER .. "|r", "GameFontNormal")
    local power = Checkbox("HealthBarTextForever_ShowPowerCB", x, -81, L.SHOW_POWER, L.SHOW_POWER_TOOLTIP,
        function(on) HealthBarTextForeverDB.showPower = on end)
    refreshers[#refreshers + 1] = function() power:SetChecked(HealthBarTextForeverDB.showPower) end
    Line(-120)

    -- Marcos: se elige cual editar y debajo salen sus ajustes
    Label(x, -136, HEADER .. L.FRAMES_HEADER .. "|r", "GameFontNormal")
    Label(x, -166, L.EDIT_FRAME)
    Dropdown("HealthBarTextForever_Frame", x + 130, -158, 180, ns.FRAMES,
        function(unit) return L["FRAME_" .. unit:upper()] end,
        function() return selected end, function(unit) selected = unit end, L.EDIT_FRAME_TOOLTIP)

    local show = Checkbox("HealthBarTextForever_ShowFrame", x, -192, L.SHOW_FRAME, L.SHOW_FRAME_TOOLTIP,
        function(on) Frame().show = on end)
    local hover = Checkbox("HealthBarTextForever_HoverOnly", x + 20, -216, L.HOVER_ONLY, L.HOVER_ONLY_TOOLTIP,
        function(on) Frame().hover = on end)
    refreshers[#refreshers + 1] = function()
        show:SetChecked(Frame().show)
        hover:SetChecked(Frame().hover)
        SetActive(hover, Frame().show)
    end

    -- Cada fuente de la lista, escrita con ella. El menu de Blizzard prohibe SetFont en
    -- sus textos (Compositor.lua): va un objeto de fuente por fichero con SetFontObject.
    -- Si el fichero no carga, el objeto se queda con la letra del menu.
    local menuFonts = {}
    local function MenuFont(file)
        if not menuFonts[file] then
            local font = CreateFont("HealthBarTextForever_MenuFont" .. (#menuFonts + 1))
            font:CopyFontObject(GameFontHighlight)
            font:SetFont(file, 13, "")
            menuFonts[#menuFonts + 1] = font
            menuFonts[file] = font
        end
        return menuFonts[file]
    end

    -- Fuente: desplegable moderno de Blizzard, porque la lista de LibSharedMedia
    -- puede ser larga (barra de desplazamiento) y cada fuente se ve escrita con ella
    local function FontDropdown(name, dx, y, get, set)
        local dropdown = CreateFrame("DropdownButton", name, panel, "WowStyle1DropdownTemplate")
        dropdown:SetPoint("TOPLEFT", dx, y)
        dropdown:SetWidth(175)
        dropdown:SetDefaultText(L.FONT_DEFAULT)
        dropdown:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L.FONT_TOOLTIP, nil, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        dropdown:HookScript("OnLeave", function() GameTooltip:Hide() end)
        dropdown:SetupMenu(function(_, root)
            root:SetScrollMode(20 * 15)
            local function Add(key, text, file)
                local radio = root:CreateRadio(text, function() return get() == key end, function()
                    set(key)
                    ns.UpdateAll()
                end, key)
                if file then
                    radio:AddInitializer(function(button) button.fontString:SetFontObject(MenuFont(file)) end)
                end
            end
            Add("DEFAULT", L.FONT_DEFAULT)
            for _, key in ipairs(ns.LSM:List("font")) do Add(key, key, ns.LSM:Fetch("font", key)) end
        end)
        return dropdown
    end

    -- Tamano de letra: ajuste sobre el de la plantilla ("+2", "0", "-1")
    local function SizeText(v) return v > 0 and "+" .. v or tostring(v) end

    -- Un recuadro por barra, uno al lado del otro y con las mismas filas:
    -- valor y su posicion, porcentaje y su posicion, fuente y su tamano
    local BOX_W, BOX_H, BOX_Y = 287, 248, -248
    local function PositionLabel(pos) return L["POS_" .. pos] end
    local function BarSection(kind, title, bx)
        local function Bar() return Frame()[kind] end
        local name = "HealthBarTextForever_" .. kind
        local function RowY(row) return BOX_Y - 34 - (row - 1) * 32 end
        local DD_X = bx + 76
        Box(bx, BOX_Y, BOX_W, BOX_H)
        local header = Label(bx + 12, BOX_Y - 12, title, "GameFontNormal")

        local valueLabel = Label(bx + 12, RowY(1) - 8, L.VALUE)
        local value = Dropdown(name .. "_Value", DD_X, RowY(1), 155, ns.VALUE_STYLES,
            function(key) return L["VALUE_" .. key] end,
            function() return Bar().value end, function(key) Bar().value = key end, L.VALUE_TOOLTIP)
        local valuePosLabel = Label(bx + 24, RowY(2) - 9, L.POSITION, "GameFontHighlightSmall")
        local valuePos = Dropdown(name .. "_ValuePos", DD_X, RowY(2), 155, ns.POSITIONS, PositionLabel,
            function() return Bar().valuePos end, function(pos) Bar().valuePos = pos end, L.POSITION_TOOLTIP)

        local percent = Checkbox(name .. "_Percent", bx + 8, RowY(3) - 2, L.PERCENT, L.PERCENT_TOOLTIP,
            function(on) Bar().percent = on end)
        _G[percent:GetName() .. "Text"]:SetFontObject("GameFontHighlight")
        local percentPosLabel = Label(bx + 24, RowY(4) - 9, L.POSITION, "GameFontHighlightSmall")
        local percentPos = Dropdown(name .. "_PercentPos", DD_X, RowY(4), 155, ns.POSITIONS, PositionLabel,
            function() return Bar().percentPos end, function(pos) Bar().percentPos = pos end, L.POSITION_TOOLTIP)

        local fontLabel = Label(bx + 12, RowY(5) - 8, L.FONT)
        local font = FontDropdown(name .. "_Font", DD_X + 16, RowY(5) - 2,
            function() return Bar().font end, function(key) Bar().font = key end)
        local size = k.Slider(name .. "_Size", bx + 16, RowY(6) - 12, ns.SIZE_MIN, ns.SIZE_MAX, 1, SizeText,
            L.FONT_SIZE, L.FONT_SIZE_TOOLTIP, function() return Bar().size end, function(v) Bar().size = v end)

        -- Atenuado si el marco esta apagado (o, en el poder, las barras de poder);
        -- cada posicion, ademas, si su texto esta oculto
        refreshers[#refreshers + 1] = function()
            local on = Frame().show and (kind == "health" or HealthBarTextForeverDB.showPower)
            local valueOn, percentOn = on and Bar().value ~= "NONE", on and Bar().percent
            percent:SetChecked(Bar().percent)
            for _, region in ipairs({ header, valueLabel, percent, fontLabel }) do SetActive(region, on) end
            SetActive(valuePosLabel, valueOn)
            SetActive(percentPosLabel, percentOn)
            SetDropdownEnabled(value, on)
            SetDropdownEnabled(valuePos, valueOn)
            SetDropdownEnabled(percentPos, percentOn)
            font:SetEnabled(on)
            SetActive(size, on)
            font:GenerateMenu()
        end
    end
    BarSection("health", L.HEALTH_BAR, x)
    BarSection("power", L.POWER_BAR, x + BOX_W + 6)
    Line(-512)

    local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reset:SetSize(180, 26)
    reset:SetPoint("TOPLEFT", x, -528)
    reset:SetText(L.DEFAULTS)
    reset:SetScript("OnClick", function()
        HealthBarTextForeverDB.showPower = true
        for _, unit in ipairs(ns.FRAMES) do
            HealthBarTextForeverDB.frames[unit] = ns.DefaultFrame()
        end
        Refresh()
        ns.UpdateAll()
    end)

    return panel
end

-- Muestra de color que abre el selector de Blizzard. Cancelar devuelve el color de antes.
local function ColorSwatch(panel, dx, y, get, set, refreshers)
    local swatch = CreateFrame("Button", nil, panel)
    swatch:SetSize(22, 22)
    swatch:SetPoint("TOPLEFT", dx, y)
    local border = swatch:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(1, 1, 1, 0.6)
    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)
    local function Paint() local c = get() fill:SetColorTexture(c.r, c.g, c.b) end
    local function Apply(r, g, b)
        set(r, g, b)
        Paint()
        ns.UpdateAll()
    end
    swatch:SetScript("OnClick", function()
        local c = get()
        ColorPickerFrame:SetupColorPickerAndShow({
            r = c.r, g = c.g, b = c.b, hasOpacity = false,
            swatchFunc = function() Apply(ColorPickerFrame:GetColorRGB()) end,
            cancelFunc = function(prev) Apply(prev.r, prev.g, prev.b) end,
        })
    end)
    AddTooltip(swatch, L.COLOR_PICK_TOOLTIP)
    refreshers[#refreshers + 1] = Paint
    return swatch
end

-- Diseno: por marco, la barra de vida con el color de clase y, por barra, el color,
-- el contorno y la sombra del texto
local function CreateDesign()
    local panel, k = NewPanel()
    local x, refreshers = k.x, k.refreshers
    local selected = "player"
    local function Frame() return HealthBarTextForeverDB.frames[selected] end

    k.Header()
    k.Label(x, -56, HEADER .. L.FRAMES_HEADER .. "|r", "GameFontNormal")
    k.Label(x, -86, L.EDIT_FRAME)
    k.Dropdown("HealthBarTextForever_DesignFrame", x + 130, -78, 180, ns.FRAMES,
        function(unit) return L["FRAME_" .. unit:upper()] end,
        function() return selected end, function(unit) selected = unit end, L.EDIT_FRAME_TOOLTIP)
    local classBar = k.Checkbox("HealthBarTextForever_ClassBar", x, -112, L.CLASS_BAR, L.CLASS_BAR_TOOLTIP,
        function(on) Frame().classBar = on end)
    refreshers[#refreshers + 1] = function()
        classBar:SetChecked(Frame().classBar)
        SetActive(classBar, not ns.ClassFramesLoaded()) -- la barra la pinta Class Frames Forever
    end
    k.Line(-148)

    -- Desplazamiento con signo y uno o dos decimales: "+1.5", "+1.03", "0.0", "-0.3"
    local function OffsetText(v) return (v > 0 and "+" or "") .. string.format("%.2f", v):gsub("(%.%d)0$", "%1") end
    local BOX_W, BOX_H, BOX_Y = 287, 242, -164
    local function BarSection(kind, title, bx)
        local function Bar() return Frame()[kind] end
        local name = "HealthBarTextForever_Design_" .. kind
        k.Box(bx, BOX_Y, BOX_W, BOX_H)
        local header = k.Label(bx + 12, BOX_Y - 12, title, "GameFontNormal")
        local colorLabel = k.Label(bx + 12, BOX_Y - 42, L.TEXT_COLOR)
        local color = k.Dropdown(name .. "_Color", bx + 76, BOX_Y - 34, 120, ns.COLOR_MODES,
            function(key) return L["COLOR_" .. key] end,
            function() return Bar().color end, function(key) Bar().color = key end, L.TEXT_COLOR_TOOLTIP)
        local swatch = ColorSwatch(panel, bx + 240, BOX_Y - 36,
            function() return Bar().rgb end, function(r, g, b) Bar().rgb = { r = r, g = g, b = b } end, refreshers)
        local outlineLabel = k.Label(bx + 12, BOX_Y - 74, L.OUTLINE)
        local outline = k.Dropdown(name .. "_Outline", bx + 76, BOX_Y - 66, 155, ns.OUTLINES,
            function(key) return L["OUTLINE_" .. key] end,
            function() return Bar().outline end, function(key) Bar().outline = key end, L.OUTLINE_TOOLTIP)
        local shadow = k.Checkbox(name .. "_Shadow", bx + 8, BOX_Y - 100, L.SHADOW, L.SHADOW_TOOLTIP,
            function(on) Bar().shadow = on end)
        _G[shadow:GetName() .. "Text"]:SetFontObject("GameFontHighlight")
        local offsetX = k.Slider(name .. "_OffsetX", bx + 16, BOX_Y - 148, ns.OFFSET_MIN, ns.OFFSET_MAX, 0.1,
            OffsetText, L.OFFSET_X, L.OFFSET_TOOLTIP, function() return Bar().x end, function(v) Bar().x = v end, 0.01)
        local offsetY = k.Slider(name .. "_OffsetY", bx + 16, BOX_Y - 200, ns.OFFSET_MIN, ns.OFFSET_MAX, 0.1,
            OffsetText, L.OFFSET_Y, L.OFFSET_TOOLTIP, function() return Bar().y end, function(v) Bar().y = v end, 0.01)

        -- Atenuado como en General: marco apagado o, en el poder, barras de poder apagadas
        refreshers[#refreshers + 1] = function()
            local on = Frame().show and (kind == "health" or HealthBarTextForeverDB.showPower)
            shadow:SetChecked(Bar().shadow)
            for _, region in ipairs({ header, colorLabel, outlineLabel, shadow }) do SetActive(region, on) end
            SetDropdownEnabled(color, on)
            SetDropdownEnabled(outline, on)
            SetActive(swatch, on and Bar().color == "CUSTOM")
            for _, slider in ipairs({ offsetX, offsetY }) do
                SetActive(slider, on)
                slider.input:SetEnabled(on)
            end
        end
    end
    BarSection("health", L.HEALTH_BAR, x)
    BarSection("power", L.POWER_BAR, x + BOX_W + 6)
    return panel
end

function ns.CreateOptions()
    local root = ns.CreateAbout({
        name = "Health Bar Text Forever",
        listName = "Health Bar Text",
        logo = LOGO,
        icon = ICON,
        github = "https://github.com/Pirson-s-Addons/HealthBarTextForever",
        curseforge = "https://www.curseforge.com/wow/addons/health-bar-text-forever",
        commands = { { "/htf", L.CMD_OPEN } },
    })
    local general = Settings.RegisterCanvasLayoutSubcategory(root, CreateGeneral(), L.GENERAL)
    Settings.RegisterCanvasLayoutSubcategory(root, CreateDesign(), L.DESIGN)

    SLASH_HEALTHBARTEXTFOREVER1 = "/htf"
    SlashCmdList.HEALTHBARTEXTFOREVER = function() Settings.OpenToCategory(general:GetID()) end
end

-- Menu de addons del minimapa (## AddonCompartmentFunc del .toc): lo mismo que el comando
function HealthBarTextForever_OnAddonCompartmentClick()
    local open = SlashCmdList and SlashCmdList.HEALTHBARTEXTFOREVER
    if open then open("") end
end
