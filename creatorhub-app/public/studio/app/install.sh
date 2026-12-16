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
# An editing engine that is already here is brought up to date: the newest models need a recent one.
if command -v claude >/dev/null 2>&1; then say "Checking the editing engine is up to date..."; claude update >/dev/null 2>&1 || true; fi
if ! command -v claude >/dev/null 2>&1; then say "The editing engine did not install. Send this window's text to the TheCreatorHub team."; exit 1; fi

cat > "$DIR/mcp.json" <<JSON
{"mcpServers":{"creatorhub":{"type":"http","url":"$URL/mcp","headers":{"Authorization":"Bearer $KEY"}}}}
JSON
chmod 600 "$DIR/mcp.json"

cat > "$DIR/feed.pl" <<'PL'
#!/usr/bin/perl
# Reads what the editing engine is doing, line by line, and tells TheCreatorHub in plain steps so the app can show it live:
# the words it writes, each thing it runs, and a small preview of each frame it looks at. The full stream stays on this Mac.
use strict; use warnings; use JSON::PP; use MIME::Base64; use File::Basename;
my ($url, $key, $id) = @ARGV; my $json = JSON::PP->new->utf8; my @buf; my $last = time; my $frames = 0; $| = 1;
sub send_buf { return unless @buf; my $body = $json->encode({skill => "helper_log", vars => {id => $id, events => [@buf]}}); @buf = (); $last = time;
  if (open(my $c, "|-", "curl", "-sS", "-m", "20", "-o", "/dev/null", "-X", "POST", "$url/", "-H", "content-type: application/json", "-H", "x-studio-code: $key", "--data-binary", "\@-")) { print $c $body; close $c; } }
sub ev { my ($k, $t, $img) = @_; $t = "" unless defined $t; $t =~ s/\s+/ /g; $t = substr($t, 0, 400); my %e = (k => $k, t => $t, at => time); $e{img} = $img if $img; push @buf, \%e; send_buf() if $img || @buf >= 6 || time - $last >= 2; }
sub thumb { my ($path) = @_; return undef unless -f $path && $frames < 14; my $tmp = "/tmp/creatorhub-frame-$$.jpg";
  my $q = $path; $q =~ s/'/'\\''/g; system("sips -Z 260 -s format jpeg -s formatOptions 50 '$q' --out '$tmp' >/dev/null 2>&1") == 0 or return undef; open(my $f, "<:raw", $tmp) or return undef; local $/; my $d = <$f>; close $f; unlink $tmp; return undef if !defined $d || length($d) > 40000; $frames++; return "data:image/jpeg;base64," . encode_base64($d, ""); }
