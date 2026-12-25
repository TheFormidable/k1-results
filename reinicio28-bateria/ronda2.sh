#!/bin/bash
# Segunda ronda en reinicio28 (lo que la batería no cubrió): audio HDMI, Brave con perfil temporal, motores, NMS hasta el menú.
O=$HOME/xnu-nvg-work/wt-diario/k1-results/reinicio28-bateria; P=$HOME/xnu-nvg-work/privado/bateria28; W=/private/tmp/claude-501/s/265645202981/scratchpad/r2web
L=$HOME/xnu-nvg-work/.gpu-lock; C=$O/checks.txt; T0=$(date "+%Y-%m-%d %H:%M:%S")
chk(){ echo "CHECK $1 $2" | tee -a $C; }
toma(){ until mkdir $L 2>/dev/null; do sleep 5; done; echo "Claude reinicio28-bateria ronda2 $1 ($(date +%T))" > $L/owner; }
suelta(){ grep -q reinicio28-bateria $L/owner 2>/dev/null && rm -rf $L; }; trap suelta EXIT
xid(){ /usr/bin/log show --start "$1" --style compact --predicate 'process == "kernel" AND (eventMessage CONTAINS "NVRM: Xid" OR eventMessage CONTAINS "hash_mismatch")' 2>/dev/null | grep -cE 'Xid|hash_mismatch'; }
vram(){ echo $(( $(ioreg -rw0 -c NVGAccelerator -d1 | grep -oE '"vramUsedBytes"=[0-9]+' | cut -d= -f2) / 1048576 )); }
para(){ [ $(xid "$T0") = 0 ] || { chk FAIL "PARADA tras $1: Xid"; exit 1; }; }

# 1 audio HDMI
system_profiler SPAudioDataType > $O/audio.txt 2>/dev/null
grep -A6 'HDMI:' $O/audio.txt | grep -q 'Default Output Device: Yes' && chk PASS "audio HDMI: dispositivo HDMI (MSI MP242L) presente y salida por omisión" || chk FAIL "audio HDMI: sin dispositivo HDMI por omisión"
afplay -t 2 /System/Library/Sounds/Glass.aiff; r=$?; chk "$([ $r = 0 ] && echo PASS || echo FAIL)" "audio HDMI: afplay rc=$r (oírlo: no verificado)"

# 2 Brave con perfil temporal
toma brave; t=$(date "+%Y-%m-%d %H:%M:%S"); U=/private/tmp/brave-r2; rm -rf $U
"/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" --user-data-dir=$U --no-first-run --no-default-browser-check --remote-debugging-port=9337 --remote-allow-origins='*' --allow-file-access-from-files "file://$W/prueba.html" > $O/brave-r2.stderr 2>&1 &
BP=$!; sleep 20
curl -s http://127.0.0.1:9337/json > $O/brave-tabs.json; ti=$(python3 -c 'import json,sys; t=[x["title"] for x in json.load(open(sys.argv[1])) if x.get("title","").startswith("R2 ")]; print(t[0] if t else "")' $O/brave-tabs.json 2>/dev/null)
screencapture -x $P/brave-prueba.png
curl -s -X PUT "http://127.0.0.1:9337/json/new?chrome://gpu" >/dev/null; sleep 6; screencapture -x $P/brave-gpu.png
kill $BP 2>/dev/null; sleep 4; kill -9 $BP 2>/dev/null; pkill -f "user-data-dir=$U" 2>/dev/null; suelta
echo "$ti" > $O/brave-r2.txt
case "$ti" in *'"webgl":"FALLO'*|"") chk FAIL "Brave WebGL2: ${ti:-sin resultado}";; *) chk PASS "Brave WebGL2: $(echo "$ti" | python3 -c 'import json,sys; r=json.loads(sys.stdin.read()[3:]); print(r["webgl"], "píxel", r.get("webglpx"))')";; esac
for k in webgpu h264 hevc; do v=$(echo "$ti" | python3 -c "import json,sys; print(json.loads(sys.stdin.read()[3:]).get('$k',''))" 2>/dev/null)
  case "$v" in OK*|t=*) chk PASS "Brave $k: $v";; *) chk FAIL "Brave $k: ${v:-sin resultado}";; esac; done
chk INFO "Brave chrome://gpu: captura brave-gpu.png (privado)"; para brave

# 3 NMS hasta el menú (2 min)
if pgrep -f "No Man.s Sky.app/Contents/MacOS" >/dev/null; then chk SKIP "NMS: ya abierto (de Isaac)"; else
  toma nms; t=$(date "+%Y-%m-%d %H:%M:%S"); open -a "No Man's Sky"; m=0
  for i in $(seq 1 12); do sleep 10; v=$(vram); [ $v -gt $m ] && m=$v; echo "$(date +%T) vram_MB=$v pid=$(pgrep -f "No Man.s Sky.app/Contents/MacOS")" >> $O/nms-r2.txt; [ $i = 10 ] && screencapture -x $P/nms-menu.png; done
  np=$(pgrep -f "No Man.s Sky.app/Contents/MacOS"); osascript -e 'tell application "No Man'"'"'s Sky" to quit' >/dev/null 2>&1; sleep 15
  pgrep -f "No Man.s Sky.app/Contents/MacOS" >/dev/null && { kill $(pgrep -f "No Man.s Sky.app/Contents/MacOS"); sleep 5; echo "cerrado con kill" >> $O/nms-r2.txt; }
  suelta; x=$(xid "$t")
  [ -n "$np" ] && [ $x = 0 ] && chk PASS "NMS hasta el menú: abrió (pid $np) 2 min, VRAM máx $m MB, 0 Xid, cerrado" || chk FAIL "NMS: pid ${np:-ninguno}, $x Xid"
fi
chk "$([ $(xid "$T0") = 0 ] && echo PASS || echo FAIL)" "ronda 2: $(xid "$T0") Xid desde $T0; WindowServer $(pgrep -x WindowServer)"
echo RONDA2_FIN
