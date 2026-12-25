#!/bin/bash
# reinicio27-estres: 4 rondas de tanda (sin 70-cuda, sin DPMS) y, entre rondas, abrir/cerrar Ajedrez y Mapas (si no estaban abiertas).
X=~/xnu-nvg-work/wt-diario; O=$X/k1-results/reinicio27-estres; L=~/xnu-nvg-work/.gpu-lock
T0=$(date "+%Y-%m-%d %H:%M:%S")
juego(){ pgrep -fil "No Man|NMS.exe|steamapps|minecraft|CrossOver|wine" >/dev/null; }
alertas(){ /usr/bin/log show --start "$T0" --style compact --predicate 'process == "kernel" AND (eventMessage CONTAINS "NVRM: Xid" OR eventMessage CONTAINS "hash_mismatch" OR eventMessage CONTAINS "GspRmAlloc failed")' 2>/dev/null | grep -aE 'Xid|hash_mismatch|GspRmAlloc' ; }
snap(){ local v=$(ioreg -rw0 -c NVGAccelerator -d1 | grep -oE '"vramUsedBytes"=[0-9]+' | cut -d= -f2)
  local ws=$(pgrep -x WindowServer); local rss=$(ps -o rss= -p $ws | tr -d ' ')
  local free=$(vm_stat | awk '/Pages free/{gsub("\\.","",$3);print $3}'); local wired=$(vm_stat | awk '/wired down/{gsub("\\.","",$4);print $4}')
  local k=$(/usr/bin/log show --start "$T0" --style compact --predicate 'process == "kernel" AND (eventMessage CONTAINS "NVRM" OR eventMessage CONTAINS "NVGA" OR eventMessage CONTAINS "vfd") AND (eventMessage CONTAINS[c] "fail" OR eventMessage CONTAINS[c] "error" OR eventMessage CONTAINS[c] "warn")' 2>/dev/null | grep -vc '^Timestamp')
  echo "SNAP $1 $(date +%T) vram_MB=$((v/1048576)) ws_pid=$ws ws_rss_MB=$((rss/1024)) free_pg=$free wired_pg=$wired xid_hash=$(alertas | wc -l | tr -d ' ') kern_avisos=$k"; }
toma(){ while [ -d "$L" ] || juego; do sleep 15; done; mkdir "$L" 2>/dev/null || { sleep 5; toma; return; }; echo "Claude reinicio27-estres $1 $(date +%T)" > $L/owner; }
suelta(){ rm -rf "$L"; }
trap suelta EXIT
para(){ echo "PARADA: $1"; snap final; exit 1; }
apps(){ for a in Chess Maps; do
    pgrep -x "$a" >/dev/null && { echo "app $a ya abierta: no la toco"; continue; }
    for i in 1 2 3; do open -a "$a"; sleep 12; osascript -e "tell application \"$a\" to quit" >/dev/null 2>&1; sleep 4
      pgrep -x "$a" >/dev/null && { sleep 6; pgrep -x "$a" >/dev/null && echo "app $a no se cerró con quit (la dejo)"; }; done
    echo "app $a 3 veces abrir/cerrar"; done; }
snap inicio
for r in 3 4; do
  toma ronda$r; snap antes$r
  NVG_TANDA_NO_DPMS=1 perl -e 'alarm 1500; exec @ARGV' bash $X/tools/tanda_final.sh pruebas --solo 10 20 30 35 36 37 38 39 40 45 46 47 48 49 50 60 61 80 > $O/tanda$r.out 2>&1; echo "tanda$r rc=$?"
  grep -E 'TODO BIEN|FALLOS|RESUMEN|TOTAL' $O/tanda$r.out | tail -2 | cut -c1-200
  grep -E 'CHECK FAIL' $O/tanda$r.out | cut -c1-200 | head -5
  [ -n "$(alertas)" ] && para "Xid/hash en ronda $r: $(alertas | head -2 | cut -c1-200)"
  apps; snap despues$r
  for p in nvgmetal_tile mpslanczos; do perl -e "alarm 120; exec @ARGV" ~/xnu-nvg-work/s11/$p /Library/GPUBundles/NVGMetal.bundle > $O/s11-$p-r$r.txt 2>&1; echo "s11 r$r $p rc=$? $(grep -aE "NVGMETAL_TILE (PASS|FAIL)|MPSLANCZOS (PASS|FAIL)" $O/s11-$p-r$r.txt | tail -1)"; done
  (date +%T; ioclasscount | grep -iE "nvg|xnunvg|iosurface") > $O/ioclass-r$r.txt; suelta
  [ -n "$(alertas)" ] && para "Xid/hash tras apps ronda $r"
  sleep 20
done
echo "FIN $(date +%T)"
(date +%T; ioclasscount | grep -iE "nvg|xnunvg|iosurface") > $O/ioclass-final.txt; snap final
sleep 60; (date +%T; ioclasscount | grep -iE "nvg|xnunvg|iosurface") > $O/ioclass-final60.txt; snap final60