while (my $line = <STDIN>) {
  my $m = eval { $json->decode($line) }; next unless ref $m eq "HASH";
  if (($m->{type} || "") eq "result") { print $line; next; }
  next unless ($m->{type} || "") eq "assistant" && ref $m->{message} eq "HASH" && ref $m->{message}{content} eq "ARRAY";
  for my $b (@{ $m->{message}{content} }) { next unless ref $b eq "HASH";
    if (($b->{type} || "") eq "text") { my $t = $b->{text}; ev("say", $t) if defined $t && $t =~ /\S/; next; }
    next unless ($b->{type} || "") eq "tool_use"; my $n = $b->{name} || ""; my $i = ref $b->{input} eq "HASH" ? $b->{input} : {};
    if ($n eq "Bash") { ev("run", $i->{description} || $i->{command}); }
    elsif ($n eq "Read") { my $p = $i->{file_path} || ""; if ($p =~ /\.(png|jpe?g|webp)$/i) { my $img = eval { thumb($p) }; ev($img ? "frame" : "look", basename($p), $img); } else { ev("read", basename($p)); } }
    elsif ($n =~ /^(Write|Edit|MultiEdit|NotebookEdit)$/) { ev("write", basename($i->{file_path} || "a file")); }
    elsif ($n =~ /^(Glob|Grep)$/) { ev("find", $i->{pattern}); }
    elsif ($n =~ /job_progress$/) { ev("stage", $i->{message}); }
    elsif ($n =~ /job_done$/) { ev("stage", "Finishing up"); }
    elsif ($n =~ /job_failed$/) { ev("stage", "Stopping: " . ($i->{reason} || "it could not be finished")); }
    elsif ($n =~ /^(TodoWrite|Task|Agent)$/ || $n =~ /(next_job|output_url)$/) { }
    else { my $short = $n; $short =~ s/^mcp__[^_]+(?:_[^_]+)*__//; ev("tool", $short); }
  }
}
send_buf();
PL
chmod 700 "$DIR/feed.pl"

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
  resp="$(ask '{"skill":"helper_claim","vars":{"plain":true,"v":2}}')" || { sleep 20; continue; }
  first="$(printf '%s\n' "$resp" | head -1)"
  case "$first" in
    "JOB "*)
      id="${first#JOB }"; folder="$(printf '%s\n' "$resp" | sed -n 2p)"; folder="${folder#FOLDER }"
      model="$(printf '%s\n' "$resp" | sed -n 3p)"; effort="$(printf '%s\n' "$resp" | sed -n 4p)"
      case "$model" in "MODEL claude-"*) model="${model#MODEL }" ;; *) model="" ;; esac
      case "$effort" in "EFFORT low"|"EFFORT medium"|"EFFORT high"|"EFFORT xhigh"|"EFFORT max") effort="${effort#EFFORT }" ;; *) effort="" ;; esac
      skip=3; [ -n "$model" ] && skip=5; [ -n "$model" ] || model="claude-sonnet-5-5"
      eff=""; [ -n "$effort" ] && claude --help 2>/dev/null | grep -q -- "--effort" && eff="--effort $effort"
      work="$folder"; [ -n "$work" ] && [ -d "$work" ] || work="$HOME/Movies/TheCreatorHub"; mkdir -p "$work"
      echo "$(date '+%F %T') start $id in $work with $model $effort" >> "$DIR/editor.log"
      ( cd "$work" && printf '%s\n' "$resp" | tail -n +"$skip" | claude -p --output-format stream-json --verbose --model "$model" $eff --max-turns 250 --dangerously-skip-permissions --disallowedTools "WebSearch" --mcp-config "$DIR/mcp.json" 2>> "$DIR/editor.log" | perl "$DIR/feed.pl" "$URL" "$KEY" "$id" >> "$DIR/editor.log" 2>&1 )
      echo "$(date '+%F %T') end $id" >> "$DIR/editor.log"
      ask "{\"skill\":\"helper_close\",\"vars\":{\"id\":\"$id\"}}" >/dev/null 2>&1
      ;;
    "NONE")
      # Once a day, while nothing is waiting, the editing engine updates itself.
      if [ ! -f "$DIR/updated" ] || [ -n "$(find "$DIR/updated" -mmin +1440 2>/dev/null)" ]; then touch "$DIR/updated"; claude update >> "$DIR/editor.log" 2>&1 || true; fi
      sleep 6 ;;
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

# One folder for everything, so nobody has to say where things are.
HOMEDIR="$HOME/Movies/TheCreatorHub"
mkdir -p "$HOMEDIR/Footage" "$HOMEDIR/B-roll" "$HOMEDIR/Photos" "$HOMEDIR/Music" "$HOMEDIR/Sound effects" "$HOMEDIR/Brand" "$HOMEDIR/Research" "$HOMEDIR/Docs" "$HOMEDIR/Finals"
if [ ! -f "$HOMEDIR/Read me.txt" ]; then cat > "$HOMEDIR/Read me.txt" <<'TXT'
This is your TheCreatorHub folder. The editor looks here first.

Footage   the videos you want edited
B-roll    extra clips to cut in
Photos    photos for carousels, stories and cutaways
Music     tracks you are allowed to use
Sound effects  whooshes, pops, hits: anything the edit may use
Brand     your logos and fonts
Research  videos you want yours to look like
Docs      scripts, offers, brand notes
Finals    finished videos land here

Drop files in the right folder and just say what you want in the app.
Nothing in here is uploaded. It stays on this computer.
TXT
fi
open "$HOMEDIR" >/dev/null 2>&1 || true
say "Your TheCreatorHub folder is in Movies. Put your footage in it and the editor finds it by itself."
say "Done. TheCreatorHub editor is running on this Mac and starts by itself when you log in."
say "Go back to the app: Connectors turns green in a few seconds. Then start an edit there."
say "To remove it later:  launchctl bootout gui/$(id -u)/app.thecreatorhub.editor; rm -rf ~/.creatorhub ~/Library/LaunchAgents/app.thecreatorhub.editor.plist"
