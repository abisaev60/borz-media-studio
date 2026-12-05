#!/bin/sh
# BORZ MEDIA STUDIO — вшивание субтитров в вертикальное видео 1080x1920.
#
# Использование:
#   sh burn_subtitles.sh ВИДЕО_9x16.mp4 СУБТИТРЫ.srt|.ass ВЫХОД.mp4
#
#   .ass — используется стиль из файла (см. 06_SUBTITLES/BORZ_STYLE.ass)
#   .srt — конвертируется в ASS с фирменным стилем BORZ (белый, чёрная обводка, по центру)
#
# Переменные окружения (необязательно):
#   FONTS_DIR=/путь   папка со шрифтами (например, копия 4 BRAND/fonts)
#   FONT=Montserrat   шрифт для .srt
#   VCODEC=libx264    на iPhone (a-Shell) можно h264_videotoolbox
set -eu

IN="${1:-}"; SUB="${2:-}"; OUT="${3:-}"
if [ -z "$IN" ] || [ -z "$SUB" ] || [ -z "$OUT" ]; then
  echo "Использование: sh burn_subtitles.sh ВИДЕО СУБТИТРЫ.srt|.ass ВЫХОД.mp4" >&2; exit 1
fi
[ -f "$IN" ] || { echo "Нет файла: $IN" >&2; exit 1; }
[ -f "$SUB" ] || { echo "Нет файла: $SUB" >&2; exit 1; }
[ "$IN" != "$OUT" ] || { echo "ВЫХОД не должен совпадать с ВХОДОМ" >&2; exit 1; }

FONT="${FONT:-Montserrat}"; VCODEC="${VCODEC:-libx264}"

# Копия субтитров во временную папку: путь без пробелов и спецсимволов для фильтра FFmpeg.
TMP=$(mktemp -d 2>/dev/null || { d="./.borz_tmp_$$"; mkdir -p "$d"; echo "$d"; })
trap 'rm -rf "$TMP"' EXIT
EXT=$(echo "${SUB##*.}" | tr 'A-Z' 'a-z')
cp "$SUB" "$TMP/subs.$EXT"

FD=""
if [ -n "${FONTS_DIR:-}" ]; then FD=":fontsdir=${FONTS_DIR}"; fi

case "$EXT" in
  ass)
    VF="subtitles=${TMP}/subs.ass${FD}" ;;
  srt)
    # SRT конвертируется в ASS с фирменным стилем BORZ (размеры в пикселях кадра 1080x1920).
    tr -d '\r' < "$TMP/subs.srt" | awk -v font="$FONT" '
      function t(x) { gsub(",", ".", x); split(x, a, ":"); return sprintf("%d:%s:%05.2f", a[1], a[2], a[3]) }
      BEGIN {
        print "[Script Info]"; print "ScriptType: v4.00+"; print "PlayResX: 1080"; print "PlayResY: 1920"
        print "WrapStyle: 0"; print "ScaledBorderAndShadow: yes"; print ""
        print "[V4+ Styles]"
        print "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding"
        print "Style: BORZ," font ",72,&H00FFFFFF,&H0000D7FF,&H00000000,&H64000000,-1,0,0,0,100,100,0,0,1,5,2,5,120,160,0,1"
        print ""; print "[Events]"
        print "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text"
      }
      /-->/ { split($0, p, " --> "); st = t(p[1]); en = t(p[2]); txt = ""; inb = 1; next }
      inb && NF == 0 { if (txt != "") print "Dialogue: 0," st "," en ",BORZ,,0,0,0,,{\\fad(80,0)}" txt; inb = 0; txt = ""; next }
      inb { txt = (txt == "" ? $0 : txt "\\N" $0) }
      END { if (inb && txt != "") print "Dialogue: 0," st "," en ",BORZ,,0,0,0,,{\\fad(80,0)}" txt }
    ' > "$TMP/subs.ass"
    VF="subtitles=${TMP}/subs.ass${FD}" ;;
  *) echo "Поддерживаются .srt и .ass" >&2; exit 1 ;;
esac

case "$VCODEC" in
  libx264) VOPTS="-c:v libx264 -preset medium -profile:v high -crf 18" ;;
  *)       VOPTS="-c:v $VCODEC -profile:v high -b:v 20M" ;;
esac

# shellcheck disable=SC2086
ffmpeg -hide_banner -y -i "$IN" -vf "$VF" $VOPTS -pix_fmt yuv420p -c:a copy -movflags +faststart "$OUT"
echo "Готово: $OUT"
