#!/bin/bash
# Отправляет на GitHub всё, что изменилось во всех заказах. Удобно в конце дня.
source "$(dirname "$0")/_obshchee.sh"
cd "$BASE" || exit 1
for d in zakazy-reestr $(spisok_zakazov); do
  [ -d "$d/.git" ] || continue
  (
    cd "$d"
    git add -A
    git diff --cached --quiet || git commit -q -m "Сохранение: $(git config user.name), $(date '+%Y-%m-%d %H:%M')"
    git pull -q --rebase --autostash && git push -q 2>/dev/null && echo "✓ $d" || echo "✗ $d: не отправился, спросите Claude в этой папке"
  )
done
[ "$1" = "--tiho" ] || pauza
