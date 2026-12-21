#!/bin/bash
# Запускается один раз на каждом Маке. Двойной щелчок в Finder.
# Файл самостоятельный: его можно запустить до того, как реестр скачан.
# Общие настройки для скриптов. Папка со всеми заказами на каждом Маке:
BASE="$HOME/Заказы"
[ -d "$BASE/zakazy-reestr" ] || { [ -d "$HOME/Documents/Меркурий/Заказы/zakazy-reestr" ] && BASE="$HOME/Documents/Меркурий/Заказы"; }
OWNER="alexwaitzman"
TEMPLATE="zakaz-shablon"
REESTR="$BASE/zakazy-reestr"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

pauza() { echo; echo "Нажмите Enter, чтобы закрыть окно…"; read -r _; }

# Имена репозиториев заказов из первой колонки orders.md
spisok_zakazov() {
  grep '^|' "$REESTR/orders.md" | tail -n +3 | awk -F'|' '{gsub(/^[ \t]+|[ \t]+$/,"",$2); if ($2!="") print $2}'
}
echo "=== Настройка компьютера для заказов ==="

if ! xcode-select -p >/dev/null 2>&1; then
  echo "Нужен Git. Сейчас откроется окно установки от Apple: нажмите «Установить»,"
  echo "дождитесь конца и запустите этот файл ещё раз."
  xcode-select --install; pauza; exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "Нужна программа GitHub CLI (gh). Открываю страницу загрузки:"
  echo "скачайте файл, который заканчивается на macOS_universal.pkg, установите"
  echo "и запустите этот файл ещё раз."
  open "https://github.com/cli/cli/releases/latest"; pauza; exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
  echo "Вход в GitHub. Отвечайте так: GitHub.com → HTTPS → Yes → Login with a web browser."
  echo "Скопируйте 8-значный код, нажмите Enter, в браузере войдите как $OWNER и вставьте код."
  gh auth login --hostname github.com --git-protocol https --web || { pauza; exit 1; }
fi
gh auth setup-git

if [ -z "$(git config --global user.name)" ]; then
  read -r -p "Как подписывать вашу работу (например: Алекс или Гала): " IMYA
  git config --global user.name "$IMYA"
  git config --global user.email "$OWNER@users.noreply.github.com"
fi
git config --global pull.rebase true

mkdir -p "$BASE"
cd "$BASE" || exit 1
[ -d zakazy-reestr ] || gh repo clone "$OWNER/zakazy-reestr"
[ -d "$TEMPLATE" ] || gh repo clone "$OWNER/$TEMPLATE"
chmod +x zakazy-reestr/*.command zakazy-reestr/.claude/sync.sh "$TEMPLATE/.claude/sync.sh" 2>/dev/null

for r in $(spisok_zakazov); do
  [ -d "$r" ] || gh repo clone "$OWNER/$r"
done

echo
echo "Готово. Все заказы лежат в: $BASE"
open "$BASE"
pauza
