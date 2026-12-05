#!/bin/sh
# =============================================================================
#  BORZ MEDIA STUDIO — borz_analyze.sh
#  Анализ видео и подготовка вертикальных версий 9:16 для Instagram Reels.
#
#  Что делает:
#    1. Принимает путь к видеофайлу
#    2. Получает информацию о видео (ffprobe)
#    3. Извлекает кадры для анализа: по интервалу, на склейках, контактный лист
#    4. Создаёт вертикальные версии 9:16 (crop / blur / fit)
#    5. Делает лёгкую прокси-копию (< 10 МБ) для отправки на анализ
#    6. Сохраняет всё в отдельную папку + отчёт REPORT.md
#
#  Исходный файл НЕ изменяется. Результаты пишутся только в новую папку.
#  Работает в POSIX sh: Mac, Linux, Windows (WSL / Git Bash), iPhone (a-Shell).
#
#  Использование:
#    sh borz_analyze.sh [ПАРАМЕТРЫ] ВИДЕО
#
#  Параметры:
#    -o ПАПКА    папка результатов (по умолчанию: ИМЯ_BORZ рядом с видео)
#    -i СЕК      интервал кадров для анализа (по умолчанию: авто 1/2/5 сек)
#    -t ПОРОГ    порог поиска склеек 0.1–0.9 (по умолчанию 0.3)
#    -m РЕЖИМЫ   режимы 9:16 через запятую: crop,blur,fit (по умолчанию crop,blur)
#    -s СЕК      начало фрагмента для вертикальных версий (по умолчанию 0)
#    -d СЕК      длительность фрагмента (по умолчанию — до конца)
#    -r FPS      частота кадров вертикальных версий (по умолчанию 30)
#    -F          не извлекать кадры
#    -V          не создавать вертикальные версии
#    -P          не создавать прокси-копию
#    -q          быстрый режим: только информация и кадры (= -V -P)
#    -f          перезаписать существующую папку результатов
#    -h          справка
#
#  Переменные окружения:
#    VCODEC=...  видеокодек (авто: libx264 → h264_videotoolbox → mpeg4)
#
#  Примеры:
#    sh borz_analyze.sh C1829.MP4
#    sh borz_analyze.sh -m crop,blur,fit -s 5 -d 35 C1829.MP4
#    sh borz_analyze.sh -q -i 0.5 reference.mp4
# =============================================================================
set -eu

VERSION="1.0"

usage() { awk 'NR>1 && /^#/ { sub(/^# ?/, ""); if ($0 !~ /^=+$/) print; next } NR>1 { exit }' "$0"; }
die()   { echo "ОШИБКА: $*" >&2; exit 1; }
say()   { printf '\n▶ %s\n' "$*"; }
note()  { printf '  %s\n' "$*"; }

# ---------- параметры ----------
OUT=""; INTERVAL=""; THRESH="0.3"; MODES="crop,blur"; START="0"; DUR=""; FPS="30"
DO_FRAMES=1; DO_VERT=1; DO_PROXY=1; FORCE=0

while getopts "o:i:t:m:s:d:r:FVPqfh" opt; do
  case "$opt" in
    o) OUT="$OPTARG" ;;
    i) INTERVAL="$OPTARG" ;;
    t) THRESH="$OPTARG" ;;
    m) MODES="$OPTARG" ;;
    s) START="$OPTARG" ;;
    d) DUR="$OPTARG" ;;
    r) FPS="$OPTARG" ;;
    F) DO_FRAMES=0 ;;
    V) DO_VERT=0 ;;
    P) DO_PROXY=0 ;;
    q) DO_VERT=0; DO_PROXY=0 ;;
    f) FORCE=1 ;;
    h) usage; exit 0 ;;
    *) usage; exit 1 ;;
  esac
done
shift $((OPTIND - 1))

IN="${1:-}"
[ -n "$IN" ] || { usage; exit 1; }
[ -f "$IN" ] || die "файл не найден: $IN"

