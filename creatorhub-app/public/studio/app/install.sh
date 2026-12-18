#!/bin/bash
# TheCreatorHub editor for Mac. It runs quietly on your computer and edits your videos where they are. Your footage is not uploaded; a small copy of each finished video is sent so it plays in the app.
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
# Edits run on your own Claude subscription when this Mac is signed in to Claude. Signing in happens in your browser, on Claude's own page.
signed() { env -u ANTHROPIC_BASE_URL -u ANTHROPIC_AUTH_TOKEN -u ANTHROPIC_API_KEY claude auth status 2>/dev/null | grep -q '"loggedIn": *true'; }
if signed; then say "This Mac is signed in to Claude: your edits run on your Claude subscription."
elif [ -r /dev/tty ]; then
  say "Do you have a Claude subscription (Pro or Max)? Then your edits can run on it."
  printf 'Press Enter to sign in to Claude in your browser, or type s and Enter to skip: '
  ans=""; read -r ans < /dev/tty || ans="s"
  if [ "$ans" != "s" ] && [ "$ans" != "S" ]; then claude auth login --claudeai < /dev/tty || true; fi
  if signed; then say "Signed in. Your edits run on your Claude subscription."; else say "Not signed in to Claude. Edits use the allowance on your TheCreatorHub key. To switch later, run:  ~/.local/bin/claude auth login"; fi
fi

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

cat > "$DIR/files.pl" <<'FILESPL'
#!/usr/bin/perl
# Tells TheCreatorHub what is in your TheCreatorHub folder (names, sizes and dates only: no file ever leaves this Mac),
# and does the small things the app asks for: open the "choose a folder" window, make a folder, look again.
use strict; use warnings; use JSON::PP; use File::Find; use Digest::MD5 qw(md5_hex); use Encode qw(decode);
my ($url, $key) = @ARGV; my $json = JSON::PP->new->utf8->canonical; my $homeRaw = "~/Movies/TheCreatorHub OS"; my $home = "$ENV{HOME}/Movies/TheCreatorHub OS";
my $tmp = "$ENV{HOME}/.creatorhub/files-body.json"; my ($sent, $sentAt, $scanAt) = ("", 0, 0);
# Small stills of clips and photos, so a folder can be looked at in the app. Each is made once (Quick Look, then shrunk) and remembered.
my (%have, %want); my $doneFile = "$ENV{HOME}/.creatorhub/thumbs.done"; if (open(my $d, "<", $doneFile)) { while (<$d>) { chomp; $have{$_} = 1 if /^[a-f0-9]{32}$/; } close $d; }
sub timed { my ($secs, @cmd) = @_; my $pid = fork(); return 0 unless defined $pid; if ($pid == 0) { open(STDOUT, ">", "/dev/null"); open(STDERR, ">", "/dev/null"); exec(@cmd) or exit 1; }
  for (1 .. $secs * 4) { my $r = waitpid($pid, 1); return ($? == 0 ? 1 : 0) if $r == $pid; select(undef, undef, undef, 0.25); } kill 9, $pid; waitpid($pid, 0); return 0; }
sub thumbs { my $n = 0; my $dir = "$ENV{HOME}/.creatorhub/thumb-tmp"; my $ff = (grep { -x "$_/ffmpeg" } split /:/, ($ENV{PATH} || ""))[0];
  for my $k (sort keys %want) { last if $n >= 8 || keys(%have) >= 600; my $p = delete $want{$k}; next unless -f $p; $n++;
    system("rm", "-rf", $dir); mkdir $dir; my $jpg = "$dir/t.jpg";
    if ($p =~ /\.(jpe?g|png|webp|heic)$/i) { my $px = $p =~ m{/(phot|pict|pics|imag|still)[^/]*/}i ? "1800" : "360"; timed(25, "sips", "-Z", $px, "-s", "format", "jpeg", "-s", "formatOptions", "55", $p, "--out", $jpg); }
    elsif ($ff) { timed(25, "$ff/ffmpeg", "-v", "error", "-y", "-ss", "1", "-i", $p, "-frames:v", "1", "-vf", "scale=360:-2", $jpg) or timed(25, "$ff/ffmpeg", "-v", "error", "-y", "-i", $p, "-frames:v", "1", "-vf", "scale=360:-2", $jpg); }
    else { timed(25, "qlmanage", "-t", "-s", "360", "-o", $dir, $p); my ($png) = glob("'$dir'/*.png"); timed(20, "sips", "-Z", "360", "-s", "format", "jpeg", "-s", "formatOptions", "55", $png, "--out", $jpg) if $png && -s $png; }
    next unless -s $jpg;
    my $r = post("helper_thumb", { key => $k }); next unless $r =~ /^URL (\S+)/; my $u = $1;
    my $code = `curl -sS -m 25 -o /dev/null -w '%{http_code}' -X PUT -H 'content-type: image/jpeg' --data-binary \@'$jpg' '$u' 2>/dev/null`;
    if (defined $code && $code =~ /^2/) { if (open(my $a, ">>", $doneFile)) { print $a "$k\n"; close $a; } }
  }
  system("rm", "-rf", $dir); }
