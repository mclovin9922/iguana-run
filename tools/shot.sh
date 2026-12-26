#!/bin/sh
# tools/shot.sh out.png shot=beach [t=..] : renders one frame of a scripted match
out=$1; shift; a=""; for k in "$@"; do a="$a --$k"; done
${GODOT:-gd} --path . --rendering-method ${R:-mobile} --resolution ${RES:-1180x545} -- $a --out=$out 2>&1 | grep -v cpu-note | grep -E 'ERROR|SCRIPT|at:|rror|SHADER' | head -${N:-12}
