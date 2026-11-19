--
-- KurvenBlickMain (Mod FS25_CurveView)
--
-- Innenkamera schaut beim Lenken in die Kurve und per Taste nach hinten
-- oder zur Seite. Wirkt nur in der Innenansicht (Kamera mit isInside) des
-- Fahrzeugs, in dem man sitzt. Reine Kamera-Mod: alles laeuft lokal beim
-- Spieler, im Multiplayer wird nichts uebertragen.
--
-- Technik: Der Versatz wird in VehicleCamera:updateRotateNodeRotation nur fuer
-- das Setzen der Drehung auf rotY aufgeschlagen und danach wieder abgezogen.
-- Die eigene Mausdrehung des Spielers (rotY) bleibt dadurch unberuehrt.
--
-- Autor: OGW
--

KurvenBlick = {}
KurvenBlick.MOD_NAME  = g_currentModName
KurvenBlick.SPEC_NAME = "kurvenBlick"
KurvenBlick.LOG       = "[CurveView] "
KurvenBlick.SETTINGS_DIR  = g_currentModSettingsDirectory
KurvenBlick.SETTINGS_FILE = "FS25_CurveView.xml"
-- Stand der Einstellungsdatei. 2: weichere Standardwerte fuer Mitlenken und Blicktasten;
-- aeltere Dateien bekommen diese beiden Werte einmalig neu.
KurvenBlick.SETTINGS_VERSION = 2

-- Einstellungen (werden aus modSettings/FS25_CurveView.xml ueberschrieben)
KurvenBlick.einst = {
    mitlenken      = true,   -- Kamera lenkt mit
    maxWinkelGrad  = 25,     -- Blickwinkel bei vollem Lenkeinschlag
    lenkZeitMs     = 500,    -- Traegheit beim Mitlenken (hoeher = weicher)
    schwenkMaxGradS = 30,    -- hoechstes Schwenktempo beim Mitlenken in Grad/s (0 = unbegrenzt)
    schnellAbKmh   = 20,     -- ab diesem Tempo lenkt die Kamera traeger mit (0 = aus)
    schnellZeitMs  = 1500,   -- Traegheit beim Mitlenken oberhalb von schnellAbKmh
    zurueckZeitMs  = 500,    -- Traegheit beim Umdrehen nach hinten / zur Seite
    zurueckHalten  = true,   -- true: nur solange Taste gedrueckt; false: Taste schaltet um
    seitWinkelGrad = 90,     -- Seitenblick links/rechts (0 = aus)
    seitHalten     = true,   -- wie zurueckHalten, fuer die Seitenblick-Tasten
    invertieren    = false   -- falls die Kamera in die falsche Richtung schaut
}

-- Blick per Taste: nil, "zurueck", "links" oder "rechts".
-- Gilt nur fuer das Fahrzeug, in dem die Taste gedrueckt wurde.
KurvenBlick.blick = nil
KurvenBlick.blickFahrzeug = nil

-- ============================================================================
-- Einstellungen laden / Vorlage anlegen
-- ============================================================================

function KurvenBlick.speichereEinstellungen()
    if KurvenBlick.SETTINGS_DIR == nil then
        return
    end
    local pfad = KurvenBlick.SETTINGS_DIR .. KurvenBlick.SETTINGS_FILE
    local e = KurvenBlick.einst
    local root = "curveView"
    createFolder(KurvenBlick.SETTINGS_DIR)
    local xf = createXMLFile("curveViewSettings", pfad, root)
    if xf == nil or xf == 0 then
        return
    end
    setXMLString(xf, root .. ".hint", "Also adjustable in game: ESC - Settings - General - Curve View")
    setXMLInt(xf,   root .. ".version",        KurvenBlick.SETTINGS_VERSION)
    setXMLBool(xf,  root .. ".mitlenken",      e.mitlenken)
    setXMLInt(xf,   root .. ".maxWinkelGrad",  e.maxWinkelGrad)
    setXMLInt(xf,   root .. ".lenkZeitMs",     e.lenkZeitMs)
    setXMLInt(xf,   root .. ".schwenkMaxGradS", e.schwenkMaxGradS)
    setXMLInt(xf,   root .. ".schnellAbKmh",   e.schnellAbKmh)
    setXMLInt(xf,   root .. ".schnellZeitMs",  e.schnellZeitMs)
    setXMLInt(xf,   root .. ".zurueckZeitMs",  e.zurueckZeitMs)
    setXMLBool(xf,  root .. ".zurueckHalten",  e.zurueckHalten)
    setXMLInt(xf,   root .. ".seitWinkelGrad", e.seitWinkelGrad)
    setXMLBool(xf,  root .. ".seitHalten",     e.seitHalten)
    setXMLBool(xf,  root .. ".invertieren",    e.invertieren)
    saveXMLFile(xf)
    delete(xf)