is_num() { echo "$1" | grep -Eq '^[0-9]+([.][0-9]+)?$'; }
for v in "$THRESH" "$START" "$FPS"; do is_num "$v" || die "ожидалось число, получено: $v"; done
[ -z "$INTERVAL" ] || is_num "$INTERVAL" || die "-i: ожидалось число"
[ -z "$DUR" ] || is_num "$DUR" || die "-d: ожидалось число"

command -v ffmpeg  >/dev/null 2>&1 || die "ffmpeg не найден"
command -v ffprobe >/dev/null 2>&1 || die "ffprobe не найден"

# ---------- папка результатов ----------
NAME=$(basename "$IN"); BASE="${NAME%.*}"
DIR_IN=$(dirname "$IN")
[ -n "$OUT" ] || OUT="${DIR_IN}/${BASE}_BORZ"
if [ -e "$OUT" ]; then
  [ "$FORCE" = 1 ] || die "папка уже существует: $OUT (добавьте -f для перезаписи или -o другая_папка)"
  rm -rf "$OUT/info" "$OUT/frames" "$OUT/vertical" "$OUT/proxy" "$OUT/REPORT.md" "$OUT/ffmpeg.log"
fi
mkdir -p "$OUT/info" "$OUT/frames"
LOG="$OUT/ffmpeg.log"; : > "$LOG"
ff() { ffmpeg -hide_banner -nostdin -y "$@" >>"$LOG" 2>&1; }

# ---------- кодек ----------
has_encoder() { ffmpeg -hide_banner -encoders 2>/dev/null | grep -q " $1 "; }
has_filter()  { ffmpeg -hide_banner -filters  2>/dev/null | grep -q " $1 "; }
if [ -z "${VCODEC:-}" ]; then
  if has_encoder libx264; then VCODEC=libx264
  elif has_encoder h264_videotoolbox; then VCODEC=h264_videotoolbox
  else VCODEC=mpeg4; fi
fi
case "$VCODEC" in
  libx264) VQ="-c:v libx264 -preset medium -profile:v high" ;;
  h264_videotoolbox) VQ="-c:v h264_videotoolbox -profile:v high" ;;
  *) VQ="-c:v $VCODEC" ;;
esac

echo "BORZ MEDIA STUDIO — анализ видео v$VERSION"
echo "Файл:   $IN"
echo "Папка:  $OUT"
echo "Кодек:  $VCODEC"

# =============================================================================
# 1. Информация о видео
# =============================================================================
say "1/4 Информация о видео"
ffprobe -v error -show_format -show_streams -of json "$IN" > "$OUT/info/probe.json"
ffprobe -v error -show_format -show_streams "$IN" > "$OUT/info/probe.txt"

pv() { ffprobe -v error -select_streams "$1" -show_entries "$2" -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1; }
W=$(pv v:0 stream=width); H=$(pv v:0 stream=height)
[ -n "$W" ] || die "в файле нет видеопотока"
VC=$(pv v:0 stream=codec_name); PROF=$(pv v:0 stream=profile)
PIX=$(pv v:0 stream=pix_fmt); FR=$(pv v:0 stream=avg_frame_rate)
TRC=$(pv v:0 stream=color_transfer); PRI=$(pv v:0 stream=color_primaries)
ROT=$(ffprobe -v error -select_streams v:0 -show_entries stream_side_data=rotation -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1)
[ -n "$ROT" ] || ROT=$(ffprobe -v error -select_streams v:0 -show_entries stream_tags=rotate -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1)
ROT=${ROT:-0}
AC=$(pv a:0 stream=codec_name); AR=$(pv a:0 stream=sample_rate); ACH=$(pv a:0 stream=channels)
DURATION=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$IN")
BR=$(ffprobe -v error -show_entries format=bit_rate -of default=nw=1:nk=1 "$IN")
SIZE=$(wc -c < "$IN" | tr -d ' ')
CTIME=$(ffprobe -v error -show_entries format_tags=creation_time -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1)
MODEL=$(ffprobe -v error -show_entries format_tags=com.apple.quicktime.model:format_tags=model -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1)

