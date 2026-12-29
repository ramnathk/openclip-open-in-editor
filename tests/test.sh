#!/bin/bash
# Runs open.sh against stub editors and checks the exact arguments each one receives.
script=$(cd "$(dirname "$0")/.." && pwd)/raw/OpenInEditor.openclipext/open.sh
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T/home LOG=$T/log
cd "$T" || exit 1
mkdir -p "$HOME" "d/my dir" bin
touch d/f 'd/my dir/a b' d/n:12 'd/a$(touch PWNED)b' "$HOME/h"

stub() { mkdir -p "${1%/*}"; printf '#!/bin/sh\nprintf "[%%s]" "$@" >"$LOG"\necho noise; echo noise >&2\n' >"$1"; chmod +x "$1"; }
zed=$T/Zed.app; code="$T/Visual Studio Code.app"; subl="$T/Sublime Text.app"
stub "$zed/Contents/MacOS/cli"
stub "$code/Contents/Resources/app/bin/code"
stub "$subl/Contents/SharedSupport/bin/subl"
for n in zed code subl vim; do stub "$T/bin/$n"; done
printf '#!/bin/sh\nexit 1\n' >bin/broken; chmod +x bin/broken
touch bin/noexec

fails=0
run() { # editor window selection
  rm -f "$LOG"
  out=$(OPENCLIP_OPTION_EDITOR=$1 OPENCLIP_OPTION_WINDOW=$2 OPENCLIP_TEXT=$3 "$script" 2>&1); code_=$?
  got=$(cat "$LOG" 2>/dev/null)
}
check() { # name expected-args expected-output
  [[ $got == "$2" && $out == "$3" && $code_ == 0 ]] && return
  echo "FAIL $1: args=$got out=$out exit=$code_"; fails=$((fails+1))
}
ok() { run "$1" "$2" "$3"; check "$3 ($2, ${1##*/})" "$4" ""; }
no() { run "${3:-$zed}" new "$1"; check "$1" "" "{\"type\":\"toast\",\"message\":\"$2\",\"style\":\"error\"}"; }

f=$T/d/f
ok "$zed" new "$f" "[-n][$f]"
ok "$zed" reuse "$f" "[-e][$f]"
ok "$zed" new '~/h' "[-n][$HOME/h]"
ok "$zed" new "  file://$T/d/my%20dir/a%20b"$'\n' "[-n][$T/d/my dir/a b]"
ok "$zed" new "file://localhost$f" "[-n][$f]"
ok "$zed" new "\"$f\"" "[-n][$f]"
ok "$zed" new "'$f'" "[-n][$f]"
ok "$zed" new "\`$f\`" "[-n][$f]"
ok "$zed" new "$T/d/my dir/a b" "[-n][$T/d/my dir/a b]"
ok "$zed" new "$f:12" "[-n][$f:12]"
ok "$zed" new "$f:12:3" "[-n][$f:12:3]"
ok "$zed" new "$T/d" "[-n][$T/d]"
ok "$zed" new "$T/d:12" "[-n][$T/d]"
ok "$zed" new "$T/d/n:12" "[-n][$T/d/n:12]"
ok "$zed" new "$T/d/n:12:3" "[-n][$T/d/n:12:3]"
ok "$zed" new "$T/d/a\$(touch PWNED)b" "[-n][$T/d/a\$(touch PWNED)b]"
ok "$zed/" new "$f" "[-n][$f]"
ok '~/../Zed.app' new "$f" "[-n][$f]"
ok "$code" new "$f" "[-n][$f]"
ok "$code" reuse "$f:12:3" "[-r][--goto][$f:12:3]"
ok "$subl" new "$f:12" "[-n][$f:12]"
ok "$subl" reuse "$f" "[$f]"
ok "$T/bin/zed" new "$f" "[-n][$f]"
ok "$T/bin/code" new "$f:12" "[-n][--goto][$f:12]"
ok "$T/bin/subl" reuse "$f:12" "[$f:12]"
ok "$T/bin/vim" reuse "$f:12" "[$f]"

no "" "No path selected"
no '""' "No path selected"
no "$f"$'\n'"$f" "Selection must be a single line"
no "file://$f%0Ax" "Selection must be a single line"
no d/f "Path is not absolute"
no -flag "Path is not absolute"
no '~root/x' "~user paths are not supported"
no "$T/missing" "Path does not exist"
no "$T/\$(touch PWNED)" "Path does not exist"
no "file://otherhost$f" "Unsupported file URL"
no "file://$f%2" "Unsupported file URL"
no "file://$f%zz" "Unsupported file URL"
no "file://$f%00" "Unsupported file URL"
no "$f" "Editor not found" "$T/nope"
no "$f" "Editor path is not absolute" vim
no "$f" "Editor cannot be run" "$T/bin/noexec"
no "$f" "Editor cannot be run" "$T/d"
no "$f" "Could not open in editor" "$T/bin/broken"

[[ -z $(find "$T" -name PWNED) ]] || { echo "FAIL: PWNED created"; fails=$((fails+1)); }
[[ $fails == 0 ]] && echo "all passed" || { echo "$fails failed"; exit 1; }
