#!/bin/bash
# TheCreatorHub editor for Mac. It runs quietly on your computer and edits your videos where they are: nothing is uploaded.
# Use the line from the app (Connectors), which ends with your own key:
#   curl -fsSL https://thecreatorhub.app/app/install.sh | bash -s -- CH-XXXXX-XXXXX-XXXXX
set -e
KEY="$1"
URL="https://knlkkdabdhficbzxtffb.supabase.co/functions/v1/studio"
DIR="$HOME/.creatorhub"
say() { printf '\n%s\n' "$1"; }

if [ "$(uname)" != "Darwin" ]; then say "This installer is for Mac. Windows is coming."; exit 1; fi
if ! printf '%s' "$KEY" | grep -Eq '^[A-Za-z0-9-]{8,80}$'; then say "Copy the whole line from TheCreatorHub, Connectors. It ends with your key."; exit 1; fi

say "Checking your key..."
if ! curl -fsS -m 20 -X POST "$URL/" -H 'content-type: application/json' -H "x-studio-code: $KEY" -d '{"skill":"status"}' >/dev/null; then say "That key was not accepted. Copy the line from the app again."; exit 1; fi

mkdir -p "$DIR"; chmod 700 "$DIR"
printf '%s' "$KEY" > "$DIR/key"; chmod 600 "$DIR/key"

export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
if ! command -v claude >/dev/null 2>&1; then
  say "Installing the editing engine (one time, about a minute)..."
  curl -fsSL https://claude.ai/install.sh | bash
fi
if ! command -v claude >/dev/null 2>&1; then say "The editing engine did not install. Send this window's text to the TheCreatorHub team."; exit 1; fi

cat > "$DIR/mcp.json" <<JSON
{"mcpServers":{"creatorhub":{"type":"http","url":"$URL/mcp","headers":{"Authorization":"Bearer $KEY"}}}}
JSON
chmod 600 "$DIR/mcp.json"

cat > "$DIR/editor.sh" <<'SH'
#!/bin/bash
# TheCreatorHub editor: waits for an edit you start in the app, does it on this computer, and goes back to waiting.
DIR="$HOME/.creatorhub"; KEY="$(cat "$DIR/key")"
URL="https://knlkkdabdhficbzxtffb.supabase.co/functions/v1/studio"
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
# The AI is reached through TheCreatorHub, on TheCreatorHub's account. No Claude login or API key is needed here.
export ANTHROPIC_BASE_URL="$URL/claude" ANTHROPIC_AUTH_TOKEN="$KEY" CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 DISABLE_AUTOUPDATER=1
unset ANTHROPIC_API_KEY
ask() { curl -sS -m 40 -X POST "$URL/" -H 'content-type: application/json' -H "x-studio-code: $KEY" -d "$1"; }
while true; do
  resp="$(ask '{"skill":"helper_claim","vars":{"plain":true}}')" || { sleep 20; continue; }
  first="$(printf '%s\n' "$resp" | head -1)"
  case "$first" in
    "JOB "*)
      id="${first#JOB }"; folder="$(printf '%s\n' "$resp" | sed -n 2p)"; folder="${folder#FOLDER }"
      work="$folder"; [ -n "$work" ] && [ -d "$work" ] || work="$HOME/Movies/TheCreatorHub"; mkdir -p "$work"
      echo "$(date '+%F %T') start $id in $work" >> "$DIR/editor.log"
      ( cd "$work" && printf '%s\n' "$resp" | tail -n +3 | claude -p --model claude-sonnet-5-5 --max-turns 250 --dangerously-skip-permissions --disallowedTools "WebSearch" --mcp-config "$DIR/mcp.json" >> "$DIR/editor.log" 2>&1 )
      echo "$(date '+%F %T') end $id" >> "$DIR/editor.log"
      ask "{\"skill\":\"helper_close\",\"vars\":{\"id\":\"$id\"}}" >/dev/null 2>&1
      ;;
    "NONE") sleep 6 ;;
    *) sleep 30 ;;
  esac
done
SH
chmod 700 "$DIR/editor.sh"

PL="$HOME/Library/LaunchAgents/app.thecreatorhub.editor.plist"
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PL" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>app.thecreatorhub.editor</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$DIR/editor.sh</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardErrorPath</key><string>$DIR/editor.err</string>
  <key>StandardOutPath</key><string>/dev/null</string>
</dict></plist>
PLIST
launchctl bootout "gui/$(id -u)/app.thecreatorhub.editor" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$(id -u)" "$PL"

say "Done. TheCreatorHub editor is running on this Mac and starts by itself when you log in."
say "Go back to the app: Connectors turns green in a few seconds. Then start an edit there."
say "To remove it later:  launchctl bootout gui/$(id -u)/app.thecreatorhub.editor; rm -rf ~/.creatorhub ~/Library/LaunchAgents/app.thecreatorhub.editor.plist"
