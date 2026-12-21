#!/bin/bash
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