# Stills are made by a second process, so a slow one never holds up a folder window or a rename.
my $tpid = 0;
sub thumbs_bg { if ($tpid) { return if waitpid($tpid, 1) == 0; $tpid = 0; }
  if (open(my $d, "<", $doneFile)) { while (<$d>) { chomp; $have{$_} = 1 if /^[a-f0-9]{32}$/; } close $d; } delete $want{$_} for grep { $have{$_} } keys %want;
  return unless %want; my $pid = fork(); return unless defined $pid; if ($pid == 0) { $tmp = "$ENV{HOME}/.creatorhub/thumb-body.json"; eval { thumbs(); }; exit 0; } $tpid = $pid; }
sub quote { my ($s) = @_; $s =~ s/'/'\\''/g; return "'$s'"; }
sub post { my ($skill, $vars) = @_; open(my $f, ">:raw", $tmp) or return ""; print $f $json->encode({skill => $skill, vars => $vars}); close $f;
  my $out = `curl -sS -m 40 -X POST "$url/" -H 'content-type: application/json' -H "x-studio-code: $key" --data-binary \@"$tmp" 2>/dev/null`; return defined $out ? $out : ""; }
sub full { my ($p) = @_; $p =~ s/^~(?=\/|$)/$ENV{HOME}/; $p =~ s{/+$}{}; return $p; }
sub scan { my ($root, $name, $isHome) = @_; my $base = full($root); return undef unless -d $base; my (@dirs, @files); my $n = 0;
  find({ no_chdir => 1, preprocess => sub { return sort grep { !/^\./ } @_; }, wanted => sub {
      my $p = $File::Find::name; return if $p eq $base; my $rel = substr($p, length($base) + 1); my $depth = () = $rel =~ m{/}g;
      if (-d $p) { if ($depth >= 4) { $File::Find::prune = 1; return; } push @dirs, decode("UTF-8", $rel) if @dirs < 400; return; }
      return if $n++ >= 3000; my @s = stat($p); my @row = (decode("UTF-8", $rel), ($s[7] || 0) + 0, ($s[9] || 0) + 0);
      if ($p =~ /\.(mp4|mov|m4v|jpe?g|png|webp|heic)$/i) { my $k = md5_hex("$p|$row[1]|$row[2]"); push @row, $k; $want{$k} = $p unless $have{$k}; }
      push @files, [@row];
    } }, $base);
  return { root => $root, name => $name, home => ($isHome ? JSON::PP::true : JSON::PP::false), dirs => \@dirs, files => \@files }; }
sub report { my ($force, @extra) = @_; my @roots; (my $hn = $home) =~ s{.*/}{}; my $h = scan($homeRaw, $hn, 1); push @roots, $h if $h;
  for my $r (@extra) { my $f = full($r); next if index($f, $home) == 0; my $nm = $f; $nm =~ s{.*/}{}; my $x = scan($r, $nm, 0); push @roots, $x if $x; last if @roots >= 9; }
  my $sig = md5_hex($json->encode(\@roots)); return if !$force && $sig eq $sent && time - $sentAt < 1800;
  my $out = post("helper_files", { roots => \@roots }); if ($out =~ /"ok"\s*:\s*true/) { $sent = $sig; $sentAt = time; } }
