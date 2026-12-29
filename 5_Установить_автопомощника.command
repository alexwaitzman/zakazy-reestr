#!/bin/bash
# Один раз на каждом Маке. Переносит папку заказов в ~/Заказы (фоновые программы не могут
# работать в «Документах») и включает помощника: раз в 10 минут он сам скачивает новые заказы
# и заполняет в них бриф через Claude Code.
OLD="$HOME/Documents/Меркурий/Заказы"; NEW="$HOME/Заказы"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
pauza() { echo; echo "Нажмите Enter, чтобы закрыть окно…"; read -r _; }

echo "Закройте сессии Claude Code, открытые в папках заказов, и нажмите Enter."
read -r _
if [ -d "$OLD/zakazy-reestr" ] && [ ! -e "$NEW" ]; then
  mv "$OLD" "$NEW" && echo "✓ Папка заказов перенесена в $NEW"
elif [ -d "$NEW/zakazy-reestr" ]; then
  echo "✓ Папка заказов уже в $NEW"
else
  echo "Папка заказов не найдена. Сначала запустите 1_Первая_настройка.command."; pauza; exit 1
fi
command -v claude >/dev/null 2>&1 || [ -x "$HOME/.local/bin/claude" ] || [ -x "$HOME/.claude/local/claude" ] \
  || echo "Внимание: команда claude не найдена. Помощник будет скачивать заказы, но бриф не заполнит."

# уже существующие заказы помощник заполнять не будет: только новые
mkdir -p "$NEW/.pomoshnik"
for d in "$NEW"/*/; do
  n=$(basename "$d")
  case "$n" in zakazy-reestr|zakaz-shablon) continue;; esac
  [ -d "$d/.git" ] && touch "$NEW/.pomoshnik/$n.nachat"
done
# брифы должен заполнять только ОДИН Мак, иначе два помощника будут делать одну работу
mkdir -p "$NEW/.pomoshnik"
echo "Заполнять брифы новых заказов на ЭТОМ Маке? Да: основной компьютер. Нет: второй компьютер, он будет только скачивать заказы."
read -r -p "Заполнять брифы здесь? [Д/н]: " ANS
case "$ANS" in n|N|н|Н|нет|Нет) touch "$NEW/.pomoshnik/BRIEF_OFF"; echo "✓ Этот Мак только скачивает заказы";; *) rm -f "$NEW/.pomoshnik/BRIEF_OFF"; echo "✓ Этот Мак заполняет брифы";; esac
chmod +x "$NEW/zakazy-reestr/"*.command "$NEW/zakazy-reestr/avtopomoshnik.sh" 2>/dev/null
PLIST="$HOME/Library/LaunchAgents/com.klikstar.zakazy.plist"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.klikstar.zakazy</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$NEW/zakazy-reestr/avtopomoshnik.sh</string></array>
  <key>StartInterval</key><integer>600</integer>
  <key>RunAtLoad</key><true/>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/zakazy-pomoshnik.err</string>
</dict></plist>
PL
launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null
launchctl bootstrap "gui/$(id -u)" "$PLIST" && echo "✓ Помощник включён: проверяет GitHub раз в 10 минут"
echo "Журнал: ~/Library/Logs/zakazy-pomoshnik.log"
open "$NEW"
pauza
