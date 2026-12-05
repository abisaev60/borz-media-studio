#!/bin/sh
# BORZ MEDIA STUDIO — проверка файла на соответствие требованиям Reels.
#
# Использование:
#   sh probe.sh ВИДЕО.mp4
#
# Только читает файл и ничего не изменяет.
set -eu
IN="${1:-}"
[ -n "$IN" ] && [ -f "$IN" ] || { echo "Использование: sh probe.sh ВИДЕО" >&2; exit 1; }

get() { ffprobe -v error -select_streams "$1" -show_entries "$2" -of default=nw=1:nk=1 "$IN" | head -n 1; }

W=$(get v:0 stream=width); H=$(get v:0 stream=height)
VC=$(get v:0 stream=codec_name); FR=$(get v:0 stream=r_frame_rate)
PIX=$(get v:0 stream=pix_fmt); TRC=$(get v:0 stream=color_transfer)
AC=$(get a:0 stream=codec_name || true); AR=$(get a:0 stream=sample_rate || true)
DUR=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$IN")
BR=$(ffprobe -v error -show_entries format=bit_rate -of default=nw=1:nk=1 "$IN")
FPS=$(awk -v f="$FR" 'BEGIN{ split(f,a,"/"); if (a[2]>0) printf "%.2f", a[1]/a[2]; else print f }')

ok()  { printf '  [OK]  %s\n' "$1"; }
bad() { printf '  [!!]  %s\n' "$1"; }

echo "Файл: $IN"
echo "  Видео: $VC ${W}x${H} ${FPS} fps, $PIX, transfer=${TRC:-unknown}"
echo "  Аудио: ${AC:-нет} ${AR:-}"
echo "  Длительность: $DUR сек, битрейт: $((BR/1000)) кбит/с"
echo "Проверка Reels:"
[ "$W" = 1080 ] && [ "$H" = 1920 ] && ok "1080x1920 (9:16)" || bad "Разрешение ${W}x${H}, нужно 1080x1920"
[ "$VC" = h264 ] && ok "Кодек H.264" || bad "Кодек $VC, рекомендуется H.264"
[ "$PIX" = yuv420p ] && ok "yuv420p" || bad "Пиксельный формат $PIX, нужен yuv420p"
case "$TRC" in arib-std-b67|smpte2084) bad "HDR ($TRC): переведите в SDR (reels_export.sh)";; *) ok "SDR";; esac
[ "${AC:-}" = aac ] && ok "Звук AAC" || bad "Звук: ${AC:-нет}, нужен AAC"
awk -v d="$DUR" 'BEGIN{ exit !(d>=30 && d<=40) }' && ok "Длительность 30–40 сек" || bad "Длительность $DUR сек (цель BORZ 30–40)"
awk -v f="$FPS" 'BEGIN{ exit !(f>=23 && f<=60) }' && ok "Частота кадров $FPS" || bad "Частота кадров $FPS"
