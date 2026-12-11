"""Luau'da "(" ile başlayan satır, önceki satırın devamı (fonksiyon çağrısı) sayılır:

    x = a or b
    (foo :: Bar).Baz()      -- aslında: x = a or b(foo :: Bar).Baz()

Studio'da çalışmayan bir koldaysa hata yayınlanmış oyunda çıkar (RunController, PR 30).
Bu betik önceki satırı bir ifadeyle (ad, ")", "]", metin) biten ve "(" ile başlayan satırları bulur.
Düzeltme: değeri önce bir local'e atayın ya da satırın başına ";" koyun.
"""
import pathlib
import re
import sys

KEYWORDS = {"if", "elseif", "while", "until", "repeat", "end", "then", "do", "else", "return", "and", "or", "not", "in", "local", "function", "break", "continue"}
ENDS_EXPR = re.compile(r"""([A-Za-z_][A-Za-z0-9_]*|[)\]"'`])$""")

def strip_comment(line: str) -> str:
    # Basit: metin içindeki "--" nadir; yorum başlangıcını kes.
    idx = line.find("--")
    return line if idx < 0 else line[:idx]

problems = []
for path in pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "src").rglob("*.luau"):
    prev = ""
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = strip_comment(raw).strip()
        if not line:
            continue
        if line.startswith("(") and prev:
            match = ENDS_EXPR.search(prev)
            if match and match.group(1) not in KEYWORDS:
                problems.append(f"{path}:{number}: '(' ile başlayan satır önceki satırın çağrısı sayılır ({prev[-30:]!r})")
        # StyLua yukarıdaki durumu "a or (b)(" diye tek satıra çeker: ")(" ile biten satır da şüpheli.
        if line.endswith(")("):
            problems.append(f"{path}:{number}: ')(' ile biten satır: bir ifade çağrı olarak okunuyor olabilir")
        prev = line

for problem in problems:
    print(problem)
if problems:
    print("Düzeltme: değeri önce bir local'e atayın ya da satırın başına ';' koyun.")
    sys.exit(1)
print("Belirsiz çağrı yok")
