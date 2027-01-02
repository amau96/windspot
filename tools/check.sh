#!/bin/bash
# Compile des montres en parallele, sans statistiques ni publication.
# Usage : tools/check.sh [montre...]   (sans argument : toutes celles de manifest-public.xml)
set -e
cd "$(dirname "$0")/.."

if [ "$(uname)" = Darwin ]; then
    export JAVA_HOME=~/Applications/jdk-21.0.12.1+1/Contents/Home
    export PATH="$JAVA_HOME/bin:$PATH"
    export SDK=$(ls -d ~/Library/Application\ Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.3.1-* | tail -1)
    export KEY="$HOME/Applications/developer_key"
else
    # VM Linux : Java du systeme, SDK et cle de compilation dans ~/connectiq (montres : ~/.Garmin/ConnectIQ/Devices)
    export SDK=$(ls -d ~/connectiq/sdks/connectiq-sdk-lin-9.3.1* | tail -1)
    export KEY="$HOME/connectiq/developer_key"
fi
export OUT=$(mktemp -d)
python3 tools/make_buildinfo.py --no-stats >/dev/null

if [ $# -gt 0 ]; then devices="$*"; else
    devices=$(grep -oE '<iq:product id="[^"]+"' manifest-public.xml | cut -d'"' -f2)
fi

# un dossier de sortie par montre : le dossier gen/ partage melange les ressources
printf '%s\n' $devices | xargs -P ${JOBS:-8} -n 1 sh -c '
    mkdir -p "$OUT/$0"
    "$SDK/bin/monkeyc" -r -f public.jungle -d "$0" -y "$KEY" \
        -o "$OUT/$0/w.prg" > "$OUT/$0/log" 2>&1
    grep -q "BUILD SUCCESSFUL" "$OUT/$0/log" && echo "OK $0" || echo "ECHEC $0"
' > "$OUT/resultat"

ok=$(grep -c '^OK' "$OUT/resultat" || true)
ko=$(grep -c '^ECHEC' "$OUT/resultat" || true)
echo "reussies : $ok ; echecs : $ko"
if [ "$ko" != 0 ]; then
    grep '^ECHEC' "$OUT/resultat"
    echo "journaux : $OUT"
    exit 1
fi
rm -rf "$OUT"