end

function KurvenBlick.ladeEinstellungen()
    if KurvenBlick.SETTINGS_DIR == nil then
        return
    end
    local pfad = KurvenBlick.SETTINGS_DIR .. KurvenBlick.SETTINGS_FILE
    local e = KurvenBlick.einst
    local root = "curveView"

    if not fileExists(pfad) then
        KurvenBlick.speichereEinstellungen()
        Logging.info(KurvenBlick.LOG .. "Settings file created: %s", pfad)
        return
    end

    local xf = loadXMLFile("curveViewSettings", pfad)
    if xf == nil or xf == 0 then
        return
    end
    local function b(k, alt) local v = getXMLBool(xf, root .. "." .. k); if v == nil then return alt end; return v end
    local function i(k, alt, lo, hi)
        local v = getXMLInt(xf, root .. "." .. k)
        if v == nil then return alt end
        return math.max(lo, math.min(hi, v))
    end
    local version = getXMLInt(xf, root .. ".version") or 1
    local veraltet = version < KurvenBlick.SETTINGS_VERSION

    e.mitlenken      = b("mitlenken", e.mitlenken)
    e.maxWinkelGrad  = i("maxWinkelGrad", e.maxWinkelGrad, 0, 90)
    if not veraltet then
        e.lenkZeitMs    = i("lenkZeitMs", e.lenkZeitMs, 20, 3000)
        e.zurueckZeitMs = i("zurueckZeitMs", e.zurueckZeitMs, 20, 3000)
    end
    e.schwenkMaxGradS = i("schwenkMaxGradS", e.schwenkMaxGradS, 0, 360)
    e.schnellAbKmh   = i("schnellAbKmh", e.schnellAbKmh, 0, 80)
    e.schnellZeitMs  = i("schnellZeitMs", e.schnellZeitMs, 20, 6000)
    e.zurueckHalten  = b("zurueckHalten", e.zurueckHalten)
    e.seitWinkelGrad = i("seitWinkelGrad", e.seitWinkelGrad, 0, 135)
    e.seitHalten     = b("seitHalten", e.seitHalten)
    e.invertieren    = b("invertieren", e.invertieren)
    delete(xf)
    if veraltet then
        KurvenBlick.speichereEinstellungen()
        Logging.info(KurvenBlick.LOG .. "Settings file updated to version %d (smoother defaults).", KurvenBlick.SETTINGS_VERSION)
    end
    Logging.info(KurvenBlick.LOG .. "Settings: steerAlong=%s maxAngle=%d slowerFrom=%d sideAngle=%d inverted=%s",
        tostring(e.mitlenken), e.maxWinkelGrad, e.schnellAbKmh, e.seitWinkelGrad, tostring(e.invertieren))
end

-- ============================================================================
-- Blick per Taste (nach hinten, links, rechts)
-- ============================================================================

-- art: "zurueck" / "links" / "rechts"; gedrueckt: true beim Druecken, false beim Loslassen
function KurvenBlick.blickTaste(fahrzeug, art, gedrueckt)
    local e = KurvenBlick.einst
    local halten = e.zurueckHalten
    if art ~= "zurueck" then
        if e.seitWinkelGrad <= 0 then
            return
        end
        halten = e.seitHalten
    end

    local aktuell = KurvenBlick.blick == art and KurvenBlick.blickFahrzeug == fahrzeug
    if halten then
        if gedrueckt then
            KurvenBlick.blick = art
        elseif aktuell then
            KurvenBlick.blick = nil
        else
            return
        end
    elseif gedrueckt then
        if aktuell then
            KurvenBlick.blick = nil
        else
            KurvenBlick.blick = art
        end
    else
        return
    end

    if KurvenBlick.blick ~= nil then
        KurvenBlick.blickFahrzeug = fahrzeug
    else
        KurvenBlick.blickFahrzeug = nil
    end
