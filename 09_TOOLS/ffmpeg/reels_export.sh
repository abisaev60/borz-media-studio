#!/bin/sh
# BORZ MEDIA STUDIO — экспорт вертикального видео 9:16 для Instagram Reels.
#
# Использование:
#   sh reels_export.sh ВХОД.mov ВЫХОД.mp4 [crop|blur|fit]
#
#   crop — обрезать горизонтальное видео по центру до 9:16 (по умолчанию)
#   blur — видео целиком по центру, по бокам размытая копия
#   fit  — видео целиком по центру, по бокам чёрные поля
#
# Переменные окружения (необязательно):
#   FPS=30                     частота кадров на выходе
#   VBITRATE=20M               битрейт видео
#   VCODEC=libx264             на iPhone (a-Shell) можно h264_videotoolbox
#   TONEMAP=auto|on|off        HDR (HLG/PQ с iPhone) → SDR Rec.709
#   LOUDNORM=on|off            выравнивание громкости до -14 LUFS
#
# Скрипт создаёт только новый файл ВЫХОД.mp4 и не изменяет исходник.
set -eu

IN="${1:-}"; OUT="${2:-}"; MODE="${3:-crop}"
if [ -z "$IN" ] || [ -z "$OUT" ]; then
  echo "Использование: sh reels_export.sh ВХОД ВЫХОД.mp4 [crop|blur|fit]" >&2; exit 1
fi
[ -f "$IN" ] || { echo "Нет файла: $IN" >&2; exit 1; }
[ "$IN" != "$OUT" ] || { echo "ВЫХОД не должен совпадать с ВХОДОМ" >&2; exit 1; }

FPS="${FPS:-30}"; VBITRATE="${VBITRATE:-20M}"; VCODEC="${VCODEC:-libx264}"
TONEMAP="${TONEMAP:-auto}"; LOUDNORM="${LOUDNORM:-on}"

# --- HDR → SDR ---
TRC=$(ffprobe -v error -select_streams v:0 -show_entries stream=color_transfer -of default=nw=1:nk=1 "$IN" || true)
HDR=0
case "$TRC" in arib-std-b67|smpte2084) HDR=1 ;; esac
PRE=""
if [ "$TONEMAP" = "on" ] || { [ "$TONEMAP" = "auto" ] && [ "$HDR" = 1 ]; }; then
  if ffmpeg -hide_banner -filters 2>/dev/null | grep -q " zscale "; then
    PRE="zscale=t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,tonemap=tonemap=hable:desat=0,zscale=t=bt709:m=bt709:r=tv,format=yuv420p,"
    echo "HDR ($TRC) → SDR Rec.709"
  else
    echo "ВНИМАНИЕ: видео в HDR ($TRC), но в этой сборке FFmpeg нет фильтра zscale." >&2
    echo "Цвета могут быть бледными. Снимайте с выключенным HDR или экспортируйте SDR из CapCut/LumaFusion." >&2
  fi
fi

# --- Геометрия 9:16 ---
case "$MODE" in
  crop)
    VF="[0:v]${PRE}scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,setsar=1,fps=${FPS},format=yuv420p[v]" ;;
  fit)
    VF="[0:v]${PRE}scale=1080:1920:force_original_aspect_ratio=decrease,pad=1080:1920:(ow-iw)/2:(oh-ih)/2:black,setsar=1,fps=${FPS},format=yuv420p[v]" ;;
  blur)
    VF="[0:v]${PRE}split=2[b][f];[b]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,boxblur=20:2,eq=brightness=-0.08[bg];[f]scale=1080:1920:force_original_aspect_ratio=decrease[fg];[bg][fg]overlay=(W-w)/2:(H-h)/2,setsar=1,fps=${FPS},format=yuv420p[v]" ;;
  *) echo "Неизвестный режим: $MODE (crop|blur|fit)" >&2; exit 1 ;;
esac

# --- Кодек ---
case "$VCODEC" in
  libx264) VOPTS="-c:v libx264 -preset medium -profile:v high -level 4.2" ;;
  *)       VOPTS="-c:v $VCODEC -profile:v high" ;;
esac

# --- Звук ---
HAS_AUDIO=$(ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$IN" | head -n 1)
if [ -n "$HAS_AUDIO" ]; then
  if [ "$LOUDNORM" = "on" ]; then AF="-af loudnorm=I=-14:TP=-1:LRA=11"; else AF=""; fi
  AOPTS="-map 0:a:0 -c:a aac -b:a 192k -ar 48000 -ac 2 $AF"
else
  AOPTS="-an"
fi

# shellcheck disable=SC2086
ffmpeg -hide_banner -y -i "$IN" -filter_complex "$VF" -map "[v]" \
  $VOPTS -b:v "$VBITRATE" -maxrate 25M -bufsize 40M -g $((FPS*2)) \
  -color_primaries bt709 -color_trc bt709 -colorspace bt709 \
  $AOPTS -movflags +faststart "$OUT"

echo "Готово: $OUT"
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate:format=duration -of compact "$OUT"
