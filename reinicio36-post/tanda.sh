#!/bin/bash
# Batería en reinicio36 (candidato).
# sin Hz/DPMS/HDR/apps de Apple. Cerrojo de GPU por paso; espera si Strata está abierto o si el Mac despertó hace <3 min.
X=$HOME/xnu-nvg-work/wt-diario; O=$X/k1-results/reinicio36-post; P=$HOME/xnu-nvg-work/privado/post36; W=$HOME/xnu-nvg-work/bateria32-web
B=$HOME/xnu-nvg-work/bin; L=$HOME/xnu-nvg-work/.gpu-lock; C=$O/checks.txt; T0=$(date "+%Y-%m-%d %H:%M:%S")
chk(){ echo "CHECK $1 $2" | tee -a $C; }
quieto(){ while :; do
    if pgrep -f "Strata.app/Contents/MacOS" >/dev/null || pgrep -f "No Man.s Sky.app/Contents/MacOS" >/dev/null; then sleep 30; continue; fi
    w=$(pmset -g log 2>/dev/null | grep -E "^[0-9-]+ [0-9:]+ [-+][0-9]+ (Wake|DarkWake)[[:space:]]{2,}" | tail -1 | cut -c1-19)
    if [ -n "$w" ] && [ $(( $(date +%s) - $(date -j -f "%Y-%m-%d %H:%M:%S" "$w" +%s 2>/dev/null || echo 0) )) -lt 180 ]; then sleep 30; continue; fi
    break; done; }
toma(){ quieto; until mkdir $L 2>/dev/null; do sleep 10; done; echo "Claude reinicio36-post $1 ($(date +%T))" > $L/owner; }
suelta(){ grep -q reinicio36-post $L/owner 2>/dev/null && rm -rf $L; }
trap suelta EXIT
xid(){ /usr/bin/log show --start "$1" --style compact --predicate 'process == "kernel" AND (eventMessage CONTAINS "NVRM: Xid" OR eventMessage CONTAINS "hash_mismatch")' 2>/dev/null | grep -cE 'Xid|hash_mismatch'; }
vram(){ echo $(( $(ioreg -rw0 -c NVGAccelerator -d1 | grep -oE '"vramUsedBytes"=[0-9]+' | cut -d= -f2) / 1048576 )); }
snap(){ echo "SNAP $1 $(date +%T) vram_MB=$(vram) ws=$(pgrep -x WindowServer) ws_rss_MB=$(( $(ps -o rss= -p $(pgrep -x WindowServer))/1024 ))" | tee -a $O/snaps.txt; }
x0(){ local t=$1 n=$2; chk "$( [ $(xid "$t") = 0 ] && echo PASS || echo FAIL)" "$n: $(xid "$t") Xid/hash_mismatch"; }

p_tanda(){ toma tanda; local t=$(date "+%Y-%m-%d %H:%M:%S")
  NVG_TANDA_NO_DPMS=1 perl -e 'alarm 1800; exec @ARGV' bash $X/tools/tanda_final.sh pruebas --solo 10 20 30 35 36 37 38 39 40 45 46 47 48 49 50 60 61 80 > $O/tanda.out 2>&1
  local r; r=$(grep -E '^RESUMEN' $O/tanda.out | tail -1); suelta
  case "$(grep -E '^RESULTADO' $O/tanda.out | tail -1)" in *"TODO BIEN"*) chk PASS "tanda (sin 70-cuda): $r";; *) chk FAIL "tanda (sin 70-cuda): $r";; esac; x0 "$t" tanda; }

p_dlss(){ toma dlss; local t=$(date "+%Y-%m-%d %H:%M:%S")
  (cd $HOME/xnu-nvg-work/k1/metaltest-src && perl -e 'alarm 900; exec @ARGV' ./run.sh --dlss > $O/dlss.out 2>&1); echo "rc=$?" >> $O/dlss.out; suelta
  local s; s=$(grep -E '^PASS [0-9]+ FAIL [0-9]+' $O/dlss.out | tail -1 | cut -d'|' -f1)
  grep -v '^NVG_' $O/dlss.out | grep -E '^(PASS|FAIL|SKIP|UNSUPPORTED) +dlss' > $O/dlss-casos.txt
  case "$s" in *"FAIL 0"*) chk PASS "MetalTest --dlss: $s";; "") chk FAIL "MetalTest --dlss: sin resumen ($(tail -1 $O/dlss.out))";; *) chk FAIL "MetalTest --dlss: $s; $(grep '^FAIL' $O/dlss-casos.txt | awk '{print $2}' | tr '\n' ' ')";; esac
  x0 "$t" dlss; }