sub done { my ($id, $ok, $res) = @_; post("helper_cmd_done", { id => $id, ok => ($ok ? JSON::PP::true : JSON::PP::false), result => $res }); }
while (1) {
  my $resp = post("helper_cmd", {}); my (@extra, $force);
  if ($resp !~ /^V 3/) { sleep 30; next; }
  for my $line (split /\n/, $resp) {
    if ($line =~ /^HOME (.+)$/) { my $want = $1; my $f = full($want); if ($f ne $home && -d $f) { $homeRaw = $want; $home = $f; $force = 1; } next; }
    if ($line =~ /^ROOT (.+)$/) { push @extra, $1; next; }
    next unless $line =~ /^CMD (\S+) (\S+) ?(.*)$/; my ($id, $op, $arg) = ($1, $2, $3);
    if ($op eq "pick") {
      my $p = `osascript -e 'tell current application to activate' -e 'POSIX path of (choose folder with prompt "Choose the folder to add to TheCreatorHub")' 2>/dev/null`; $p = "" unless defined $p; $p =~ s/\s+$//; $p =~ s{/+$}{};
      if ($p ne "" && -d $p) { (my $short = $p) =~ s/^\Q$ENV{HOME}\E/~/; done($id, 1, decode("UTF-8", $short)); push @extra, $short; } else { done($id, 0, "No folder was chosen."); }
      $force = 1;
    } elsif ($op eq "pickfile") {
      my $p = `osascript -e 'tell current application to activate' -e 'POSIX path of (choose file of type {"public.movie"} with prompt "Choose the video for TheCreatorHub")' 2>/dev/null`; $p = "" unless defined $p; $p =~ s/\s+$//;
      if ($p ne "" && -f $p) { (my $short = $p) =~ s/^\Q$ENV{HOME}\E/~/; done($id, 1, decode("UTF-8", $short)); } else { done($id, 0, "No video was chosen."); }
    } elsif ($op eq "mkdir") {
      my @parts = grep { length && !/^\./ && !/[\x00-\x1f:]/ } split m{/}, $arg;
      if (@parts && @parts <= 4) { my $d = join("/", $home, @parts); system("mkdir", "-p", $d); done($id, (-d $d ? 1 : 0), join("/", @parts)); } else { done($id, 0, "That name cannot be used."); }
      $force = 1;
    } elsif ($op eq "rename") {
      my ($from, $to) = split /\t/, $arg, 2; $from = "" unless defined $from; $to = "" unless defined $to; my $src = "$home/$from";
      if ($from eq "" || $to eq "" || $from =~ m{(^|/)\.} || $to =~ m{[/\\]} || $to =~ /^\./ || !-e $src) { done($id, 0, "That could not be renamed."); }
      else { if (-f $src && $to !~ /\.[A-Za-z0-9]{2,5}$/ && $from =~ /(\.[A-Za-z0-9]{2,5})$/) { $to .= $1; } (my $dir = $src) =~ s{/[^/]+$}{}; my $dst = "$dir/$to";
        if (-e $dst) { done($id, 0, "There is already something with that name."); } elsif (rename($src, $dst)) { done($id, 1, decode("UTF-8", $to)); } else { done($id, 0, "That could not be renamed."); } }
      $force = 1;
    } elsif ($op eq "scan") { done($id, 1, "Looked again."); $force = 1; }
    else { done($id, 0, "Update the editor: paste the install line once more."); }
  }
  if ($force || time - $scanAt >= 45) { $scanAt = time; eval { report($force, @extra); }; eval { thumbs_bg(); }; }
  sleep 6;
}
FILESPL
chmod 700 "$DIR/files.pl"

