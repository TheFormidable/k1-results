#!/bin/bash
# al acabar cada ronda de estres.sh: con el cerrojo, los dos procesos cortos de ~/xnu-nvg-work/s11 e ioclasscount
O=~/xnu-nvg-work/wt-diario/k1-results/reinicio27-estres; L=~/xnu-nvg-work/.gpu-lock; S=~/xnu-nvg-work/s11; B=/Library/GPUBundles/NVGMetal.bundle
for r in 1 2 3 4; do
  until grep -q "SNAP despues$r\|^PARADA\|^rc=" $O/estres.out; do sleep 5; done
  grep -q '^PARADA\|^rc=' $O/estres.out && ! grep -q "SNAP despues$r" $O/estres.out && break
  until mkdir "$L" 2>/dev/null; do sleep 2; done; echo "Claude reinicio27-estres s11 r$r $(date +%T)" > $L/owner
  for p in nvgmetal_tile mpslanczos; do perl -e 'alarm 120; exec @ARGV' $S/$p $B > $O/s11-$p-r$r.txt 2>&1; echo "s11 r$r $p rc=$? $(grep -aE 'NVGMETAL_TILE (PASS|FAIL)|MPSLANCZOS (PASS|FAIL)' $O/s11-$p-r$r.txt | tail -1)"; done
  (date +%T; ioclasscount | grep -iE "nvg|xnunvg|iosurface") > $O/ioclass-r$r.txt
  echo "ioclass r$r: $(grep -E 'IOSurface =|IOSurfaceClient =|NVG' $O/ioclass-r$r.txt | tr '\n' ' ')"
  rm -rf "$L"
done
until grep -q '^rc=' $O/estres.out; do sleep 5; done
(date +%T; ioclasscount | grep -iE "nvg|xnunvg|iosurface") > $O/ioclass-final.txt; echo "vram final $(ioreg -rw0 -c NVGAccelerator -d1 | grep -oE '"vramUsedBytes"=[0-9]+')"
sleep 60
(date +%T; ioclasscount | grep -iE "nvg|xnunvg|iosurface") > $O/ioclass-final60.txt; echo "vram final+60 $(ioreg -rw0 -c NVGAccelerator -d1 | grep -oE '"vramUsedBytes"=[0-9]+')"
echo "Xid/hash total: $(/usr/bin/log show --start "$(head -c 0 /dev/null; date -r $(stat -f %m $O/estres.sh) '+%Y-%m-%d %H:%M:%S')" --style compact --predicate 'process == "kernel" AND (eventMessage CONTAINS "NVRM: Xid" OR eventMessage CONTAINS "hash_mismatch")' 2>/dev/null | grep -cE 'Xid|hash_mismatch')"
echo LADO_FIN
