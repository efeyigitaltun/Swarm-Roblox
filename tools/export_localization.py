"""Roblox LocalizationTable CSV'si üretir (Creator Hub > Localization > Upload CSV).

Sütunlar Roblox biçiminde: Key, Source (İngilizce), Context, Example, sonra her dil kodu.
Oyun metinleri kendi çevirisini kodla (Text.Get) yapar; bu tablo Roblox'un dil ayarlarında
Türkçenin desteklendiğini göstermek ve çevirmen araçlarında düzenlemek içindir. Yüklerken
"Automatic text capture" kapalı tutulmalı (anahtarlar zaten tabloda).

Kullanım: python tools/export_localization.py [src] [çıktı.csv]
"""
import csv
import os
import re
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else "src"
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join("localization", "Swarm.csv")
LOC = os.path.join(ROOT, "shared", "Localization")
ENTRY = re.compile(r'\[\s*"([^"]+)"\s*\]\s*=\s*"((?:[^"\\]|\\.)*)"')
ROBLOX_CODES = {"tr": "tr"}


def unescape(text):
    return text.replace("\\n", "\n").replace('\\"', '"').replace("\\\\", "\\")


def load(folder):
    entries = {}
    for name in sorted(os.listdir(folder)):
        if name.endswith(".luau") and name != "init.luau":
            with open(os.path.join(folder, name), encoding="utf-8") as f:
                for key, text in ENTRY.findall(f.read()):
                    entries[key] = unescape(text)
    return entries


def main():
    source = load(os.path.join(LOC, "Strings"))
    folder = os.path.join(LOC, "Translations")
    languages = sorted(d for d in os.listdir(folder) if os.path.isdir(os.path.join(folder, d)))
    translations = {lang: load(os.path.join(folder, lang)) for lang in languages}
    os.makedirs(os.path.dirname(OUT) or ".", exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["Key", "Source", "Context", "Example"] + [ROBLOX_CODES.get(l, l) for l in languages])
        for key in sorted(source):
            writer.writerow([key, source[key], "", ""] + [translations[l].get(key, "") for l in languages])
    print(f"{OUT}: {len(source)} anahtar, diller: en, {', '.join(languages)}")


if __name__ == "__main__":
    main()