FPS_IN=$(awk -v f="$FR" 'BEGIN{ split(f,a,"/"); if (a[2]>0) printf "%.3f", a[1]/a[2]; else print f }')
# Размер с учётом поворота (|90| или |270| → ширина и высота меняются местами)
case "$ROT" in -90|90|-270|270) DW=$H; DH=$W ;; *) DW=$W; DH=$H ;; esac
ORIENT=$(awk -v w="$DW" -v h="$DH" 'BEGIN{ r=w/h; if (r<0.9) print "вертикальное"; else if (r>1.1) print "горизонтальное"; else print "квадратное" }')
ASPECT=$(awk -v w="$DW" -v h="$DH" 'BEGIN{ printf "%.3f", w/h }')
HDR="нет (SDR)"; IS_HDR=0
case "$TRC" in arib-std-b67) HDR="да — HLG"; IS_HDR=1 ;; smpte2084) HDR="да — PQ/HDR10"; IS_HDR=1 ;; esac
case "$PIX" in *10le|*10be|*422*) BITDEPTH_NOTE="(10 бит / 4:2:2 — профессиональный формат)";; *) BITDEPTH_NOTE="";; esac
DUR_FMT=$(awk -v d="$DURATION" 'BEGIN{ m=int(d/60); s=d-m*60; printf "%d:%05.2f", m, s }')
SIZE_MB=$(awk -v s="$SIZE" 'BEGIN{ printf "%.1f", s/1048576 }')
BR_MBPS=$(awk -v b="${BR:-0}" 'BEGIN{ printf "%.1f", b/1000000 }')

note "Разрешение:   ${DW}x${DH} ($ORIENT, ${ASPECT}:1), поворот: ${ROT}°"
note "Видео:        $VC ${PROF:-} $PIX${BITDEPTH_NOTE:+ $BITDEPTH_NOTE}, ${FPS_IN} fps"
note "Цвет:         transfer=${TRC:-unknown}, primaries=${PRI:-unknown}, HDR: $HDR"
note "Аудио:        ${AC:-нет} ${AR:+$AR Гц} ${ACH:+$ACH кан.}"
note "Длительность: $DUR_FMT ($DURATION сек), размер: $SIZE_MB МБ, битрейт: $BR_MBPS Мбит/с"
[ -z "$MODEL" ] || note "Камера:       $MODEL"
[ -z "$CTIME" ] || note "Снято:        $CTIME"

# Интервал кадров: авто по длительности
if [ -z "$INTERVAL" ]; then
  INTERVAL=$(awk -v d="$DURATION" 'BEGIN{ if (d<=60) print 1; else if (d<=300) print 2; else print 5 }')
fi

# HDR → SDR (если доступен zscale)
TONE=""
if [ "$IS_HDR" = 1 ]; then
  if has_filter zscale; then
    TONE="zscale=t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,tonemap=tonemap=hable:desat=0,zscale=t=bt709:m=bt709:r=tv,format=yuv420p,"
    note "HDR будет переведён в SDR Rec.709"
  else
    note "ВНИМАНИЕ: HDR, но фильтра zscale нет — цвета в результатах могут быть бледными"
  fi
fi

# =============================================================================
# 2. Кадры для анализа
# =============================================================================
INTERVAL_N=0; SCENE_N=0; SHEETS=0
fmt_t() { awk -v t="$1" 'BEGIN{ printf "%07.2f", t }'; }

