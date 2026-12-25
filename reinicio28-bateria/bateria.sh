#!/bin/bash
# Batería completa en reinicio28 (Isaac 25-dic 09:08Z: "testea absolutamente todo", se fue a dormir). Sin instalar, sin
# reiniciar, sin dormir el Mac, sin sudo. Cierra solo lo que abre. Cerrojo de la GPU por paso. Uso: bateria.sh [PASOS...]
X=$HOME/xnu-nvg-work/wt-diario; O=$X/k1-results/reinicio28-bateria; P=$HOME/xnu-nvg-work/privado/bateria28
L=$HOME/xnu-nvg-work/.gpu-lock; C=$O/checks.txt; T0=$(date "+%Y-%m-%d %H:%M:%S")
chk(){ echo "CHECK $1 $2" | tee -a $C; }
toma(){ until mkdir $L 2>/dev/null; do sleep 5; done; echo "Claude reinicio28-bateria $1 ($(date +%T))" > $L/owner; }
suelta(){ grep -q reinicio28-bateria $L/owner 2>/dev/null && rm -rf $L; }
trap suelta EXIT
xid(){ /usr/bin/log show --start "$1" --style compact --predicate 'process == "kernel" AND (eventMessage CONTAINS "NVRM: Xid" OR eventMessage CONTAINS "hash_mismatch")' 2>/dev/null | grep -cE 'Xid|hash_mismatch'; }
vram(){ echo $(( $(ioreg -rw0 -c NVGAccelerator -d1 | grep -oE '"vramUsedBytes"=[0-9]+' | cut -d= -f2) / 1048576 )); }
snap(){ echo "SNAP $1 $(date +%T) vram_MB=$(vram) ws=$(pgrep -x WindowServer) ws_rss_MB=$(( $(ps -o rss= -p $(pgrep -x WindowServer))/1024 ))" | tee -a $O/snaps.txt; }
abierta(){ pgrep -xq "$1"; }
cierra(){ osascript -e "tell application \"$1\" to quit" >/dev/null 2>&1; sleep 3; }
cap(){ screencapture -x "$P/$1.png"; echo "$P/$1.png $(stat -f %z "$P/$1.png" 2>/dev/null)" >> $O/capturas.txt; }

p_tanda(){ toma tanda; local t=$(date "+%Y-%m-%d %H:%M:%S")
  NVG_TANDA_NO_DPMS=1 perl -e 'alarm 1800; exec @ARGV' bash $X/tools/tanda_final.sh pruebas --solo 10 20 30 35 36 37 38 39 40 45 46 47 48 49 50 60 61 80 > $O/tanda.out 2>&1
  local r; r=$(grep -E '^RESUMEN' $O/tanda.out | tail -1); suelta
  case "$(grep -E '^RESULTADO' $O/tanda.out | tail -1)" in *"TODO BIEN"*) chk PASS "tanda: $r";; *) chk FAIL "tanda: $r";; esac
  chk "$( [ $(xid "$t") = 0 ] && echo PASS || echo FAIL)" "tanda: $(xid "$t") Xid/hash_mismatch"; }

p_pantallas(){ local t=$(date "+%Y-%m-%d %H:%M:%S") ya=; abierta "System Settings" && ya=1
  [ -n "$ya" ] && { chk SKIP "Pantallas: Ajustes ya estaba abierto (de Isaac), no lo toco"; return; }
  open "x-apple.systempreferences:com.apple.Displays-Settings.extension"; sleep 20; cap pantallas
  /usr/bin/log show --start "$t" --style compact --predicate 'subsystem == "com.apple.MonitorPanels" OR process == "DisplaysExt"' 2>/dev/null | grep -v '^Timestamp' > $O/pantallas-log.txt
  cierra "System Settings"
  if grep -q '_defaultMode is nil' $O/pantallas-log.txt; then chk FAIL "Pantallas: \"_defaultMode is nil\" ($(grep -c '_defaultMode is nil' $O/pantallas-log.txt) veces)"
  else chk PASS "Pantallas: sin \"_defaultMode is nil\" (ver captura pantallas.png)"; fi; }