p_smooth(){ toma smooth; local t=$(date "+%Y-%m-%d %H:%M:%S")
  # lanzado por launchd en la sesión gráfica, como una app: hereda solo el entorno de la sesión (LaunchAgent smoothmotion)
  local pl=$P/smooth-probe.plist; rm -f $O/smooth.out
  cat > $pl <<PL
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>Label</key><string>com.theformidable.xnu-nvg.smoothprobe</string>
<key>ProgramArguments</key><array><string>/bin/sh</string><string>-c</string><string>echo "env=\$NVPRESENT_ENABLE_SMOOTH_MOTION"; NVG_VKAPPS_STATS=1 /usr/bin/perl -e 'alarm 120; exec @ARGV' $B/vkpresent_probe /Library/GPUBundles/xnu-nvg-vk/libvulkan.1.dylib 240 30; echo rc=\$?</string></array>
<key>StandardOutPath</key><string>$O/smooth.out</string><key>StandardErrorPath</key><string>$O/smooth.out</string><key>RunAtLoad</key><true/></dict></plist>
PL
  launchctl bootstrap gui/$(id -u) $pl; local i=0; until grep -q '^rc=' $O/smooth.out 2>/dev/null || [ $i -ge 150 ]; do sleep 1; i=$((i+1)); done
  launchctl bootout gui/$(id -u)/com.theformidable.xnu-nvg.smoothprobe 2>/dev/null; rm -f $pl; suelta
  local a s; a=$(grep -m1 'VKPRESENT_PROBE PASS' $O/smooth.out); s=$(grep -m1 'NVG_VKAPPS swapchain' $O/smooth.out)
  local pr=$(echo "$s" | sed -n 's/.*presented \([0-9]*\).*/\1/p')
  if [ -n "$a" ] && [ -n "$pr" ] && [ "$pr" -ge 400 ]; then chk PASS "Smooth Motion por defecto, sin variables (env de sesión=$(launchctl getenv NVPRESENT_ENABLE_SMOOTH_MOTION)): $a; $s"; else chk FAIL "Smooth Motion: ${a:-sin PASS}; ${s:-sin estadística}; $(grep -m1 -iE 'fail|error' $O/smooth.out | cut -c1-120)"; fi
  x0 "$t" "Smooth Motion"; }

p_video(){ toma video; local t=$(date "+%Y-%m-%d %H:%M:%S") V=$P/video; mkdir -p $V; rm -f $V/*.mov
  screencapture -x -v -V 6 $V/fuente.mov >/dev/null 2>&1; [ -s $V/fuente.mov ] || cp $HOME/xnu-nvg-work/privado/bateria28/video/fuente.mov $V/fuente.mov
  for pr in "Preset1920x1080 h264" "PresetHEVC1920x1080 hevc"; do set -- $pr
    perl -e 'alarm 300; exec @ARGV' avconvert --source $V/fuente.mov --preset $1 --output $V/$2.mov --replace > $O/avconvert-$2.txt 2>&1; echo "rc=$?" >> $O/avconvert-$2.txt
    perl -e 'alarm 300; exec @ARGV' avconvert --source $V/$2.mov --preset Preset1280x720 --output $V/dec-$2.mov --replace > $O/avconvert-dec-$2.txt 2>&1; echo "rc=$?" >> $O/avconvert-dec-$2.txt
  done; suelta
  for c in h264 hevc; do
    e=$(grep -q '^rc=0' $O/avconvert-$c.txt && [ -s $V/$c.mov ] && echo PASS || echo FAIL); d=$(grep -q '^rc=0' $O/avconvert-dec-$c.txt && [ -s $V/dec-$c.mov ] && echo PASS || echo FAIL)
    chk $e "vídeo codificar $c 1080p: $(mdls -raw -name kMDItemCodecs $V/$c.mov 2>/dev/null | tr -d '\n ()"') $(stat -f %z $V/$c.mov 2>/dev/null) B"
    chk $d "vídeo decodificar $c -> 720p: $(stat -f %z $V/dec-$c.mov 2>/dev/null) B"
  done; x0 "$t" vídeo; }

p_vulkan(){ toma vulkan; local t=$(date "+%Y-%m-%d %H:%M:%S")
  bash $X/tools/vulkan-apps.sh --status > $O/vulkan.txt 2>&1
  perl -e 'alarm 120; exec @ARGV' $B/vkloader > $O/vkloader.txt 2>&1; echo "rc=$?" >> $O/vkloader.txt; suelta
  grep -q '^VKLOADER PASS' $O/vkloader.txt && chk PASS "Vulkan por el cargador Khronos: $(grep -m1 '^VKLOADER PASS' $O/vkloader.txt); $(grep -m1 -iE 'deviceName|RTX' $O/vkloader.txt | cut -c1-100)" || chk FAIL "Vulkan cargador: $(grep -m1 -E 'VKLOADER|rc=' $O/vkloader.txt)"
  x0 "$t" Vulkan; }

p_brave(){ toma brave; local t=$(date "+%Y-%m-%d %H:%M:%S") U=/private/tmp/brave-r32; rm -rf $U
  "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" --user-data-dir=$U --no-first-run --no-default-browser-check --remote-debugging-port=9338 --remote-allow-origins='*' --allow-file-access-from-files "file://$W/prueba.html" > $O/brave.stderr 2>&1 &
  local BP=$!; for i in $(seq 1 30); do sleep 3; curl -s -m 3 http://127.0.0.1:9338/json/list > $O/brave-tabs.json; grep -q '"title": "R2 ' $O/brave-tabs.json && break; done
  local ti; ti=$(python3 -I -c 'import json,sys,html; t=[html.unescape(x["title"]) for x in json.load(open(sys.argv[1])) if x.get("title","").startswith("R2 ")]; print(t[0] if t else "")' $O/brave-tabs.json 2>/dev/null)
  screencapture -x $P/brave-prueba.png
  kill $BP 2>/dev/null; sleep 4; kill -9 $BP 2>/dev/null; pkill -f "user-data-dir=$U" 2>/dev/null; suelta
  echo "$ti" > $O/brave.txt
  case "$ti" in *'"webgl":"FALLO'*|"") chk FAIL "Brave WebGL2: ${ti:-sin resultado}";; *) chk PASS "Brave WebGL2: $(echo "$ti" | python3 -I -c 'import json,sys; r=json.loads(sys.stdin.read()[3:]); print(r["webgl"], "píxel", r.get("webglpx"))')";; esac
  for k in webgpu h264 hevc; do v=$(echo "$ti" | python3 -I -c "import json,sys; print(json.loads(sys.stdin.read()[3:]).get('$k',''))" 2>/dev/null)
    case "$v" in OK*) chk PASS "Brave $k: $v";; t=*) f=$(echo "$v" | sed -n 's/.*frames=\([0-9]*\).*/\1/p'); [ "${f:-0}" -gt 0 ] && chk PASS "Brave $k: $v" || chk FAIL "Brave $k: $v";; *) chk FAIL "Brave $k: ${v:-sin resultado}";; esac; done
  x0 "$t" Brave; }

