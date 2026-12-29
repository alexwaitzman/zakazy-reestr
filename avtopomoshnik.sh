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
  # бриф: только если он ещё пустой; при неудаче пробуем позже (до 3 попыток)
  BR="$BASE/$r/01_brif/brif.md"
  # на втором Маке брифы не заполняем (чтобы два Мака не делали одно и то же)
  [ -f "$STATE/BRIEF_OFF" ] && continue
  HIST="$BASE/$r/02_materialy/crm-istoriya.md"
  curh="-"; [ -f "$HIST" ] && curh=$(shasum "$HIST" | cut -d' ' -f1)
  seen="-"; [ -f "$STATE/$r.nachat" ] && { seen=$(cat "$STATE/$r.nachat"); [ -n "$seen" ] || seen="-"; }
  # бриф заполняем, если он пуст/помечен и материалы CRM новые для помощника (или заказ ещё не обрабатывался)
  if { [ ! -f "$STATE/$r.nachat" ] || [ "$seen" != "$curh" ]; } && [ -f "$BR" ] && grep -q "Заполняется после первого разговора" "$BR"; then
    [ "$seen" != "$curh" ] && rm -f "$STATE/$r.popytki"
    tries=$(cat "$STATE/$r.popytki" 2>/dev/null || echo 0)
    if [ "$tries" -ge 3 ]; then
      echo "$curh" > "$STATE/$r.nachat"; log "бриф $r: 3 неудачи, больше не пробую. Заполните вручную: «начни» в Claude Code"
      continue
    fi
    if [ -z "$CLAUDE_BIN" ]; then log "нет claude: бриф $r не заполнен"; continue; fi
    echo $((tries + 1)) > "$STATE/$r.popytki"
    log "бриф $r: попытка $((tries + 1)), запускаю Claude"
    before=$(shasum "$BR" | cut -d' ' -f1)
    out=$(
      cd "$BASE/$r" || exit 1
      "$CLAUDE_BIN" -p "Первый запуск заказа. Прочитай CLAUDE.md, 01_brif/brif.md и все файлы в 02_materialy/ (в первую очередь crm-istoriya.md, если он есть). Заполни по ним 01_brif/brif.md и разделы «Клиент», «Договорённости», «Тон и стиль» в CLAUDE.md. Факты только из материалов, чего нет, запиши в бриф как вопрос к клиенту. Составь план потоков в задачи.md. Вопросы к Алексу не задавай." --permission-mode acceptEdits \
        --allowedTools "Read" "Write" "Edit" "Glob" "Grep" "Bash(git:*)" "Bash(ls:*)" "Bash(bash .claude/sync.sh:*)" 2>&1 &
      pid=$!
      ( sleep 900; kill "$pid" 2>/dev/null ) & killer=$!
      wait "$pid"; code=$?; kill "$killer" 2>/dev/null
      exit $code
    )
    code=$?
    echo "$out" | tail -20 >> "$LOG"
    after=$(shasum "$BR" | cut -d' ' -f1)
    if [ "$code" -ne 0 ] || [ "$before" = "$after" ]; then
      log "бриф $r НЕ заполнен (код $code). Если в выводе просьба войти, выполните в Терминале: claude auth login"
      continue
    fi
    echo "$curh" > "$STATE/$r.nachat"
    (cd "$BASE/$r" && git add -A && { git diff --cached --quiet || git commit -q -m "Бриф заполнен автоматически" ; } && git pull -q --rebase --autostash && git push -q) 2>>"$LOG"
    osascript -e "display notification \"Бриф заказа $r заполнен. Проверьте.\" with title \"Заказы\"" 2>/dev/null
    log "бриф $r готов"
  fi
done