if [ "$DO_FRAMES" = 1 ]; then
  say "2/4 Кадры для анализа"
  mkdir -p "$OUT/frames/interval" "$OUT/frames/scenes"

  # 2a. Кадры по интервалу (точное время каждого кадра из showinfo)
  note "кадр каждые $INTERVAL сек…"
  ffmpeg -hide_banner -nostdin -y -i "$IN" \
    -vf "${TONE}select='isnan(prev_selected_t)+gte(t-prev_selected_t\,${INTERVAL})',showinfo,scale=540:-2" \
    -fps_mode vfr -q:v 3 "$OUT/frames/interval/_%05d.jpg" 2>&1 \
    | tee -a "$LOG" | sed -n 's/.*pts_time:\([0-9.]*\).*/\1/p' > "$OUT/frames/interval/_times.txt"
  i=0
  while read -r t; do
    i=$((i + 1)); src=$(printf '%s/frames/interval/_%05d.jpg' "$OUT" "$i")
    [ -f "$src" ] && mv "$src" "$OUT/frames/interval/t$(fmt_t "$t")s.jpg"
  done < "$OUT/frames/interval/_times.txt"
  INTERVAL_N=$i
  note "кадров по интервалу: $INTERVAL_N → frames/interval/"

  # 2b. Кадры на склейках / сменах сцены
  note "поиск смен сцены (порог $THRESH)…"
  ffmpeg -hide_banner -nostdin -y -i "$IN" \
    -vf "${TONE}select='gt(scene\,${THRESH})',showinfo,scale=540:-2" \
    -fps_mode vfr -q:v 3 "$OUT/frames/scenes/_%05d.jpg" 2>&1 \
    | tee -a "$LOG" | sed -n 's/.*pts_time:\([0-9.]*\).*/\1/p' > "$OUT/frames/scenes/_times.txt"
  i=0
  while read -r t; do
    i=$((i + 1)); src=$(printf '%s/frames/scenes/_%05d.jpg' "$OUT" "$i")
    [ -f "$src" ] && mv "$src" "$OUT/frames/scenes/cut_$(fmt_t "$t")s.jpg"
  done < "$OUT/frames/scenes/_times.txt"
  SCENE_N=$i
  cp "$OUT/frames/scenes/_times.txt" "$OUT/frames/scenes/cuts.txt"
  rm -f "$OUT/frames/interval/_times.txt" "$OUT/frames/scenes/_times.txt"
  note "смен сцены: $SCENE_N → frames/scenes/ (таймкоды: cuts.txt)"

  # 2c. Контактный лист: 4 колонки × 5 рядов на страницу, с таймкодом если есть drawtext
  COLS=4; ROWS=5; PER=$((COLS * ROWS))
  if [ "$INTERVAL_N" -gt 0 ]; then
    STAMP=""
    if has_filter drawtext; then
      STAMP=",drawtext=text='%{pts\\:hms}':x=8:y=h-th-8:fontsize=22:fontcolor=white:box=1:boxcolor=black@0.6:boxborderw=4"
    fi
    SHEET_VF="${TONE}select='isnan(prev_selected_t)+gte(t-prev_selected_t\,${INTERVAL})',scale=270:-2"
    TILE="tile=${COLS}x${ROWS}:padding=4:margin=4:color=0x111111"
    # С таймкодами (drawtext); если шрифт недоступен — без таймкодов
    if [ -z "$STAMP" ] || ! ff -i "$IN" -vf "${SHEET_VF}${STAMP},${TILE}" -fps_mode vfr -q:v 3 "$OUT/frames/contact_sheet_%02d.jpg"; then
      rm -f "$OUT"/frames/contact_sheet_*.jpg
      ff -i "$IN" -vf "${SHEET_VF},${TILE}" -fps_mode vfr -q:v 3 "$OUT/frames/contact_sheet_%02d.jpg" \
        || note "контактный лист не создан (см. ffmpeg.log)"
    fi
    SHEETS=$(ls "$OUT"/frames/contact_sheet_*.jpg 2>/dev/null | wc -l | tr -d ' ')
    note "контактных листов: $SHEETS (по $PER кадров) → frames/"
  fi
else
  say "2/4 Кадры — пропущено (-F)"
fi

