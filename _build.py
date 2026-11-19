"""Build FS25_CurveView (Quellordner Codex/KurvenBlick).

Zeichnet das Mod-Icon auf dem GIANTS-ModIcon-Template (512x512 DXT1 ohne
Mipmaps), prueft modDesc.xml und packt die ZIP. Die ZIP bleibt in diesem
Ordner und wird NICHT in den Mods-Ordner kopiert - das macht der Nutzer selbst.
"""

import os
import struct
import xml.dom.minidom
import zipfile

from PIL import Image, ImageDraw, ImageFilter

os.chdir(os.path.dirname(os.path.abspath(__file__)))

MOD_NAME = "FS25_CurveView"
ICON = "icon_CurveView.dds"
# FS25-ModHub-Hintergrund (dunkel), NICHT das alte FS19-Template - GIANTS-Beanstandung 05.10.2026
TEMPLATE = r"C:\Users\Admin\Downloads\FS25_ModHub_BG512.png"
DATEIEN = [
    "modDesc.xml",
    "KurvenBlickMain.lua",
    "KurvenBlickSpec.lua",
    "KurvenBlickSettings.lua",
    ICON,
]

# --- Icon: Lenkrad mit Blickpfeil in die Kurve, auf dem FS25-ModHub-Hintergrund
# Dunkler Grund -> helles Motiv.
SIZE = 512
F = 2  # in doppelter Aufloesung zeichnen, dann glatt verkleinern
HELL = (232, 236, 240, 255)
GELB = (250, 180, 40, 255)


def motiv():
    ebene = Image.new("RGBA", (SIZE * F, SIZE * F), (0, 0, 0, 0))
    d = ImageDraw.Draw(ebene)

    def p(*w):
        return [v * F for v in w]

    # Blickbogen von oben nach rechts, Pfeilspitze am Ende
    d.arc(p(96, 60, 416, 380), start=215, end=318, fill=GELB, width=26 * F)
    d.polygon(p(392, 88, 452, 150, 368, 170), fill=GELB)
    # Lenkrad
    d.ellipse(p(116, 196, 396, 476), outline=HELL, width=32 * F)
    d.ellipse(p(226, 306, 286, 366), fill=HELL)
    d.line(p(256, 336, 128, 316), fill=HELL, width=26 * F)
    d.line(p(256, 336, 384, 316), fill=HELL, width=26 * F)
    d.line(p(256, 336, 256, 464), fill=HELL, width=26 * F)
    return ebene


grund = Image.open(TEMPLATE).convert("RGBA").resize((SIZE * F, SIZE * F), Image.LANCZOS)
m = motiv()
schatten = Image.new("RGBA", m.size, (0, 0, 0, 0))
schatten.putalpha(m.split()[3].point(lambda a: int(a * 0.55)))
schatten = schatten.filter(ImageFilter.GaussianBlur(10 * F))
versatz = Image.new("RGBA", m.size, (0, 0, 0, 0))
versatz.paste(schatten, (6 * F, 8 * F))
bild = Image.alpha_composite(Image.alpha_composite(grund, versatz), m)
bild = bild.resize((SIZE, SIZE), Image.LANCZOS).convert("RGB")
bild.save("_icon_vorschau.png")  # nur Kontrollbild, kommt nicht in die ZIP

tmp = ICON + ".tmp"
bild.save(tmp, format="DDS", pixel_format="DXT1")
with open(tmp, "rb") as f:
    daten = bytearray(f.read())
os.remove(tmp)

# DDS-Header auf TestRunner-Vorgabe (512x512 DXT1, keine Mipmaps)
daten = daten[: 128 + 131072]
struct.pack_into("<I", daten, 8, 0xA1007)
struct.pack_into("<I", daten, 28, 1)
struct.pack_into("<I", daten, 108, 0x1000)
struct.pack_into("<I", daten, 112, 0)

with open(ICON, "wb") as f:
    f.write(daten)

assert os.path.getsize(ICON) == 131200
print("Icon:", ICON, os.path.getsize(ICON), "Bytes")

# --- modDesc pruefen ---------------------------------------------------------
dom = xml.dom.minidom.parse("modDesc.xml")
assert dom.documentElement.getAttribute("descVersion") == "113"

quellen = [k.getAttribute("filename") for k in dom.getElementsByTagName("sourceFile")]
quellen += [k.getAttribute("filename") for k in dom.getElementsByTagName("specialization")]
for q in quellen:
    assert os.path.exists(q), "fehlt: %s" % q

aktionen = [a.getAttribute("name") for a in dom.getElementsByTagName("action")]
texte = {}
for t in dom.getElementsByTagName("text"):
    if t.getAttribute("name"):
        texte[t.getAttribute("name")] = t
for a in aktionen:
    assert "input_" + a in texte, "kein Text fuer Aktion %s" % a

# jeder l10n-Text braucht en, de und fr
for name, t in texte.items():
    sprachen = {k.tagName for k in t.childNodes if k.nodeType == k.ELEMENT_NODE}
    assert {"en", "de", "fr"} <= sprachen, "Sprache fehlt bei %s: %s" % (name, sprachen)

# jeder $l10n_-Verweis in der Hilfe muss existieren
for el in dom.getElementsByTagName("helpLines")[0].getElementsByTagName("*"):
    for attr in ("title", "text"):
        wert = el.getAttribute(attr)
        if wert.startswith("$l10n_"):
            assert wert[6:] in texte, "Hilfe-Text fehlt: %s" % wert

print("modDesc.xml ok:", len(quellen), "Skripte,", len(aktionen), "Aktionen,", len(texte), "Texte")

# --- ZIP ---------------------------------------------------------------------
zip_name = MOD_NAME + ".zip"
if os.path.exists(zip_name):
    os.remove(zip_name)

with zipfile.ZipFile(zip_name, "w", zipfile.ZIP_DEFLATED) as z:
    for fn in DATEIEN:
        z.write(fn, fn)

print("ZIP:", zip_name, os.path.getsize(zip_name), "Bytes")
with zipfile.ZipFile(zip_name) as z:
    for i in z.namelist():
        print("  ", i)
