#!/bin/bash
# Tests au simulateur (source/Tests.mc), sans statistiques.
# Usage : tools/test.sh [montre...]
# Par defaut une montre par famille : AMOLED, 32 Ko pour le service, Instinct 3 Solar.
set -e
cd "$(dirname "$0")/.."

export JAVA_HOME=~/Applications/jdk-21.0.12.1+1/Contents/Home
export PATH="$JAVA_HOME/bin:$PATH"
sdk=$(ls -d ~/Library/Application\ Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.3.1-* | tail -1)
out=$(mktemp -d)
python3 tools/make_buildinfo.py --no-stats >/dev/null
devices="${*:-fr970 fenix6spro instinct3solar45mm}"

if ! pgrep -f "ConnectIQ.app/Contents/MacOS/simulator" >/dev/null; then
    "$sdk/bin/connectiq"
    sleep 8
fi

fail=0
for d in $devices; do
    if ! "$sdk/bin/monkeyc" --unit-test -f public.jungle -d "$d" -y ~/Applications/developer_key \
        -o "$out/$d.prg" > "$out/$d.build" 2>&1; then
        echo "== $d : compilation impossible"; grep ERROR "$out/$d.build"; fail=1; continue
    fi
    "$sdk/bin/monkeydo" "$out/$d.prg" "$d" -t > "$out/$d.log" 2>&1 &
    pid=$!
    for i in $(seq 90); do
        kill -0 $pid 2>/dev/null || break
        sleep 1
    done
    kill $pid 2>/dev/null || true
    echo "== $d"
    sed -n '/^RESULTS/,$p' "$out/$d.log"
    if ! grep -q "^PASSED" "$out/$d.log"; then
        echo "ECHEC, journal : $out/$d.log"; fail=1
    fi
done
exit $fail
