#!/bin/bash
# Создаёт репозиторий нового заказа из шаблона, скачивает его и добавляет строку в реестр.
source "$(dirname "$0")/_obshchee.sh"
cd "$REESTR" && git pull -q

echo "=== Новый заказ ==="
echo "Имя папки: латиницей, через дефис, клиент-задача. Например: itamar-lending"
read -r -p "Имя папки: " NAME
NAME=$(echo "$NAME" | tr '[:upper:]' '[:lower:]' | tr ' _' '--' | tr -cd 'a-z0-9-')
[ -z "$NAME" ] && { echo "Пустое имя."; pauza; exit 1; }
if [ -d "$BASE/$NAME" ] || gh repo view "$OWNER/$NAME" >/dev/null 2>&1; then
  echo "Заказ $NAME уже есть."; pauza; exit 1
fi
read -r -p "Клиент (как зовут / компания): " KLIENT
read -r -p "Что делаем (коротко): " CHTO
read -r -p "Кто ведёт (Алекс / Гала): " VEDET
read -r -p "Срок (например 2026-12-20, можно пусто): " SROK
read -r -p "Сумма в ₪ (можно пусто): " SUMMA

gh repo create "$OWNER/$NAME" --private --template "$OWNER/$TEMPLATE" \
  --description "Заказ: $KLIENT — $CHTO" || { pauza; exit 1; }
echo "Жду, пока GitHub соберёт репозиторий…"
for i in 1 2 3 4 5 6 7 8 9 10; do
  sleep 3
  gh repo clone "$OWNER/$NAME" "$BASE/$NAME" >/dev/null 2>&1 && [ -f "$BASE/$NAME/CLAUDE.md" ] && break
  rm -rf "${BASE:?}/$NAME"
done
[ -f "$BASE/$NAME/CLAUDE.md" ] || { echo "Не получилось скачать. Запустите «3_Обновить_всё» через минуту."; }

if [ -f "$BASE/$NAME/CLAUDE.md" ]; then
  cd "$BASE/$NAME"
  sed -i '' "s#<КЛИЕНТ>#$KLIENT#; s#<ЗАДАЧА>#$CHTO#; s#<Алекс / Гала>#$VEDET#; s#<дата>#$(date +%Y-%m-%d)#" CLAUDE.md
  git add -A && git commit -q -m "Новый заказ: $KLIENT" && git push -q
fi

cd "$REESTR"
echo "| $NAME | $KLIENT | $CHTO | $VEDET | бриф | $SROK | $SUMMA | нет | | |" >> orders.md
git add orders.md && git commit -q -m "Новый заказ: $NAME" && git push -q

echo
echo "Готово: $BASE/$NAME"
echo "Откройте эту папку в Claude Code и начните с брифа."
open "$BASE/$NAME"
pauza
