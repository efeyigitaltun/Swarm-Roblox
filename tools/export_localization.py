"""Roblox LocalizationTable CSV'si üretir (Creator Hub > Localization > Upload CSV).

Sütunlar Roblox biçiminde: Key, Source (İngilizce), Context, Example, sonra her dil kodu.
Oyun metinleri kendi çevirisini kodla (Text.Get) yapar; bu tablo Roblox'un dil ayarlarında
Türkçenin desteklendiğini göstermek ve çevirmen araçlarında düzenlemek içindir. Yüklerken
"Automatic text capture" kapalı tutulmalı (anahtarlar zaten tabloda).

Kullanım: python tools/export_localization.py [--check] [src] [çıktı.csv]

--check: dosyaya yazmaz; mevcut CSV kaynakla aynı değilse hata verir (CI bunu çalıştırır).
Lokalizasyon metni ekleyen/değiştiren her PR CSV'yi de yeniden üretip eklemeli.
"""
import csv
import io
import os
import re
import sys

ARGS = [a for a in sys.argv[1:] if a != "--check"]
CHECK = "--check" in sys.argv[1:]
ROOT = ARGS[0] if len(ARGS) > 0 else "src"
OUT = ARGS[1] if len(ARGS) > 1 else os.path.join("localization", "Swarm.csv")
LOC = os.path.join(ROOT, "shared", "Localization")
ENTRY = re.compile(r'\[\s*"([^"]+)"\s*\]\s*=\s*"((?:[^"\\]|\\.)*)"')
ROBLOX_CODES = {"tr": "tr"}


def unescape(text):
    return text.replace("\\n", "\n").replace('\\"', '"').replace("\\\\", "\\")


# Kod {0}'dan sayar (Text.Format); Roblox tablosu numaralı parametreleri {1}'den ister,
# {0} "Parameter index out of range" uyarısı verir. CSV'de numaralar bir kaydırılır.
PARAM = re.compile(r"\{(\d+)\}")


def roblox_params(text):
    return PARAM.sub(lambda m: "{" + str(int(m.group(1)) + 1) + "}", text)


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
    buffer = io.StringIO()
    # Satır sonu LF: repo .gitattributes eol=lf; CRLF yazınca her üretimde tüm dosya değişmiş görünür.
    writer = csv.writer(buffer, lineterminator="\n")
    writer.writerow(["Key", "Source", "Context", "Example"] + [ROBLOX_CODES.get(l, l) for l in languages])
    for key in sorted(source):
        row = [source[key]] + [translations[l].get(key, "") for l in languages]
        row = [roblox_params(text) for text in row]
        writer.writerow([key, row[0], "", ""] + row[1:])
    content = buffer.getvalue()

    if CHECK:
        current = ""
        if os.path.exists(OUT):
            with open(OUT, encoding="utf-8", newline="") as f:
                current = f.read().replace("\r\n", "\n")
        if current != content:
            old_keys = {row[0] for row in csv.reader(io.StringIO(current))}
            new_keys = {row[0] for row in csv.reader(io.StringIO(content))}
            print(f"{OUT} güncel değil: {len(new_keys - old_keys)} eksik, {len(old_keys - new_keys)} fazla anahtar.")
            print("Düzeltmek için: python tools/export_localization.py ve CSV'yi PR'a ekleyin.")
            sys.exit(1)
        print(f"{OUT}: güncel ({len(source)} anahtar)")
        return

    os.makedirs(os.path.dirname(OUT) or ".", exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="") as f:
        f.write(content)
    print(f"{OUT}: {len(source)} anahtar, diller: en, {', '.join(languages)}")


if __name__ == "__main__":
    main()