end

function KurvenBlick.blickZuruecksetzen()
    KurvenBlick.blick = nil
    KurvenBlick.blickFahrzeug = nil
end

-- ============================================================================
-- Lenkeinschlag -1 .. 1 (positiv = links)
-- ============================================================================

function KurvenBlick.lenkAnteil(vehicle)
    if vehicle == nil or vehicle.rotatedTime == nil then
        return 0
    end
    local rt = vehicle.rotatedTime
    if rt > 0 and vehicle.maxRotTime ~= nil and vehicle.maxRotTime > 0 then
        return math.min(rt / vehicle.maxRotTime, 1)
    elseif rt < 0 and vehicle.minRotTime ~= nil and vehicle.minRotTime < 0 then
        return -math.min(rt / vehicle.minRotTime, 1)
    end
    return 0
end

-- Traegheit fuers Mitlenken nach Tempo: bis 5 km/h unter der Schwelle normal,
-- bis 5 km/h darueber sanft uebergeblendet, darueber die traege Zeit.
function KurvenBlick.lenkZeit(vehicle)
    local e = KurvenBlick.einst
    local schwelle = e.schnellAbKmh
    if schwelle <= 0 or vehicle == nil or vehicle.getLastSpeed == nil then
        return e.lenkZeitMs
    end
    local tempo = math.abs(vehicle:getLastSpeed())
    local anteil = math.max(0, math.min(1, (tempo - (schwelle - 5)) / 10))
    return e.lenkZeitMs + (e.schnellZeitMs - e.lenkZeitMs) * anteil
end

-- ============================================================================
-- Kamera-Hooks
-- ============================================================================

-- Gedaempfte Feder (kritisch gedaempft, Verfahren wie "SmoothDamp"): faehrt sanft an,
-- gleitet und bremst sanft ab. Schnelles Hin-und-her-Lenken mittelt sich dadurch weg.
-- zeitMs = Glaettungszeit, maxRad = hoechstes Schwenktempo in rad/s (nil = unbegrenzt).
-- Liefert neuen Versatz und neue Geschwindigkeit.
function KurvenBlick.feder(ist, ziel, vel, zeitMs, maxRad, dt)
    local t = math.max(zeitMs, 20) / 1000
    local sek = math.max(dt, 0.1) / 1000
    local omega = 2 / t
    local x = omega * sek
    local abkling = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)

    local diff = ist - ziel
    if maxRad ~= nil and maxRad > 0 then
        local maxDiff = maxRad * t
        diff = math.max(-maxDiff, math.min(maxDiff, diff))
    end
    local zwischenZiel = ist - diff

    local temp = (vel + omega * diff) * sek
    local neuVel = (vel - omega * temp) * abkling
    local neu = zwischenZiel + (diff + temp) * abkling

    -- nicht ueber das Ziel hinausschwingen
    if (ziel - ist > 0) == (neu > ziel) then
        neu = ziel
        neuVel = 0
    end
    return neu, neuVel
end

