#!/bin/bash
# Fails when a compiled SDK object contains the name of a URL scheme App Review rejects an app for.
#
# Why: the review reads the binary, not the code, so a name that is only there to be refused still gets the host
# app rejected (guideline 2.5.2). Takes the folder of a Release build's products; CI runs it on every change.
set -euo pipefail

products="${1:?usage: check-binary-strings.sh <build products folder>}"
found=0
for name in KontextVideoSDK KontextVideoTTSDK KontextKit; do
    object="$products/$name.o"
    [ -f "$object" ] || { echo "::error::$object is missing: nothing was checked"; exit 1; }
    if strings -a "$object" | grep -iE 'itms-services|app-prefs|^prefs(:.*)?$'; then
        echo "::error::$name.o contains the scheme names above; refuse them by pattern (LinkOpener.isRefusedFamily)"
        found=1
    fi
done
exit "$found"