p_hdr(){ toma hdr; local t=$(date "+%Y-%m-%d %H:%M:%S") B=$HOME/xnu-nvg-work/bin/hdr
  xcrun clang -Wall -o $B $X/tools/pruebas/hdr.c -framework CoreGraphics 2>>$O/hdr.txt || { suelta; chk FAIL "HDR: hdr.c no compila"; return; }
  ( sleep 10; screencapture -x "$P/hdr-encendido.png"; sleep 10; echo ) | perl -e 'alarm 120; exec @ARGV' $B > $O/hdr.txt 2>&1
  sleep 3; cap hdr-despues; suelta
  /usr/bin/log show --start "$t" --style compact --predicate 'process == "kernel" AND eventMessage CONTAINS "NVGFB"' 2>/dev/null | grep -aiE 'hdr|infoframe|colorimetry|eotf|bpc' | grep -v '^Timestamp' > $O/hdr-kernel.txt
  grep -q 'Con HDR: HDR encendido' $O/hdr.txt && grep -q 'Restaurado: HDR apagado' $O/hdr.txt && chk PASS "HDR por software: encendido 20 s y restaurado ($(grep -E '^(Con HDR|Restaurado)' $O/hdr.txt | tr '\n' ' '))" || chk FAIL "HDR: $(tr '\n' ' ' < $O/hdr.txt | cut -c1-200)"
  chk "$( [ $(xid "$t") = 0 ] && echo PASS || echo FAIL)" "HDR: $(xid "$t") Xid"; }