function KurvenBlick.aktualisiere(cam, dt)
    if cam == nil or dt == nil then
        return
    end
    local e = KurvenBlick.einst
    local ziel = 0
    local zeit = e.lenkZeitMs
    local lenkMax = math.rad(e.maxWinkelGrad)
    -- Schwenktempo nur beim Mitlenken begrenzen, nicht bei den Blicktasten
    local maxRad = nil
    if e.schwenkMaxGradS > 0 then
        maxRad = math.rad(e.schwenkMaxGradS)
    end

    if cam.isInside and cam.isActivated and cam.vehicle ~= nil then
        local fzg = cam.vehicle
        local blick = nil
        if KurvenBlick.blickFahrzeug == fzg then
            blick = KurvenBlick.blick
        end

        if blick == "zurueck" then
            ziel = math.pi
            zeit = e.zurueckZeitMs
            maxRad = nil
        elseif blick == "links" and e.seitWinkelGrad > 0 then
            ziel = math.rad(e.seitWinkelGrad)
            zeit = e.zurueckZeitMs
            maxRad = nil
        elseif blick == "rechts" and e.seitWinkelGrad > 0 then
            ziel = -math.rad(e.seitWinkelGrad)
            zeit = e.zurueckZeitMs
            maxRad = nil
        elseif KurvenBlick.aktiv then
            local anteil = KurvenBlick.lenkAnteil(fzg)
            if e.invertieren then
                anteil = -anteil
            end
            ziel = anteil * lenkMax
            zeit = KurvenBlick.lenkZeit(fzg)
        end
        -- vom Blick nach hinten / zur Seite ebenso zuegig zurueck wie hin
        if cam.kb_off ~= nil and math.abs(cam.kb_off) > lenkMax + 0.05 then
            zeit = e.zurueckZeitMs
            maxRad = nil
        end
    end

    local neu, vel = KurvenBlick.feder(cam.kb_off or 0, ziel, cam.kb_vel or 0, zeit, maxRad, dt)
    if math.abs(neu) < 0.0001 and ziel == 0 then
        neu = 0
        vel = 0
    end
    cam.kb_off = neu
    cam.kb_vel = vel
end

function KurvenBlick.installiereHooks()
    if VehicleCamera == nil or VehicleCamera.update == nil or VehicleCamera.updateRotateNodeRotation == nil then
        Logging.error(KurvenBlick.LOG .. "VehicleCamera not found - mod stays inactive.")
        return
    end

    VehicleCamera.update = Utils.overwrittenFunction(VehicleCamera.update, function(cam, superFunc, dt, ...)
        KurvenBlick.aktualisiere(cam, dt)
        return superFunc(cam, dt, ...)
    end)

    VehicleCamera.updateRotateNodeRotation = Utils.overwrittenFunction(VehicleCamera.updateRotateNodeRotation, function(cam, superFunc, ...)
        local off = cam.kb_off
        if off == nil or off == 0 or not cam.isInside or cam.rotY == nil then
            return superFunc(cam, ...)
        end
        local origRotY = cam.rotY
        cam.rotY = origRotY + off
        superFunc(cam, ...)
        cam.rotY = origRotY
    end)

    -- Beim Wechsel der Kamera den Versatz verwerfen, damit die neue Ansicht gerade startet
    if VehicleCamera.onDeactivate ~= nil then
        VehicleCamera.onDeactivate = Utils.appendedFunction(VehicleCamera.onDeactivate, function(cam)
            cam.kb_off = 0
            cam.kb_vel = 0
        end)
    end
end

-- ============================================================================
-- Spezialisierung an alle Fahrzeugtypen haengen, in die man einsteigen kann
-- ============================================================================

function KurvenBlick.erweitereFahrzeugtypen(typeManager)
    if typeManager == nil or typeManager.typeName ~= "vehicle" then
        return
    end

    local vollerName = string.format("%s.%s", tostring(KurvenBlick.MOD_NAME), KurvenBlick.SPEC_NAME)
    local anzahl = 0

    for typeName, typeEntry in pairs(typeManager:getTypes()) do
        if typeEntry ~= nil and typeEntry.specializationsByName ~= nil then
            if typeEntry.specializationsByName["enterable"] ~= nil and typeEntry.specializationsByName[vollerName] == nil then
                if typeManager:addSpecialization(typeName, vollerName) then
                    anzahl = anzahl + 1
                end
            end
        end
    end

    Logging.info(KurvenBlick.LOG .. "Specialization added to %d vehicle types.", anzahl)
end

-- ============================================================================
-- Start
-- ============================================================================

KurvenBlick.aktiv = true
KurvenBlick.ladeEinstellungen()
KurvenBlick.aktiv = KurvenBlick.einst.mitlenken
KurvenBlick.installiereHooks()

if TypeManager ~= nil and TypeManager.validateTypes ~= nil then
    TypeManager.validateTypes = Utils.prependedFunction(TypeManager.validateTypes, KurvenBlick.erweitereFahrzeugtypen)
else
    Logging.error(KurvenBlick.LOG .. "TypeManager.validateTypes not found - keys unavailable.")
end
