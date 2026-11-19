--
-- KurvenBlickSpec (Mod FS25_CurveView)
--
-- Fahrzeug-Spezialisierung nur fuer die Tasten:
--   KB_ZURUECK     nach hinten schauen (halten oder umschalten, siehe Einstellungen)
--   KB_LINKS       Seitenblick nach links
--   KB_RECHTS      Seitenblick nach rechts
--   KB_MITLENKEN   Mitlenken der Kamera an/aus
-- Die Tasten gibt es nur, solange man im Fahrzeug sitzt.
--
-- Autor: OGW
--

KurvenBlickSpec = {}

function KurvenBlickSpec.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(Enterable, specializations)
end

function KurvenBlickSpec.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad",                 KurvenBlickSpec)
    SpecializationUtil.registerEventListener(vehicleType, "onRegisterActionEvents", KurvenBlickSpec)
end

function KurvenBlickSpec:onLoad(savegame)
    self.spec_kurvenBlick = { actionEvents = {} }
end

function KurvenBlickSpec:onRegisterActionEvents(isActiveForInput, isActiveForInputIgnoreSelection)
    if not self.isClient then
        return
    end
    local spec = self.spec_kurvenBlick
    if spec == nil then
        return
    end

    self:clearActionEventsTable(spec.actionEvents)

    -- Wer aussteigt, schaut nicht mehr nach hinten oder zur Seite
    if KurvenBlick.blickFahrzeug == self and not (self.getIsEntered ~= nil and self:getIsEntered()) then
        KurvenBlick.blickZuruecksetzen()
    end

    if not isActiveForInputIgnoreSelection then
        return
    end
    if self.getIsEntered == nil or not self:getIsEntered() then
        return
    end

    -- triggerUp + triggerDown: Druecken liefert inputValue 1, Loslassen 0 (Muster Motorized.actionEventSelectGear)
    local blickTasten = {
        { InputAction.KB_ZURUECK, KurvenBlickSpec.actionZurueck },
        { InputAction.KB_LINKS,   KurvenBlickSpec.actionLinks },
        { InputAction.KB_RECHTS,  KurvenBlickSpec.actionRechts }
    }
    for _, taste in ipairs(blickTasten) do
        if taste[1] ~= nil then
            local _, id = self:addActionEvent(spec.actionEvents, taste[1], self, taste[2], true, true, false, true, nil)
            if id ~= nil then
                g_inputBinding:setActionEventTextVisibility(id, false)
            end
        end
    end

    if InputAction.KB_MITLENKEN ~= nil then
        local _, id = self:addActionEvent(spec.actionEvents, InputAction.KB_MITLENKEN, self, KurvenBlickSpec.actionMitlenken, false, true, false, true, nil)
        if id ~= nil then
            g_inputBinding:setActionEventTextVisibility(id, false)
        end
    end
end

function KurvenBlickSpec.actionZurueck(self, actionName, inputValue, callbackState, isAnalog)
    KurvenBlick.blickTaste(self, "zurueck", inputValue == 1)
end

function KurvenBlickSpec.actionLinks(self, actionName, inputValue, callbackState, isAnalog)
    KurvenBlick.blickTaste(self, "links", inputValue == 1)
end

function KurvenBlickSpec.actionRechts(self, actionName, inputValue, callbackState, isAnalog)
    KurvenBlick.blickTaste(self, "rechts", inputValue == 1)
end

function KurvenBlickSpec.actionMitlenken(self, actionName, inputValue, callbackState, isAnalog)
    KurvenBlick.aktiv = not KurvenBlick.aktiv
    -- Hinweis wie im Grundspiel (Muster DogHouse: addIngameNotification mit INGAME_NOTIFICATION_OK)
    if g_currentMission ~= nil and g_currentMission.addIngameNotification ~= nil and FSBaseMission ~= nil then
        local key = "kb_mitlenken_aus"
        if KurvenBlick.aktiv then
            key = "kb_mitlenken_an"
        end
        g_currentMission:addIngameNotification(FSBaseMission.INGAME_NOTIFICATION_OK, g_i18n:getText(key))
    end
end
