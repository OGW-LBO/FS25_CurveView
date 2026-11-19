--
-- KurvenBlickSettings (Mod FS25_CurveView)
--
-- Regler im ESC-Menue (Einstellungen - Allgemein, eigener Abschnitt "Curve View").
-- Aenderungen wirken sofort und werden in modSettings/FS25_CurveView.xml gespeichert.
--
-- Aufbau 1:1 nach der laufenden Mod ProductionSpeed (PSUIHelper): Abschnitts-Kopf und
-- Auswahl-Elemente werden aus Vorlagen der Einstellungsseite geklont
-- (sectionHeader, multiVolumeVoiceBox).
--
-- Autor: OGW
--

KurvenBlickSettings = {}
KurvenBlickSettings.initialisiert = false
KurvenBlickSettings.controls = {}

KurvenBlickSettings.WINKEL   = { 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 60, 75, 90 }
KurvenBlickSettings.TRAEGE   = { 100, 200, 300, 500, 800, 1200, 1600, 2000 }
KurvenBlickSettings.SCHWENK  = { 0, 15, 20, 30, 45, 60, 90 }
KurvenBlickSettings.ZURUECK  = { 100, 200, 300, 400, 500, 700, 900, 1200 }
KurvenBlickSettings.TEMPO    = { 0, 10, 15, 20, 25, 30, 40 }
KurvenBlickSettings.SCHNELL  = { 500, 800, 1000, 1500, 2000, 3000 }
KurvenBlickSettings.SEITE    = { 0, 45, 60, 75, 90, 110 }

local function naechsterIndex(liste, wert)
    local best, bestDiff = 1, math.huge
    for i, v in ipairs(liste) do
        local diff = math.abs(v - wert)
        if diff < bestDiff then
            best, bestDiff = i, diff
        end
    end
    return best
end

local function t(key)
    return g_i18n:getText(key)
end

-- ============================================================================
-- Hilfsfunktionen (Muster PSUIHelper aus ProductionSpeed)
-- ============================================================================

function KurvenBlickSettings.updateFocusIds(element)
    if element == nil then return end
    element.focusId = FocusManager:serveAutoFocusId()
    if element.elements then
        for _, child in ipairs(element.elements) do
            KurvenBlickSettings.updateFocusIds(child)
        end
    end
end

function KurvenBlickSettings.erstelleAbschnitt(page, text)
    if page == nil or page.generalSettingsLayout == nil then return nil end
    for _, elem in ipairs(page.generalSettingsLayout.elements) do
        if elem.name == "sectionHeader" then
            local section = elem:clone(page.generalSettingsLayout)
            section:setText(text)
            section.focusId = FocusManager:serveAutoFocusId()
            if page.controlsList then
                table.insert(page.controlsList, section)
            end
            page.generalSettingsLayout:invalidateLayout()
            return section
        end
    end
    Logging.warning(KurvenBlick.LOG .. "No sectionHeader template found")
    return nil
end

function KurvenBlickSettings.erstelleAuswahl(page, id, label, tooltip, texte, callbackName)
    if page == nil or page.multiVolumeVoiceBox == nil then
        Logging.warning(KurvenBlick.LOG .. "multiVolumeVoiceBox template not found")
        return nil
    end
    local box = page.multiVolumeVoiceBox:clone(page.generalSettingsLayout)
    KurvenBlickSettings.updateFocusIds(box)
    box.id = id .. "Box"

    local option = box.elements[1]
    if option == nil then
        return nil
    end
    option.id = id
    option.target = KurvenBlickSettings
    option:setCallback("onClickCallback", callbackName)
    option:setDisabled(false)
    -- FocusManager-Workaround aus ProductionSpeed: target.name = Name des Settings-Frames
    KurvenBlickSettings.name = page.name

    if box.elements[2] then
        box.elements[2]:setText(label)
    end
    if option.elements and option.elements[1] then
        option.elements[1]:setText(tooltip)
    end
    option:setTexts(texte)

    if page.controlsList then
        table.insert(page.controlsList, box)
    end
    page.generalSettingsLayout:invalidateLayout()
    return box
end

function KurvenBlickSettings.registriereFokus()
    FocusManager.setGui = Utils.appendedFunction(FocusManager.setGui, function(_, gui)
        for _, control in ipairs(KurvenBlickSettings.controls) do
            local needsLoad = control.focusId == nil
                or FocusManager.currentFocusData == nil
                or FocusManager.currentFocusData.idToElementMapping == nil
                or not FocusManager.currentFocusData.idToElementMapping[control.focusId]
            if needsLoad and FocusManager.loadElementFromCustomValues ~= nil then
                FocusManager:loadElementFromCustomValues(control, nil, nil, false, false)
            end
        end
        local page = KurvenBlickSettings.getPage()
        if page ~= nil and page.generalSettingsLayout ~= nil then
            page.generalSettingsLayout:invalidateLayout()
        end
    end)
