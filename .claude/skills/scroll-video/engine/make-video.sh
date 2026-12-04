#!/usr/bin/env bash
# make-video.sh — prepara um vídeo para scroll-video.js (modo vídeo)
# uso: ./make-video.sh <entrada> <saida.mp4> [largura=1920] [fps=30] [crf=22] [inicio=0] [fim=]
# gera:
#   saida.mp4     computador: lado maior até <largura> px (vertical 4K → 1080×1920), sem áudio, keyframe a cada 8 quadros
#   saida.jpg     capa (1º quadro), mostrada enquanto o vídeo carrega
#   saida-m.mp4   celular: recorte central vertical 9:16, até 720 px de largura (MOBILE=fit mantém o quadro inteiro)
#   saida-m.jpg   capa do celular
set -euo pipefail
IN="$1"; OUT="$2"; W="${3:-1920}"; FPS="${4:-30}"; CRF="${5:-22}"; SS="${6:-0}"; TO="${7:-}"
MOBILE="${MOBILE:-crop}"
command -v ffmpeg >/dev/null || { echo "ffmpeg não encontrado (brew install ffmpeg)"; exit 1; }
mkdir -p "$(dirname "$OUT")"
TRIM=(-ss "$SS"); [ -n "$TO" ] && TRIM+=(-to "$TO")
ENC=(-c:v libx264 -preset slow -profile:v high -g 8 -keyint_min 8 -sc_threshold 0 -bf 0 -movflags +faststart)
BASE="${OUT%.mp4}"
# computador: limita o lado maior (nunca amplia além do original)
ffmpeg -v error -y "${TRIM[@]}" -i "$IN" -an \
  -vf "fps=$FPS,scale='if(gte(iw,ih),min($W,iw),-2)':'if(gte(iw,ih),-2,min($W,ih))':flags=lanczos,format=yuv420p" -crf "$CRF" "${ENC[@]}" "$OUT"
# celular
if [ "$MOBILE" = "fit" ]; then MVF="scale='min(1280,iw)':-2:flags=lanczos"
else MVF="crop='if(gt(iw/ih,9/16),ih*9/16,iw)':'if(gt(iw/ih,9/16),ih,iw*16/9)',scale='min(720,iw)':-2:flags=lanczos"; fi
ffmpeg -v error -y "${TRIM[@]}" -i "$IN" -an \
  -vf "fps=$FPS,$MVF,format=yuv420p" -crf $((CRF + 1)) "${ENC[@]}" "$BASE-m.mp4"
ffmpeg -v error -y -i "$OUT" -frames:v 1 -q:v 3 "$BASE.jpg"
ffmpeg -v error -y -i "$BASE-m.mp4" -frames:v 1 -q:v 3 "$BASE-m.jpg"
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT")
# velocidade 1× = 4 s de vídeo por tela rolada (+ 1 tela de entrada)
L1=$(python3 -c "print(max(150, round(100 + float('$D') / 4 * 100)))")
echo "computador $(du -h "$OUT" | cut -f1) · celular $(du -h "$BASE-m.mp4" | cut -f1) · ${D}s"
echo "data-length=\"$L1\"  (velocidade 1×; 2× = metade do scroll extra, 0,5× = o dobro)"
echo "data-src=\"$OUT\" data-poster=\"$BASE.jpg\" data-src-mobile=\"$BASE-m.mp4\" data-poster-mobile=\"$BASE-m.jpg\""
