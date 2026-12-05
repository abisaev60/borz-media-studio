#!/bin/sh
# BORZ MEDIA STUDIO — поиск склеек в видеореференсе.
#
# Использование:
#   sh scene_detect.sh РЕФЕРЕНС.mp4 [ПОРОГ]
#
# ПОРОГ: 0.2 — чувствительно, 0.3 — по умолчанию, 0.4 — только резкие склейки.
# Результат (рядом с файлом, в папке ИМЯ_scenes/):
#   scene_000.jpg      — первый кадр
#   scene_001.jpg ...  — кадр после каждой склейки
#   cuts.txt           — таймкоды склеек (сек)
#   summary.txt        — длительность, число склеек, средняя длина кадра
set -eu

IN="${1:-}"; TH="${2:-0.3}"
[ -n "$IN" ] && [ -f "$IN" ] || { echo "Использование: sh scene_detect.sh ВИДЕО [ПОРОГ]" >&2; exit 1; }

BASE="${IN%.*}"; DIR="${BASE}_scenes"
mkdir -p "$DIR"

ffmpeg -hide_banner -loglevel error -y -i "$IN" -frames:v 1 -vf "scale=360:-2" "$DIR/scene_000.jpg"

ffmpeg -hide_banner -i "$IN" \
  -vf "select='gt(scene,${TH})',showinfo,scale=360:-2" -fps_mode vfr \
  -start_number 1 "$DIR/scene_%03d.jpg" 2>&1 \
  | sed -n 's/.*pts_time:\([0-9.]*\).*/\1/p' > "$DIR/cuts.txt"

DUR=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$IN")
CUTS=$(wc -l < "$DIR/cuts.txt" | tr -d ' ')
AVG=$(awk -v d="$DUR" -v c="$CUTS" 'BEGIN{ printf "%.2f", d/(c+1) }')

{
  echo "Файл:               $IN"
  echo "Длительность:       $DUR сек"
  echo "Порог:              $TH"
  echo "Склеек:             $CUTS"
  echo "Кадров (сцен):      $((CUTS+1))"
  echo "Средняя длина кадра: $AVG сек"
  echo
  echo "Таймкоды склеек (сек):"
  cat "$DIR/cuts.txt"
} > "$DIR/summary.txt"

cat "$DIR/summary.txt"
echo
echo "Кадры сцен: $DIR/"