end

function KurvenBlickSettings.getPage()
    if g_gui ~= nil and g_gui.screenControllers ~= nil and InGameMenu ~= nil and g_gui.screenControllers[InGameMenu] ~= nil then
        return g_gui.screenControllers[InGameMenu].pageSettings
    end
    return nil
end

-- ============================================================================
-- Aufbau
-- ============================================================================

function KurvenBlickSettings.init()
    if KurvenBlickSettings.initialisiert then return end
    local page = KurvenBlickSettings.getPage()
    if page == nil then
        Logging.warning(KurvenBlick.LOG .. "Settings page not available - no options added")
        return
    end

    KurvenBlickSettings.erstelleAbschnitt(page, t("kb_abschnitt"))

    local winkelTexte = {}
    for i, w in ipairs(KurvenBlickSettings.WINKEL) do winkelTexte[i] = string.format("%d°", w) end
    local traegeTexte = {}
    for i, v in ipairs(KurvenBlickSettings.TRAEGE) do traegeTexte[i] = string.format("%.1f s", v / 1000) end
    local zurueckTexte = {}
    for i, v in ipairs(KurvenBlickSettings.ZURUECK) do zurueckTexte[i] = string.format("%.1f s", v / 1000) end
    local tempoTexte = {}
    for i, v in ipairs(KurvenBlickSettings.TEMPO) do
        if v == 0 then
            tempoTexte[i] = t("kb_aus")
        else
            tempoTexte[i] = string.format("%d km/h", v)
        end
    end
    local schwenkTexte = {}
    for i, v in ipairs(KurvenBlickSettings.SCHWENK) do
        if v == 0 then
            schwenkTexte[i] = t("kb_aus")
        else
            schwenkTexte[i] = string.format("%d°/s", v)
        end
    end
    local schnellTexte = {}
    for i, v in ipairs(KurvenBlickSettings.SCHNELL) do schnellTexte[i] = string.format("%.1f s", v / 1000) end
    local seiteTexte = {}
    for i, v in ipairs(KurvenBlickSettings.SEITE) do
        if v == 0 then
            seiteTexte[i] = t("kb_aus")
        else
            seiteTexte[i] = string.format("%d°", v)
        end
    end

    local defs = {
        { "kbMitlenken", "kb_opt_mitlenken", "kb_tip_mitlenken", { t("kb_aus"), t("kb_an") },               "onMitlenken" },
        { "kbWinkel",    "kb_opt_winkel",    "kb_tip_winkel",    winkelTexte,                                 "onWinkel" },
        { "kbTraege",    "kb_opt_traege",    "kb_tip_traege",    traegeTexte,                                 "onTraege" },
        { "kbSchwenk",   "kb_opt_schwenk",   "kb_tip_schwenk",   schwenkTexte,                                "onSchwenk" },
        { "kbTempo",     "kb_opt_schnellab", "kb_tip_schnellab", tempoTexte,                                  "onSchnellAb" },
        { "kbSchnell",   "kb_opt_schnellzt", "kb_tip_schnellzt", schnellTexte,                                "onSchnellZeit" },
        { "kbRichtung",  "kb_opt_richtung",  "kb_tip_richtung",  { t("kb_normal"), t("kb_umgekehrt") },     "onRichtung" },
        { "kbZurueckM",  "kb_opt_zmodus",    "kb_tip_zmodus",    { t("kb_halten"), t("kb_umschalten") },     "onZurueckModus" },
        { "kbSeite",     "kb_opt_seite",     "kb_tip_seite",     seiteTexte,                                  "onSeite" },
        { "kbSeiteM",    "kb_opt_smodus",    "kb_tip_smodus",    { t("kb_halten"), t("kb_umschalten") },     "onSeiteModus" },
        { "kbZurueckT",  "kb_opt_ztempo",    "kb_tip_ztempo",    zurueckTexte,                                "onZurueckTempo" }
    }
    for _, d in ipairs(defs) do
        local box = KurvenBlickSettings.erstelleAuswahl(page, d[1], t(d[2]), t(d[3]), d[4], d[5])
        if box ~= nil then
            box.kbKey = d[1]
            table.insert(KurvenBlickSettings.controls, box)
        end
    end

    KurvenBlickSettings.registriereFokus()
    InGameMenuSettingsFrame.onFrameOpen = Utils.appendedFunction(InGameMenuSettingsFrame.onFrameOpen, KurvenBlickSettings.befuellen)
    KurvenBlickSettings.befuellen()

    KurvenBlickSettings.initialisiert = true
    Logging.info(KurvenBlick.LOG .. "%d options added to the settings menu", #KurvenBlickSettings.controls)
end

function KurvenBlickSettings.befuellen()
    local e = KurvenBlick.einst
    local zustand = {
        kbMitlenken = KurvenBlick.aktiv and 2 or 1,
        kbWinkel    = naechsterIndex(KurvenBlickSettings.WINKEL, e.maxWinkelGrad),
        kbTraege    = naechsterIndex(KurvenBlickSettings.TRAEGE, e.lenkZeitMs),
        kbSchwenk   = naechsterIndex(KurvenBlickSettings.SCHWENK, e.schwenkMaxGradS),
        kbTempo     = naechsterIndex(KurvenBlickSettings.TEMPO, e.schnellAbKmh),
        kbSchnell   = naechsterIndex(KurvenBlickSettings.SCHNELL, e.schnellZeitMs),
        kbZurueckM  = e.zurueckHalten and 1 or 2,
        kbSeite     = naechsterIndex(KurvenBlickSettings.SEITE, e.seitWinkelGrad),
        kbSeiteM    = e.seitHalten and 1 or 2,
        kbZurueckT  = naechsterIndex(KurvenBlickSettings.ZURUECK, e.zurueckZeitMs),
        kbRichtung  = e.invertieren and 2 or 1
    }
    for _, box in ipairs(KurvenBlickSettings.controls) do
        if box.kbKey ~= nil and zustand[box.kbKey] ~= nil and box.elements ~= nil and box.elements[1] ~= nil then
            box.elements[1]:setState(zustand[box.kbKey])
        end
    end
end

-- ============================================================================
-- Callbacks: sofort wirksam + speichern
-- ============================================================================

function KurvenBlickSettings:onMitlenken(state)
    KurvenBlick.aktiv = (state == 2)
    KurvenBlick.einst.mitlenken = KurvenBlick.aktiv
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onWinkel(state)
    KurvenBlick.einst.maxWinkelGrad = KurvenBlickSettings.WINKEL[state] or KurvenBlick.einst.maxWinkelGrad
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onTraege(state)
    KurvenBlick.einst.lenkZeitMs = KurvenBlickSettings.TRAEGE[state] or KurvenBlick.einst.lenkZeitMs
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onSchwenk(state)
    KurvenBlick.einst.schwenkMaxGradS = KurvenBlickSettings.SCHWENK[state] or KurvenBlick.einst.schwenkMaxGradS
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onSchnellAb(state)
    KurvenBlick.einst.schnellAbKmh = KurvenBlickSettings.TEMPO[state] or KurvenBlick.einst.schnellAbKmh
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onSchnellZeit(state)
    KurvenBlick.einst.schnellZeitMs = KurvenBlickSettings.SCHNELL[state] or KurvenBlick.einst.schnellZeitMs
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onZurueckModus(state)
    KurvenBlick.einst.zurueckHalten = (state == 1)
    KurvenBlick.blickZuruecksetzen()
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onSeite(state)
    KurvenBlick.einst.seitWinkelGrad = KurvenBlickSettings.SEITE[state] or KurvenBlick.einst.seitWinkelGrad
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onSeiteModus(state)
    KurvenBlick.einst.seitHalten = (state == 1)
    KurvenBlick.blickZuruecksetzen()
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onZurueckTempo(state)
    KurvenBlick.einst.zurueckZeitMs = KurvenBlickSettings.ZURUECK[state] or KurvenBlick.einst.zurueckZeitMs
    KurvenBlick.speichereEinstellungen()
end

function KurvenBlickSettings:onRichtung(state)
    KurvenBlick.einst.invertieren = (state == 2)
    KurvenBlick.speichereEinstellungen()
end

-- Regler erst anlegen, wenn der eigene Spieler in der Welt ist (Muster ProductionSpeed).
-- Auf dem Dedicated Server gibt es keinen eigenen Spieler -> dort passiert nichts.
if g_messageCenter ~= nil and MessageType ~= nil and MessageType.OWN_PLAYER_ENTERED ~= nil then
    g_messageCenter:subscribeOneshot(MessageType.OWN_PLAYER_ENTERED, KurvenBlickSettings.init, nil)
end
