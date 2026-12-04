#!/usr/bin/env bash
# make-film.sh — costura vários trechos num filme contínuo para scroll-video (um capítulo por trecho)
#
# uso: ./make-film.sh <saida.mp4> <seg=4.8> <fade=0.8> <grade> <trecho1> <trecho2> …
#   trecho = arquivo[@inicio-fim][!r]
#     @inicio-fim  pedaço do original em segundos (padrão: inteiro)
#     !r           toca ao contrário (drone que SOBE vira drone que DESCE)
#   seg    duração de cada capítulo no filme (o trecho é acelerado/desacelerado para caber)
#   fade   dissolve entre capítulos (sem corte seco: funciona rolando para frente e para trás)
#   grade  none | graphite (frio, dessaturado, aço) | warm (dourado suave) | cool (azul limpo)
#
# total = N*seg − (N−1)*fade. Capítulo k começa em k*(seg−fade).
# Saída 1920×1080 30 fps em alta qualidade: passe depois pelo make-video.sh.
#
# ex.: ./make-film.sh filme.mp4 4.8 0.8 graphite drone.mp4!r armazem.mp4@8-18 doca.mp4 estrada.mp4 porto.mp4@24-60
set -euo pipefail
OUT="$1"; SEG="$2"; FADE="$3"; GRADE="$4"; shift 4
[ $# -ge 2 ] || { echo "precisa de pelo menos 2 trechos"; exit 1; }
command -v ffmpeg >/dev/null || { echo "ffmpeg não encontrado (brew install ffmpeg)"; exit 1; }

case "$GRADE" in
  graphite) G="eq=saturation=0.58:contrast=1.07:brightness=-0.025:gamma=0.96,colorbalance=rs=-0.035:gs=-0.005:bs=0.045:rm=-0.02:bm=0.025:rh=-0.01:bh=0.015" ;;
  warm)     G="eq=saturation=0.85:contrast=1.04:gamma=0.98,colorbalance=rs=0.03:bs=-0.03:rh=0.02:bh=-0.02" ;;
  cool)     G="eq=saturation=0.8:contrast=1.05,colorbalance=rs=-0.02:bs=0.03" ;;
  *)        G="null" ;;
esac

INPUTS=(); FILTERS=""; i=0
for spec in "$@"; do
  rev=0; [[ "$spec" == *'!r' ]] && { rev=1; spec="${spec%!r}"; }
  file="${spec%%@*}"; range=""; [[ "$spec" == *@* ]] && range="${spec#*@}"
  [ -f "$file" ] || { echo "não achei: $file"; exit 1; }
  full=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$file")
  if [ -n "$range" ]; then s="${range%-*}"; e="${range#*-}"; else s=0; e="$full"; fi
  dur=$(python3 -c "print(max(0.1, float('$e') - float('$s')))")
  INPUTS+=(-ss "$s" -t "$dur" -i "$file")
  R=""; [ $rev = 1 ] && R="reverse,"
  FILTERS+="[$i:v]${R}setpts=(PTS-STARTPTS)*$SEG/$dur,fps=30,scale=1920:1080:force_original_aspect_ratio=increase:flags=lanczos,crop=1920:1080,setsar=1,format=yuv420p,$G,trim=duration=$SEG,setpts=PTS-STARTPTS[c$i];"
  i=$((i+1))
done

last="c0"
for ((k=1; k<i; k++)); do
  off=$(python3 -c "print(round($k*($SEG-$FADE), 3))")
  FILTERS+="[$last][c$k]xfade=transition=fade:duration=$FADE:offset=$off[x$k];"
  last="x$k"
done
FILTERS="${FILTERS%;}"

mkdir -p "$(dirname "$OUT")"
ffmpeg -v error -y "${INPUTS[@]}" -filter_complex "$FILTERS" -map "[$last]" -an \
  -c:v libx264 -preset slow -crf 15 -pix_fmt yuv420p -r 30 "$OUT"
T=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT")
echo "filme: ${T}s · $i capítulos de ${SEG}s · dissolve ${FADE}s → $OUT"
python3 - "$i" "$SEG" "$FADE" "$T" <<'PY'
import sys
n, seg, fade, T = int(sys.argv[1]), float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
print("capítulos em progresso 0–1 (use em data-from/data-to, já sem a área do dissolve):")
for k in range(n):
    a = k * (seg - fade) + (fade / 2 if k else 0)
    b = k * (seg - fade) + seg - (fade / 2 if k < n - 1 else 0)
    print(f"  {k+1:02d}: {a/T:.3f} – {b/T:.3f}")
PY
