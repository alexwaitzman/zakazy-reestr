#!/bin/bash
# Фоновый помощник заказов. Запускается сам раз в 10 минут (launchd).
#  1. забирает реестр и новые заказы с GitHub, обновляет все папки заказов;
#  2. для каждого НОВОГО заказа один раз запускает Claude Code без окна с задачей «начни»:
#     Claude заполняет бриф из материалов CRM и сохраняет на GitHub.
# Журнал: ~/Library/Logs/zakazy-pomoshnik.log
source "$(dirname "$0")/_obshchee.sh"
export PATH="$HOME/.local/bin:$HOME/.claude/local:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
LOG="$HOME/Library/Logs/zakazy-pomoshnik.log"
STATE="$BASE/.pomoshnik"; mkdir -p "$STATE"
log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }
# не запускаться дважды одновременно
LOCK="/tmp/zakazy-pomoshnik.lock"
if ! mkdir "$LOCK" 2>/dev/null; then
  [ -n "$(find "$LOCK" -maxdepth 0 -mmin +90 2>/dev/null)" ] && rmdir "$LOCK" 2>/dev/null
  exit 0
fi
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

command -v gh >/dev/null 2>&1 || { log "нет gh"; exit 0; }
gh auth status >/dev/null 2>&1 || { log "gh не вошёл в GitHub"; exit 0; }
cd "$REESTR" 2>/dev/null || { log "нет $REESTR"; exit 0; }
git pull -q --rebase --autostash 2>>"$LOG" || log "реестр не обновился"

CLAUDE_BIN=$(command -v claude)
for r in $(spisok_zakazov); do
  new=0
  if [ ! -d "$BASE/$r/.git" ]; then
    (cd "$BASE" && gh repo clone "$OWNER/$r" >/dev/null 2>>"$LOG") && { new=1; log "скачан заказ $r"; } || { log "не скачался $r"; continue; }
  else
    (cd "$BASE/$r" && git pull -q --rebase --autostash 2>>"$LOG") || log "не обновился $r"
  fi
  # бриф: один раз на заказ, только если он ещё пустой
  if [ ! -f "$STATE/$r.nachat" ] && [ -f "$BASE/$r/01_brif/brif.md" ] && grep -q "Заполняется после первого разговора" "$BASE/$r/01_brif/brif.md"; then
    touch "$STATE/$r.nachat"
    if [ -z "$CLAUDE_BIN" ]; then log "нет claude: бриф $r не заполнен"; continue; fi
    log "бриф $r: запускаю Claude"
    (
      cd "$BASE/$r" || exit 1
      "$CLAUDE_BIN" -p "Первый запуск заказа: выполни правило «Первый запуск в заказе» из CLAUDE.md. Вопросы к Алексу не задавай, а запиши их в бриф." --permission-mode acceptEdits \
        --allowedTools "Read" "Write" "Edit" "Glob" "Grep" "Bash(git:*)" "Bash(ls:*)" "Bash(bash .claude/sync.sh:*)" \
        >> "$LOG" 2>&1 &
      pid=$!
      ( sleep 900; kill "$pid" 2>/dev/null ) & killer=$!
      wait "$pid"; kill "$killer" 2>/dev/null
    )
    # страховка: сохранить результат, если хук Stop не отправил
    (cd "$BASE/$r" && git add -A && { git diff --cached --quiet || git commit -q -m "Бриф заполнен автоматически" ; } && git pull -q --rebase --autostash && git push -q) 2>>"$LOG"
    osascript -e "display notification \"Бриф заказа $r заполнен. Проверьте.\" with title \"Заказы\"" 2>/dev/null
    log "бриф $r готов"
  fi
done
