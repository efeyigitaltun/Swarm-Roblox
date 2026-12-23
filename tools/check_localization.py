"""Lokalizasyon kontrolü (CI): her ikinci dilin anahtarları ana dille (İngilizce) aynı mı,
{n} yer tutucuları uyuşuyor mu, kodda kullanılan sabit anahtarlar tanımlı mı.

Kullanım: python tools/check_localization.py [src]
Çıkış kodu 1 = sorun var.
"""
import os
import re
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else "src"
LOC = os.path.join(ROOT, "shared", "Localization")
ENTRY = re.compile(r'\[\s*"([^"]+)"\s*\]\s*=\s*"((?:[^"\\]|\\.)*)"')
PLACEHOLDER = re.compile(r"\{(\d+)\}")


def load(folder):
    entries = {}
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".luau") or name == "init.luau":
            continue
        with open(os.path.join(folder, name), encoding="utf-8") as f:
            for key, text in ENTRY.findall(f.read()):
                if key in entries:
                    print(f"{folder}: '{key}' iki kez tanımlı")
                    entries["__dup__"] = True
                entries[key] = text
    return entries


def main():
    problems = 0
    source = load(os.path.join(LOC, "Strings"))
    translations = os.path.join(LOC, "Translations")
    for lang in sorted(os.listdir(translations)):
        folder = os.path.join(translations, lang)
        if not os.path.isdir(folder):
            continue
        target = load(folder)
        for key in sorted(set(source) - set(target)):
            print(f"[{lang}] eksik çeviri: {key}")
            problems += 1
        for key in sorted(set(target) - set(source)):
            print(f"[{lang}] İngilizcede olmayan anahtar: {key}")
            problems += 1
        for key in sorted(set(source) & set(target)):
            if set(PLACEHOLDER.findall(source[key])) != set(PLACEHOLDER.findall(target[key])):
                print(f"[{lang}] yer tutucular uyuşmuyor: {key}")
                problems += 1
    # Kodda geçen sabit anahtarlar ("UI.Xxx.Yyy" gibi) tanımlı mı.
    literal = re.compile(r'Text\.(?:Get|Format|GetFor|FormatFor)\(\s*(?:player,\s*)?"([A-Za-z]+\.[A-Za-z0-9.]+)"')
    for base, _, files in os.walk(ROOT):
        for name in files:
            if name.endswith(".luau"):
                path = os.path.join(base, name)
                with open(path, encoding="utf-8") as f:
                    for key in literal.findall(f.read()):
                        if key not in source:
                            print(f"{path}: tanımsız anahtar {key}")
                            problems += 1
    # Her Soul'un pasifi ve varsa Q / ultisi için açıklama metni (Util/SoulInfo) var mı.
    souls = os.path.join(ROOT, "shared", "Config", "Souls")
    for name in sorted(os.listdir(souls)):
        if name.startswith("_") or not name.endswith(".luau"):
            continue
        with open(os.path.join(souls, name), encoding="utf-8") as f:
            text = f.read()
        prefix = re.search(r'DescriptionKey = "([^"]+)"', text)
        if not prefix:
            continue
        for part in ("Passive", "Skill", "Ultimate"):
            needed = part == "Passive" or re.search(rf"^\t{part} = \{{", text, re.M)
            if needed and f"{prefix.group(1)}.{part}" not in source:
                print(f"{name}: açıklama metni eksik: {prefix.group(1)}.{part}")
                problems += 1
    if problems:
        print(f"{problems} lokalizasyon sorunu")
        return 1
    print(f"Lokalizasyon tamam: {len(source)} anahtar")
    return 0


if __name__ == "__main__":
    sys.exit(main())
