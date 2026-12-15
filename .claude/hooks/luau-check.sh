#!/usr/bin/env bash
# PostToolUse hook: Claude bir .luau/.lua dosyasını düzenleyince
# 1) StyLua ile formatlar, 2) Selene ile lint eder.
# Selene hata verirse çıktıyı Claude'a geri gönderir (exit 2) ki düzeltsin.
export PATH="$HOME/.rokit/bin:$PATH"

input="$(cat)"
file="$(printf '%s' "$input" | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
file="${file//\\//}"

case "$file" in
	*.luau | *.lua) ;;
	*) exit 0 ;;
esac
[ -f "$file" ] || exit 0

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

# Lokalizasyon metni değişince Creator Hub CSV'sini yeniden üret (CI eskiyse kırmızı yanar).
case "$file" in
	*/Localization/*)
		if command -v python >/dev/null 2>&1; then
			PYTHONIOENCODING=utf-8 python tools/export_localization.py >/dev/null 2>&1 || true
		fi
		;;
esac

if ! command -v stylua >/dev/null 2>&1 || ! command -v selene >/dev/null 2>&1; then
	echo "luau-check: stylua/selene bulunamadı, 'rokit install' çalıştırın." >&2
	exit 0
fi

stylua "$file" 2>&1 >/dev/null || true

if ! out="$(selene --display-style quiet "$file" 2>&1)"; then
	echo "Selene bu dosyada hata buldu, düzeltin: $file" >&2
	echo "$out" >&2
	exit 2
fi

# "(" ile başlayan satır önceki satırın çağrısı sayılır (yayınlanmış oyunda RunController'ı çökertti).
if command -v python >/dev/null 2>&1; then
	if ! out="$(PYTHONIOENCODING=utf-8 python tools/check_ambiguous_calls.py "$(dirname "$file")" 2>&1)"; then
		echo "$out" >&2
		exit 2
	fi
fi
exit 0
