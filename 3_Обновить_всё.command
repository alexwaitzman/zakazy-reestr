#!/bin/bash
# Забирает с GitHub все свежие правки и скачивает заказы, созданные на другом компьютере.
source "$(dirname "$0")/_obshchee.sh"
cd "$REESTR" && git pull -q --rebase --autostash && echo "✓ реестр"
cd "$BASE" || exit 1
for r in $(spisok_zakazov); do
  if [ -d "$r/.git" ]; then
    (cd "$r" && git pull -q --rebase --autostash && echo "✓ $r") || echo "✗ $r: не обновился, спросите Claude в этой папке"
  else
    gh repo clone "$OWNER/$r" >/dev/null 2>&1 && echo "+ $r (скачан впервые)" || echo "✗ $r: не скачался"
  fi
done
[ "$1" = "--tiho" ] || pauza