p_surf(){ local f=$O/superficies.txt; echo "== $1 $(date +%T)" >> $f
  for i in 1 2; do date +%T >> $f; ioreg -l -w0 | grep -oE '"(nvgfb-flips|nvga-copy-stats)" = \{[^}]*\}' >> $f; [ $i = 1 ] && sleep 10; done; }
p_corta(){ toma corta; local t=$(date "+%Y-%m-%d %H:%M:%S"); rm -rf $L  # corta.sh coge el cerrojo ella misma
  perl -e 'alarm 1200; exec @ARGV' bash $X/tools/prueba/corta.sh $P/corta > $O/corta.out 2>&1; echo "rc=$?" >> $O/corta.out
  case "$(grep -E '^RESULTADO' $O/corta.out | tail -1)" in *"TODO BIEN"*) chk PASS "corta.sh: $(grep -E '^RESUMEN|^RESULTADO' $O/corta.out | tail -2 | tr '\n' ' ')";; *) chk FAIL "corta.sh: $(grep -E '^CHECK FAIL|^RESULTADO' $O/corta.out | tr '\n' ' ' | cut -c1-300)";; esac
  x0 "$t" corta; }
p_surf0(){ p_surf antes; }
p_surf1(){ p_surf despues; }

[ $# -gt 0 ] || set -- surf0 tanda dlss smooth video vulkan brave corta surf1
# Isaac va a dormir y despertar el Mac: espero a que lo haga (hasta 60 min) antes de usar la tarjeta
ult(){ pmset -g log 2>/dev/null | grep -E "^[0-9-]+ [0-9:]+ [-+][0-9]+ (Wake|DarkWake)[[:space:]]{2,}" | tail -1 | cut -c1-19; }
w0=$(ult); i=0; while [ "$(ult)" = "$w0" ] && [ $i -lt 120 ] && [ -z "$NO_ESPERA_SUENO" ]; do sleep 30; i=$((i+1)); done
echo "despertar visto: $(ult) (espera $((i*30)) s)" | tee -a $O/snaps.txt
snap inicio; for p in "$@"; do echo "== $p $(date +%T)"; p_$p; snap "tras-$p"; [ $(xid "$T0") = 0 ] || { chk FAIL "PARADA tras $p: Xid"; break; }; done
chk "$( [ $(xid "$T0") = 0 ] && echo PASS || echo FAIL)" "batería entera: $(xid "$T0") Xid/hash_mismatch desde $T0; WindowServer $(pgrep -x WindowServer)"
echo BATERIA_FIN