cat > "$DIR/editor.sh" <<'SH'
#!/bin/bash
# TheCreatorHub editor: waits for an edit you start in the app, does it on this computer, and goes back to waiting.
DIR="$HOME/.creatorhub"; KEY="$(cat "$DIR/key")"
URL="https://knlkkdabdhficbzxtffb.supabase.co/functions/v1/studio"
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 DISABLE_AUTOUPDATER=1
unset ANTHROPIC_API_KEY ANTHROPIC_BASE_URL ANTHROPIC_AUTH_TOKEN
# Whose Claude an edit runs on. Signed in to Claude on this Mac (claude auth login): your own subscription, and nothing is charged
# to TheCreatorHub. Not signed in: the AI is reached through TheCreatorHub, on the allowance of your key.
signed() { claude auth status 2>/dev/null | grep -q '"loggedIn": *true'; }
# Beside the editor, a small watcher tells the app what is in your TheCreatorHub folder and opens the folder window when you ask for it there.
if [ -f "$DIR/files.pl" ]; then perl "$DIR/files.pl" "$URL" "$KEY" >> "$DIR/files.log" 2>&1 & FILES_PID=$!; trap 'kill $FILES_PID 2>/dev/null' EXIT; fi
ask() { curl -sS -m 40 -X POST "$URL/" -H 'content-type: application/json' -H "x-studio-code: $KEY" -d "$1"; }
# A finished video is also sent to the app as a small copy, so it can be watched there, on any device. The full-quality file stays here.
preview() {
  local got f u small code
  got="$(ask "{\"skill\":\"helper_preview\",\"vars\":{\"id\":\"$1\"}}")" || { echo "$(date '+%F %T') preview $1: could not ask" >> "$DIR/editor.log"; return 1; }
  case "$got" in "FILE "*) ;; *) echo "$(date '+%F %T') preview $1: nothing to send yet" >> "$DIR/editor.log"; return 1 ;; esac
  f="$(printf '%s\n' "$got" | sed -n 1p)"; f="${f#FILE }"; u="$(printf '%s\n' "$got" | sed -n 2p)"; u="${u#URL }"
  [ -f "$f" ] && [ -n "$u" ] || return 0
  small="$DIR/preview-$1.mp4"; rm -f "$small"
  if command -v ffmpeg >/dev/null 2>&1; then ffmpeg -v error -y -i "$f" -vf "scale='if(gt(iw,ih),-2,720)':'if(gt(iw,ih),720,-2)'" -c:v libx264 -preset veryfast -crf 27 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart "$small" < /dev/null >> "$DIR/editor.log" 2>&1
  else avconvert --preset PresetMediumQuality -s "$f" -o "$small" >> "$DIR/editor.log" 2>&1; fi
  # No small copy could be made: a file that is small enough already goes as it is.
  if [ ! -s "$small" ] && [ "$(stat -f %z "$f" 2>/dev/null || echo 999999999)" -lt 45000000 ]; then cp "$f" "$small"; fi
  if [ -s "$small" ]; then
    code="$(curl -sS -m 900 -o /dev/null -w '%{http_code}' -X PUT -H 'content-type: video/mp4' -H 'x-upsert: true' --data-binary @"$small" "$u" 2>> "$DIR/editor.log")"
    case "$code" in 2*) ask "{\"skill\":\"helper_preview_done\",\"vars\":{\"id\":\"$1\"}}" >/dev/null 2>&1; echo "$(date '+%F %T') preview $1: sent" >> "$DIR/editor.log" ;; *) echo "$(date '+%F %T') preview upload failed $code" >> "$DIR/editor.log" ;; esac
  fi
  rm -f "$small"
}
# Not signed in to Claude, and the allowance on the key is used up: the edit could only sit there, so it is stopped with the reason.
spent() { ask '{"skill":"status","vars":{}}' 2>/dev/null | perl -MJSON::PP -e 'local $/; my $d = eval { decode_json(<STDIN>) } || {}; my $a = $d->{allowance} || {}; exit((($a->{monthLimitUsd} || 0) > 0 && ($a->{monthUsd} || 0) >= $a->{monthLimitUsd}) ? 0 : 1)'; }
# Two lanes, so a script or a carousel never waits behind a video edit: one takes video edits, the other takes writing tasks.
lane() {
kind="$1"
while true; do
  resp="$(ask "{\"skill\":\"helper_claim\",\"vars\":{\"plain\":true,\"v\":3,\"kind\":\"$kind\"}}")" || { sleep 20; continue; }
  first="$(printf '%s\n' "$resp" | head -1)"
  case "$first" in
    "JOB "*)
      id="${first#JOB }"; folder="$(printf '%s\n' "$resp" | sed -n 2p)"; folder="${folder#FOLDER }"
      model="$(printf '%s\n' "$resp" | sed -n 3p)"; effort="$(printf '%s\n' "$resp" | sed -n 4p)"
      case "$model" in "MODEL claude-"*) model="${model#MODEL }" ;; *) model="" ;; esac
      case "$effort" in "EFFORT low"|"EFFORT medium"|"EFFORT high"|"EFFORT xhigh"|"EFFORT max") effort="${effort#EFFORT }" ;; *) effort="" ;; esac
      skip=3; [ -n "$model" ] && skip=5; [ -n "$model" ] || model="claude-sonnet-5-5"
      eff=""; [ -n "$effort" ] && claude --help 2>/dev/null | grep -q -- "--effort" && eff="--effort $effort"
      work="$folder"; [ -n "$work" ] && [ -d "$work" ] || work="$HOME/Movies/TheCreatorHub OS"; mkdir -p "$work"
      text=0; turns=250; if printf '%s\n' "$resp" | grep -q '^CREATORHUB TEXT TASK'; then text=1; turns=40; work="$DIR/text"; mkdir -p "$work"; fi
      if signed; then own=1; note="Editing on your Claude subscription"; else own=0; note="Editing on your TheCreatorHub allowance"; fi
      [ "$text" = 1 ] && { if [ "$own" = 1 ]; then note="Writing on your Claude subscription"; else note="Writing on your TheCreatorHub allowance"; fi; }
      echo "$(date '+%F %T') start $id in $work with $model $effort own=$own" >> "$DIR/editor.log"
      if [ "$own" = 0 ] && spent; then
        echo "$(date '+%F %T') stop $id: not signed in and allowance used up" >> "$DIR/editor.log"
        ask "{\"skill\":\"helper_close\",\"vars\":{\"id\":\"$id\",\"reason\":\"This computer is not signed in to Claude, and this month's allowance on your key is used up. Open Terminal, run  ~/.local/bin/claude auth login  and sign in with your Claude subscription. Then press Run it again.\"}}" >/dev/null 2>&1
        continue
      fi
      ask "{\"skill\":\"helper_log\",\"vars\":{\"id\":\"$id\",\"events\":[{\"k\":\"stage\",\"t\":\"$note\",\"at\":$(date +%s)}]}}" >/dev/null 2>&1
      ( [ "$own" = 1 ] || export ANTHROPIC_BASE_URL="$URL/claude" ANTHROPIC_AUTH_TOKEN="$KEY"; cd "$work" && printf '%s\n' "$resp" | tail -n +"$skip" | claude -p --output-format stream-json --verbose --model "$model" $eff --max-turns "$turns" --dangerously-skip-permissions --disallowedTools "WebSearch" --mcp-config "$DIR/mcp.json" 2>> "$DIR/editor.log" | perl "$DIR/feed.pl" "$URL" "$KEY" "$id" >> "$DIR/editor.log" 2>&1 )
      echo "$(date '+%F %T') end $id" >> "$DIR/editor.log"
      # The finished edit is recorded a moment after the run ends, so this asks a few times before giving up.
      [ "$text" = 1 ] || for try in 1 2 3 4; do preview "$id" && break; sleep 8; done
      ask "{\"skill\":\"helper_close\",\"vars\":{\"id\":\"$id\"}}" >/dev/null 2>&1
      ;;
    "NONE")
      # Once a day, while nothing is waiting, the editing engine updates itself.
      if [ "$kind" = edit ] && { [ ! -f "$DIR/updated" ] || [ -n "$(find "$DIR/updated" -mmin +1440 2>/dev/null)" ]; }; then touch "$DIR/updated"; claude update >> "$DIR/editor.log" 2>&1 || true; fi
      sleep 6 ;;
    *) sleep 30 ;;
  esac
