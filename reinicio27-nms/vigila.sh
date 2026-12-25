#!/bin/bash
# solo lectura mientras Isaac juega a No Man's Sky: VRAM, WindowServer, Xid cada 30 s; para 3 min después de cerrar el juego
O=$(dirname "$0"); T0=$(date "+%Y-%m-%d %H:%M:%S"); echo "inicio $T0" ; visto=0; fuera=0
j(){ pgrep -f "No Man.s Sky.app/Contents/MacOS" | head -1; }
while :; do
  p=$(j); v=$(ioreg -rw0 -c NVGAccelerator -d1 | grep -oE '"vramUsedBytes"=[0-9]+' | cut -d= -f2)
  echo "$(date +%T) juego=${p:--} vram_MB=$((v/1048576)) ws=$(pgrep -x WindowServer)"
  [ -n "$p" ] && { visto=1; fuera=0; } || { [ $visto = 1 ] && fuera=$((fuera+1)); }
  [ $fuera -ge 6 ] && break; sleep 30
done
echo "fin $(date +%T)"
/usr/bin/log show --start "$T0" --style compact --predicate '(process == "kernel" AND (eventMessage CONTAINS "Xid" OR eventMessage CONTAINS "hash_mismatch" OR eventMessage CONTAINS "GPUHang" OR eventMessage CONTAINS "NVRM: nvAssert" OR eventMessage CONTAINS "errno 22")) OR (subsystem BEGINSWITH "com.theformidable.xnu-nvg" AND (eventMessage CONTAINS[c] "reject" OR eventMessage CONTAINS[c] "refus" OR eventMessage CONTAINS " -2" OR eventMessage CONTAINS "GPUHang" OR eventMessage CONTAINS "errno 22" OR eventMessage CONTAINS "lost" OR eventMessage CONTAINS "FAIL"))' 2>/dev/null | grep -v '^Timestamp' > $O/alertas.log
echo "alertas: $(wc -l < $O/alertas.log) (Xid $(grep -ac 'Xid' $O/alertas.log), hash $(grep -ac hash_mismatch $O/alertas.log))"
ls -t ~/Library/Logs/DiagnosticReports /Library/Logs/DiagnosticReports 2>/dev/null | grep -iE 'NMS|No Man|WindowServer|panic' | head -5
echo VIGILA_FIN
