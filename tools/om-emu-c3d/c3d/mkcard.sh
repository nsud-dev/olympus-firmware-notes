#!/bin/sh
# mkcard.sh CARDDIR OUT.img : fresh om-emu card with every 8.3 file under CARDDIR/OMKIT
C=$(realpath "$1"); O=$(realpath -m "$2"); cd "${OM_EMU:?set OM_EMU to an om-emu checkout}"
node emu/bin/card.mjs new "$O" --model E137 --force >/dev/null
(cd "$C" && find OMKIT -type f | grep -E '/[^/.]{1,8}(\.[^/.]{0,3})?$') | while read -r f; do node emu/bin/card.mjs put "$O" "$C/$f" "$f" >/dev/null; done