# =============================================================================
# 3. Вертикальные версии 9:16
# =============================================================================
VERT_LIST=""
if [ "$DO_VERT" = 1 ]; then
  say "3/4 Вертикальные версии 9:16 (1080x1920, ${FPS} fps)"
  mkdir -p "$OUT/vertical"
  TRIM="-ss $START"; SUFFIX=""
  [ -z "$DUR" ] || TRIM="$TRIM -t $DUR"
  if [ "$START" != 0 ] || [ -n "$DUR" ]; then SUFFIX="_from${START}s${DUR:+_${DUR}s}"; fi

  if [ -n "$AC" ]; then
    AOPT="-map 0:a:0 -c:a aac -b:a 192k -ar 48000 -ac 2 -af loudnorm=I=-14:TP=-1:LRA=11"
  else
    AOPT="-an"
  fi

  OLDIFS=$IFS; IFS=','
  for mode in $MODES; do
    IFS=$OLDIFS
    case "$mode" in
      crop) VF="[0:v]${TONE}scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,setsar=1,fps=${FPS},format=yuv420p[v]" ;;
      fit)  VF="[0:v]${TONE}scale=1080:1920:force_original_aspect_ratio=decrease,pad=1080:1920:(ow-iw)/2:(oh-ih)/2:black,setsar=1,fps=${FPS},format=yuv420p[v]" ;;
      blur) VF="[0:v]${TONE}split=2[b][f];[b]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,boxblur=20:2,eq=brightness=-0.08[bg];[f]scale=1080:1920:force_original_aspect_ratio=decrease[fg];[bg][fg]overlay=(W-w)/2:(H-h)/2,setsar=1,fps=${FPS},format=yuv420p[v]" ;;
      *) note "неизвестный режим «$mode» — пропущен (crop|blur|fit)"; continue ;;
    esac
    OUTV="$OUT/vertical/${BASE}_9x16_${mode}${SUFFIX}.mp4"
    note "$mode → vertical/$(basename "$OUTV")"
    # shellcheck disable=SC2086
    if ff $TRIM -i "$IN" -filter_complex "$VF" -map "[v]" $VQ -b:v 20M -maxrate 25M -bufsize 40M \
         -g $((${FPS%.*} * 2)) -pix_fmt yuv420p -color_primaries bt709 -color_trc bt709 -colorspace bt709 \
         $AOPT -shortest -movflags +faststart "$OUTV"; then
      VERT_LIST="$VERT_LIST $mode"
    else
      note "  не удалось (см. ffmpeg.log)"
    fi
  done
  IFS=$OLDIFS
else
  say "3/4 Вертикальные версии — пропущено"
fi

# =============================================================================
# 4. Прокси-копия < 10 МБ (для отправки на анализ через Google Drive)
# =============================================================================
PROXY_FILE=""
if [ "$DO_PROXY" = 1 ]; then
  say "4/4 Прокси-копия (< 10 МБ)"
  mkdir -p "$OUT/proxy"
  # Бюджет 9.5 МБ: видеобитрейт = 9.5МБ*8/длительность − 64k звук, в пределах 120k…800k
  VBR=$(awk -v d="$DURATION" 'BEGIN{ b=int(9.5*8*1024/d - 64); if (b>800) b=800; if (b<120) b=120; print b }')
  PROXY_FILE="$OUT/proxy/${BASE}_proxy.mp4"
  if [ "$ORIENT" = "вертикальное" ]; then PSCALE="scale=-2:854"; else PSCALE="scale=-2:540"; fi
  if [ -n "$AC" ]; then PA="-map 0:a:0 -c:a aac -b:a 64k -ac 1"; else PA="-an"; fi
  case "$VCODEC" in
    libx264) PV="-c:v libx264 -preset veryfast -b:v ${VBR}k -maxrate ${VBR}k -bufsize $((VBR * 2))k" ;;
    *)       PV="-c:v $VCODEC -b:v ${VBR}k" ;;
  esac
  # shellcheck disable=SC2086
  if ff -i "$IN" -map 0:v:0 -vf "${TONE}${PSCALE},fps=15,format=yuv420p" $PV $PA -movflags +faststart "$PROXY_FILE"; then
    PSIZE=$(wc -c < "$PROXY_FILE" | tr -d ' ')
    PMB=$(awk -v s="$PSIZE" 'BEGIN{ printf "%.1f", s/1048576 }')
    note "proxy/$(basename "$PROXY_FILE") — $PMB МБ (видео ${VBR} кбит/с)"
    [ "$PSIZE" -lt 10485760 ] || note "ВНИМАНИЕ: больше 10 МБ — разрежьте видео на части (-s / -d) или см. инструкцию"
  else
    note "не удалось (см. ffmpeg.log)"; PROXY_FILE=""
  fi
