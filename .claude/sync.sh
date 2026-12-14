#!/bin/bash
# Синхронизация заказа с GitHub.
#   pull: в начале сессии Claude забирает свежие правки с другого компьютера
#   push: после каждого ответа Claude сохраняет изменения и отправляет на GitHub
# В облаке (claude.ai/code) ничего не делает: там Claude сам работает с веткой.
cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/..}" || exit 0
[ -n "$CLAUDE_CODE_REMOTE" ] && exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
git remote get-url origin >/dev/null 2>&1 || exit 0

case "$1" in
  pull)
    if ! git pull --rebase --autostash -q 2>/tmp/zakaz-sync.err; then
      echo "ВНИМАНИЕ: не удалось забрать свежие правки с GitHub. Скажи об этом пользователю."
      cat /tmp/zakaz-sync.err
    fi
    ;;
  push)
    branch=$(git rev-parse --abbrev-ref HEAD)
    [ "$branch" = "main" ] || exit 0
    git add -A
    if ! git diff --cached --quiet; then
      who=$(git config user.name)
      git commit -q -m "Автосохранение: ${who:-$(hostname -s)}, $(date '+%Y-%m-%d %H:%M')"
    fi
    git fetch -q origin 2>/dev/null
    if ! git rev-parse -q --verify origin/main >/dev/null || [ -n "$(git log origin/main..main --oneline)" ]; then
      git pull --rebase --autostash -q 2>/dev/null
      git push -q origin main 2>/dev/null || echo "Не удалось отправить изменения на GitHub (нет интернета или конфликт)." >&2
    fi
    ;;
esac
exit 0