done
}
lane skill &
lane edit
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
HOMEDIR="$HOME/Movies/TheCreatorHub OS"
# An older install called it "TheCreatorHub": it is moved, with everything in it, so nothing is lost and nothing is double.
if [ -d "$HOME/Movies/TheCreatorHub" ] && [ ! -e "$HOMEDIR" ]; then mv "$HOME/Movies/TheCreatorHub" "$HOMEDIR"; fi
mkdir -p "$HOMEDIR/Footage" "$HOMEDIR/B-roll" "$HOMEDIR/Photos" "$HOMEDIR/Music" "$HOMEDIR/Sound effects" "$HOMEDIR/Brand" "$HOMEDIR/Research" "$HOMEDIR/Docs" "$HOMEDIR/Finals"
if [ ! -f "$HOMEDIR/Read me.txt" ]; then cat > "$HOMEDIR/Read me.txt" <<'TXT'
This is your TheCreatorHub OS folder. The editor looks here first.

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
Your footage is not uploaded. It stays on this computer. Only a small copy of each finished video is sent, so you can watch it in the app.
TXT
fi
# The ready-made pieces every editor gets (sound effects and more) go into the same folder, once.
if [ ! -f "$HOMEDIR/Sound effects/.pack" ]; then
  PACK="$(curl -fsS -m 30 -X POST "$URL/" -H 'content-type: application/json' -H "x-studio-code: $KEY" -d '{"skill":"pack_file"}' 2>/dev/null || true)"
  case "$PACK" in "URL "*)
    say "Getting the sound effects (one time)..."
    if curl -fsSL -m 1200 -o "$DIR/pack.zip" "${PACK#URL }" && unzip -oq "$DIR/pack.zip" -d "$HOMEDIR"; then touch "$HOMEDIR/Sound effects/.pack"; fi
    rm -f "$DIR/pack.zip" ;;
  esac
fi
open "$HOMEDIR" >/dev/null 2>&1 || true
say "Your TheCreatorHub OS folder is in Movies. Put your footage in it and the editor finds it by itself."
say "Done. TheCreatorHub editor is running on this Mac and starts by itself when you log in."
say "Go back to the app: Connectors turns green in a few seconds. Then start an edit there."
say "To remove it later:  launchctl bootout gui/$(id -u)/app.thecreatorhub.editor; rm -rf ~/.creatorhub ~/Library/LaunchAgents/app.thecreatorhub.editor.plist"