p_video(){ toma video; local t=$(date "+%Y-%m-%d %H:%M:%S") V=$P/video; mkdir -p $V; rm -f $V/*.mov $V/*.mp4
  screencapture -x -v -V 6 $V/fuente.mov >/dev/null 2>&1
  [ -s $V/fuente.mov ] || { suelta; chk FAIL "vídeo: no se pudo grabar la fuente"; return; }
  for pr in "Preset1920x1080 h264" "PresetHEVC1920x1080 hevc"; do set -- $pr
    perl -e 'alarm 300; exec @ARGV' avconvert --source $V/fuente.mov --preset $1 --output $V/$2.mov --replace > $O/avconvert-$2.txt 2>&1; echo "rc=$?" >> $O/avconvert-$2.txt
    perl -e 'alarm 300; exec @ARGV' avconvert --source $V/$2.mov --preset Preset1280x720 --output $V/dec-$2.mov --replace > $O/avconvert-dec-$2.txt 2>&1; echo "rc=$?" >> $O/avconvert-dec-$2.txt
  done; suelta
  /usr/bin/log show --start "$t" --style compact --predicate 'subsystem BEGINSWITH "com.theformidable.xnu-nvg" AND (eventMessage CONTAINS[c] "encoder" OR eventMessage CONTAINS[c] "decoder" OR eventMessage CONTAINS[c] "session")' 2>/dev/null | grep -v '^Timestamp' > $O/video-log.txt
  for c in h264 hevc; do
    e=$(grep -q '^rc=0' $O/avconvert-$c.txt && [ -s $V/$c.mov ] && echo PASS || echo FAIL); d=$(grep -q '^rc=0' $O/avconvert-dec-$c.txt && [ -s $V/dec-$c.mov ] && echo PASS || echo FAIL)
    chk $e "vídeo codificar $c: $(afinfo $V/$c.mov 2>/dev/null | head -0)$(mdls -raw -name kMDItemCodecs $V/$c.mov 2>/dev/null | tr -d '\n ()"') $(stat -f %z $V/$c.mov 2>/dev/null) B"
    chk $d "vídeo decodificar $c -> 720p: $(stat -f %z $V/dec-$c.mov 2>/dev/null) B"
  done
  chk INFO "vídeo, sesiones NVGVideo en el registro: $(grep -ciE 'encoder' $O/video-log.txt) líneas de codificador, $(grep -ciE 'decoder' $O/video-log.txt) de decodificador"
  chk "$( [ $(xid "$t") = 0 ] && echo PASS || echo FAIL)" "vídeo: $(xid "$t") Xid"; }

p_vulkan(){ toma vulkan; local t=$(date "+%Y-%m-%d %H:%M:%S")
  bash $X/tools/vulkan-apps.sh --status > $O/vulkan.txt 2>&1
  perl -e 'alarm 120; exec @ARGV' $X/build/test_inproc_icd /Library/GPUBundles/libnvg_vkapps.dylib 3 >> $O/vulkan.txt 2>&1; echo "rc=$?" >> $O/vulkan.txt; suelta
  grep -q 'INPROC_SMOKE PASS' $O/vulkan.txt && chk PASS "Vulkan apps (libnvg_vkapps): $(grep -m1 'INPROC_SMOKE PASS' $O/vulkan.txt | cut -c1-150)" || chk FAIL "Vulkan: $(grep -m1 -E 'FAIL|rc=' $O/vulkan.txt | cut -c1-150)"
  chk "$( [ $(xid "$t") = 0 ] && echo PASS || echo FAIL)" "Vulkan: $(xid "$t") Xid"; }

p_apps(){ local t=$(date "+%Y-%m-%d %H:%M:%S")
  for a in Chess Maps Freeform Calculator Weather "Font Book"; do
    abierta "$a" && { chk SKIP "app $a: ya abierta (de Isaac)"; continue; }
    toma "app $a"; open -a "$a" 2>/dev/null || { suelta; chk SKIP "app $a: no está"; continue; }; sleep 12
    cap "app-$(echo $a | tr ' ' _)"; pid=$(pgrep -x "$a"); cierra "$a"; sleep 2; suelta
    [ -n "$pid" ] && chk PASS "app $a: abrió (pid $pid), capturada y cerrada" || chk FAIL "app $a: no llegó a abrir"
  done
  ls -t ~/Library/Logs/DiagnosticReports 2>/dev/null | head -20 | while read f; do [ ~/Library/Logs/DiagnosticReports/"$f" -nt $O/bateria.sh ] && echo "$f"; done > $O/apps-caidas.txt
  chk "$( [ -s $O/apps-caidas.txt ] && echo FAIL || echo PASS)" "apps: informes de caída nuevos: $(wc -l < $O/apps-caidas.txt)"
  chk "$( [ $(xid "$t") = 0 ] && echo PASS || echo FAIL)" "apps: $(xid "$t") Xid"; }

p_hz(){ toma hz; local t=$(date "+%Y-%m-%d %H:%M:%S")
  swift -e 'import CoreGraphics; import Foundation
let d = CGMainDisplayID(); let o = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
let ms = CGDisplayCopyAllDisplayModes(d, o) as! [CGDisplayMode]; let a = CGDisplayCopyDisplayMode(d)!
func pon(_ m: CGDisplayMode) { var c: CGDisplayConfigRef?; CGBeginDisplayConfiguration(&c); CGConfigureDisplayWithDisplayMode(c, d, m, nil)
  let t0 = Date(); let e = CGCompleteDisplayConfiguration(c, .forSession); Thread.sleep(forTimeInterval: 3)
  let n = CGDisplayCopyDisplayMode(d)!; print("a \(String(format:"%.2f", m.refreshRate)) Hz: err \(e.rawValue), \(String(format:"%.1f", Date().timeIntervalSince(t0) - 3)) s, ahora id \(n.ioDisplayModeID) \(String(format:"%.2f", n.refreshRate))") }
let w = ms.filter { $0.pixelWidth == a.pixelWidth && $0.pixelHeight == a.pixelHeight && $0.ioDisplayModeID != a.ioDisplayModeID }
print("inicio id \(a.ioDisplayModeID) \(String(format:"%.2f", a.refreshRate)) Hz")
for m in w.prefix(3) { pon(m) }; pon(a)' > $O/hz.txt 2>&1; suelta
  grep -q 'err [^0]' $O/hz.txt && chk FAIL "cambio de Hz: $(tr '\n' ' ' < $O/hz.txt | cut -c1-220)" || chk PASS "cambio de Hz: $(grep -c '^a ' $O/hz.txt) cambios, err 0; $(tail -1 $O/hz.txt)"
  chk "$( [ $(xid "$t") = 0 ] && echo PASS || echo FAIL)" "Hz: $(xid "$t") Xid"; }

p_dpms(){ toma dpms; local t=$(date "+%Y-%m-%d %H:%M:%S")
  pmset displaysleepnow; sleep 10; caffeinate -u -t 5; sleep 6; cap dpms-despues; suelta
  /usr/bin/log show --start "$t" --style compact --predicate 'process == "kernel" AND eventMessage CONTAINS "NVGFB"' 2>/dev/null | grep -aiE 'dpms|power|wake|head' | grep -v '^Timestamp' > $O/dpms.txt
  grep -qiE 'DPMS.*(off|3)' $O/dpms.txt && grep -qiE 'DPMS.*(on|0)' $O/dpms.txt && chk PASS "apagar/encender pantalla: $(grep -ci dpms $O/dpms.txt) líneas DPMS, ver dpms.txt" || chk INFO "apagar/encender pantalla: $(wc -l < $O/dpms.txt) líneas NVGFB; revisar dpms.txt y dpms-despues.png"
  chk "$( [ $(xid "$t") = 0 ] && echo PASS || echo FAIL)" "DPMS: $(xid "$t") Xid"; }

[ $# -gt 0 ] || set -- tanda pantallas hdr video vulkan apps hz dpms
snap inicio; for p in "$@"; do echo "== $p $(date +%T)"; p_$p; snap "tras-$p"; [ $(xid "$T0") = 0 ] || { chk FAIL "PARADA tras $p: Xid"; break; }; done
chk "$( [ $(xid "$T0") = 0 ] && echo PASS || echo FAIL)" "batería entera: $(xid "$T0") Xid/hash_mismatch desde $T0; WindowServer $(pgrep -x WindowServer)"
echo BATERIA_FIN