else
  say "4/4 Прокси-копия — пропущено"
fi

# =============================================================================
# Отчёт
# =============================================================================
REPORT="$OUT/REPORT.md"
{
  echo "# BORZ — отчёт по видео: $NAME"
  echo
  echo "Создано: $(date '+%Y-%m-%d %H:%M') · borz_analyze.sh v$VERSION"
  echo
  echo "## Информация"
  echo
  echo "| Параметр | Значение |"
  echo "|---|---|"
  echo "| Файл | \`$NAME\` |"
  echo "| Разрешение | ${DW}×${DH} ($ORIENT, ${ASPECT}:1) |"
  echo "| Поворот | ${ROT}° |"
  echo "| Видео | $VC ${PROF:-} · $PIX${BITDEPTH_NOTE:+ $BITDEPTH_NOTE} |"
  echo "| Частота кадров | $FPS_IN fps |"
  echo "| Цвет / HDR | ${TRC:-unknown} / $HDR |"
  echo "| Аудио | ${AC:-нет} ${AR:+· $AR Гц} ${ACH:+· $ACH кан.} |"
  echo "| Длительность | $DUR_FMT ($DURATION сек) |"
  echo "| Размер / битрейт | $SIZE_MB МБ / $BR_MBPS Мбит/с |"
  [ -z "$MODEL" ] || echo "| Камера | $MODEL |"
  [ -z "$CTIME" ] || echo "| Дата съёмки | $CTIME |"
  echo
  echo "## Готовность к Reels"
  echo
  if [ "$ORIENT" = "вертикальное" ]; then echo "- Ориентация: вертикальная — подходит для 9:16"; else echo "- Ориентация: $ORIENT — нужна вертикальная версия (crop / blur / fit)"; fi
  if [ "$IS_HDR" = 1 ]; then echo "- HDR: да — для Instagram перевести в SDR"; else echo "- HDR: нет — OK"; fi
  awk -v d="$DURATION" 'BEGIN{ if (d<30) print "- Длительность меньше 30 сек — для ролика 30–40 сек нужны ещё клипы"; else if (d>40) print "- Длительность больше 40 сек — нужен отбор фрагментов"; else print "- Длительность 30–40 сек — OK" }'
  awk -v w="$DW" -v h="$DH" 'BEGIN{ if ((w<h?w:h) < 1080) print "- Разрешение ниже 1080 по короткой стороне — возможна потеря чёткости"; else print "- Разрешение достаточное для 1080×1920" }'
  echo
  if [ "$DO_FRAMES" = 1 ]; then
    echo "## Кадры"
    echo
    echo "- \`frames/interval/\` — $INTERVAL_N кадров, каждые $INTERVAL сек (имя = время в секундах)"
    echo "- \`frames/scenes/\` — $SCENE_N смен сцены (порог $THRESH), таймкоды в \`cuts.txt\`"
    echo "- \`frames/contact_sheet_NN.jpg\` — $SHEETS контактных листов"
    if [ "$SCENE_N" -gt 0 ]; then
      echo
      echo "Средняя длина сцены: $(awk -v d="$DURATION" -v c="$SCENE_N" 'BEGIN{ printf "%.2f", d/(c+1) }') сек"
    fi
    echo
  fi
  if [ -n "$VERT_LIST" ]; then
    echo "## Вертикальные версии 9:16"
    echo
    for m in $VERT_LIST; do echo "- \`vertical/${BASE}_9x16_${m}${SUFFIX:-}.mp4\` — режим $m"; done
    echo
  fi
  if [ -n "$PROXY_FILE" ]; then
    echo "## Прокси для анализа"
    echo
    echo "- \`proxy/$(basename "$PROXY_FILE")\` — загрузите в Google Drive \`1 originals/_proxy/\`"
    echo
  fi
  echo "## Технические данные"
  echo
  echo "- \`info/probe.txt\`, \`info/probe.json\` — полный вывод ffprobe"
  echo "- \`ffmpeg.log\` — журнал обработки"
} > "$REPORT"

say "Готово"
note "Отчёт: $REPORT"
note "Исходный файл не изменён."
