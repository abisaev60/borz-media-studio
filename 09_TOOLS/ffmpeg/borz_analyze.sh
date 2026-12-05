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
#    5. Создаёт прокси 1080p в MP4 (папка proxy/):
#         горизонтальное → вписывается в 1920×1080
#         вертикальное   → вписывается в 1080×1920
#       Соотношение сторон сохраняется: без обрезки, без растягивания, без полей.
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
#    -P          не создавать прокси 1080p
#    -p          только прокси 1080p (= -F -V)
#    -A          дополнительно лёгкая копия для анализа < 10 МБ (proxy/…_analysis.mp4)
#    -q          быстрый режим: только информация и кадры (= -V -P)
#    -f          перезаписать существующую папку результатов
#    -h          справка
#
#  Переменные окружения:
#    VCODEC=...  видеокодек (авто: libx264 → h264_videotoolbox → mpeg4)
#
#  Примеры:
#    sh borz_analyze.sh C1829.MP4
#    sh borz_analyze.sh -p C1829.MP4            # только прокси 1080p
#    sh borz_analyze.sh -p -A C1829.MP4         # прокси 1080p + копия < 10 МБ
#    sh borz_analyze.sh -m crop,blur,fit -s 5 -d 35 C1829.MP4
#    sh borz_analyze.sh -q -i 0.5 reference.mp4
# =============================================================================
set -eu

VERSION="2.0"

usage() { awk 'NR>1 && /^#/ { sub(/^# ?/, ""); if ($0 !~ /^=+$/) print; next } NR>1 { exit }' "$0"; }
die()   { printf '\nОШИБКА: %s\n' "$1" >&2; shift; for l in "$@"; do printf '  → %s\n' "$l" >&2; done; exit 1; }
say()   { printf '\n▶ %s\n' "$*"; }
note()  { printf '  %s\n' "$*"; }

# ---------- параметры ----------
OUT=""; INTERVAL=""; THRESH="0.3"; MODES="crop,blur"; START="0"; DUR=""; FPS="30"
DO_FRAMES=1; DO_VERT=1; DO_PROXY=1; DO_ANALYSIS=0; FORCE=0; FAILED=""

while getopts ":o:i:t:m:s:d:r:FVPpAqfh" opt; do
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
    p) DO_FRAMES=0; DO_VERT=0; DO_PROXY=1 ;;
    A) DO_ANALYSIS=1 ;;
    q) DO_VERT=0; DO_PROXY=0 ;;
    f) FORCE=1 ;;
    h) usage; exit 0 ;;
    :) die "параметру -$OPTARG нужно значение" "Пример: -$OPTARG ЗНАЧЕНИЕ" "Справка: sh borz_analyze.sh -h" ;;
    *) die "неизвестный параметр: -$OPTARG" "Справка: sh borz_analyze.sh -h" ;;
  esac
done
shift $((OPTIND - 1))

IN="${1:-}"
if [ $# -gt 1 ]; then
  case "$2" in -*) die "параметры нужно писать ПЕРЕД именем файла" "Правильно: sh borz_analyze.sh $2 \"$1\"" ;; esac
fi
[ $# -le 1 ] || die "передано несколько файлов: обрабатывается один файл за запуск" \
  "Имя с пробелами возьмите в кавычки: sh borz_analyze.sh \"Мой клип.mov\"" \
  "Для нескольких файлов: for f in *.MP4; do sh borz_analyze.sh \"\$f\"; done"
[ -n "$IN" ] || die "не указан видеофайл" "Пример: sh borz_analyze.sh C1829.MP4" "Справка: sh borz_analyze.sh -h"

# ---------- проверка FFmpeg ----------
if ! command -v ffmpeg >/dev/null 2>&1; then
  die "FFmpeg не найден" \
    "iPhone: откройте приложение a-Shell — ffmpeg уже встроен (проверка: ffmpeg -version)" \
    "Mac: brew install ffmpeg · Linux: sudo apt install ffmpeg · Windows: winget install ffmpeg"
fi
command -v ffprobe >/dev/null 2>&1 || die "ffprobe не найден (входит в состав FFmpeg)" "Переустановите FFmpeg или обновите a-Shell"
ffmpeg -hide_banner -version >/dev/null 2>&1 || die "FFmpeg установлен, но не запускается" "Проверьте: ffmpeg -version"

# ---------- проверка входного файла ----------
[ ! -d "$IN" ] || die "указана папка, а нужен видеофайл: $IN"
if [ ! -e "$IN" ]; then
  die "файл не найден: $IN" "Проверьте имя командой ls (регистр важен: .MP4 и .mp4 — разные имена)" \
    "Файл из Google Диска сначала скопируйте в a-Shell через приложение «Файлы»"
fi
[ -f "$IN" ] || die "это не обычный файл: $IN"
[ -r "$IN" ] || die "нет прав на чтение файла: $IN"
[ -s "$IN" ] || die "файл пустой (0 байт): $IN" "Возможно, он ещё не скачался с Google Диска — дождитесь окончания загрузки"
if ! ffprobe -v error -select_streams v:0 -show_entries stream=codec_type -of csv=p=0 "$IN" 2>/dev/null | grep -q video; then
  die "файл не читается как видео: $IN" \
    "Файл повреждён, не докачан или это не видео (проверьте: ffprobe \"$IN\")"
fi

is_num() { echo "$1" | grep -Eq '^[0-9]+([.][0-9]+)?$'; }
is_num "$THRESH"  || die "-t: порог должен быть числом, получено: $THRESH" "Пример: -t 0.3"
is_num "$START"   || die "-s: начало должно быть числом секунд, получено: $START" "Пример: -s 12"
is_num "$FPS"     || die "-r: частота кадров должна быть числом, получено: $FPS" "Пример: -r 30"
[ -z "$INTERVAL" ] || is_num "$INTERVAL" || die "-i: интервал должен быть числом секунд, получено: $INTERVAL" "Пример: -i 2"
[ -z "$DUR" ] || is_num "$DUR" || die "-d: длительность должна быть числом секунд, получено: $DUR" "Пример: -d 35"

# ---------- папка результатов ----------
NAME=$(basename "$IN"); BASE="${NAME%.*}"
DIR_IN=$(dirname "$IN")
[ -n "$OUT" ] || OUT="${DIR_IN}/${BASE}_BORZ"
if [ -e "$OUT" ]; then
  [ -d "$OUT" ] || die "по пути результатов уже есть файл: $OUT" "Укажите другую папку: -o НОВАЯ_ПАПКА"
  [ "$FORCE" = 1 ] || die "папка результатов уже существует: $OUT" \
    "Перезаписать результаты: добавьте -f" "Или сохраните в другую папку: -o НОВАЯ_ПАПКА"
  # удаляются только результаты прошлого запуска этого скрипта
  rm -rf "$OUT/info" "$OUT/frames" "$OUT/vertical" "$OUT/proxy" "$OUT/REPORT.md" "$OUT/ffmpeg.log"
fi
mkdir -p "$OUT/info" "$OUT/frames" 2>/dev/null || die "не удалось создать папку результатов: $OUT" \
  "Нет прав на запись или закончилось место. Укажите другую папку: -o НОВАЯ_ПАПКА"
LOG="$OUT/ffmpeg.log"; : > "$LOG"
ff() { ffmpeg -hide_banner -nostdin -y "$@" >>"$LOG" 2>&1; }
fail() {  # fail "этап" — сообщить об ошибке FFmpeg и показать её причину из журнала
  FAILED="$FAILED $1"
  note "ОШИБКА на этапе «$1». Последние строки ffmpeg.log:"
  tail -n 4 "$LOG" | sed 's/^/      /'
  if grep -qi "no space left" "$LOG"; then note "→ закончилось место: освободите память iPhone и запустите снова с -f"; fi
  if grep -qi "unknown encoder\|encoder not found" "$LOG"; then note "→ кодек недоступен: попробуйте VCODEC=h264_videotoolbox"; fi
}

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
ffprobe -v error -show_format -show_streams -of json "$IN" > "$OUT/info/probe.json" 2>>"$LOG" \
  || die "ffprobe не смог прочитать файл: $IN" "Подробности: $LOG"
ffprobe -v error -show_format -show_streams "$IN" > "$OUT/info/probe.txt" 2>>"$LOG" || true

pv() { ffprobe -v error -select_streams "$1" -show_entries "$2" -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1; }
W=$(pv v:0 stream=width); H=$(pv v:0 stream=height)
[ -n "$W" ] || die "в файле нет видеопотока"
VC=$(pv v:0 stream=codec_name); PROF=$(pv v:0 stream=profile)
PIX=$(pv v:0 stream=pix_fmt); FR=$(pv v:0 stream=avg_frame_rate)
TRC=$(pv v:0 stream=color_transfer); PRI=$(pv v:0 stream=color_primaries)
ROT=$(ffprobe -v error -select_streams v:0 -show_entries stream_side_data=rotation -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1)
[ -n "$ROT" ] || ROT=$(ffprobe -v error -select_streams v:0 -show_entries stream_tags=rotate -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1)
ROT=${ROT:-0}
# Соотношение сторон пикселя (SAR): у большинства камер 1:1
SAR=$(pv v:0 stream=sample_aspect_ratio)
SAR_NUM=$(awk -v s="$SAR" 'BEGIN{ n=split(s,a,":"); if (n==2 && a[1]>0 && a[2]>0) printf "%.6f", a[1]/a[2]; else print 1 }')
case "$ROT" in -90|90|-270|270) SAR_NUM=$(awk -v s="$SAR_NUM" 'BEGIN{ printf "%.6f", 1/s }') ;; esac
AC=$(pv a:0 stream=codec_name); AR=$(pv a:0 stream=sample_rate); ACH=$(pv a:0 stream=channels)
DURATION=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$IN")
BR=$(ffprobe -v error -show_entries format=bit_rate -of default=nw=1:nk=1 "$IN")
SIZE=$(wc -c < "$IN" | tr -d ' ')
CTIME=$(ffprobe -v error -show_entries format_tags=creation_time -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1)
MODEL=$(ffprobe -v error -show_entries format_tags=com.apple.quicktime.model:format_tags=model -of default=nw=1:nk=1 "$IN" 2>/dev/null | head -n 1)

FPS_IN=$(awk -v f="$FR" 'BEGIN{ split(f,a,"/"); if (a[2]>0) printf "%.3f", a[1]/a[2]; else print f }')
# Размер с учётом поворота (|90| или |270| → ширина и высота меняются местами)
case "$ROT" in -90|90|-270|270) DW=$H; DH=$W ;; *) DW=$W; DH=$H ;; esac
ORIENT=$(awk -v w="$DW" -v h="$DH" -v s="$SAR_NUM" 'BEGIN{ r=w*s/h; if (r<0.9) print "вертикальное"; else if (r>1.1) print "горизонтальное"; else print "квадратное" }')
ASPECT=$(awk -v w="$DW" -v h="$DH" -v s="$SAR_NUM" 'BEGIN{ printf "%.3f", w*s/h }')
HDR="нет (SDR)"; IS_HDR=0
case "$TRC" in arib-std-b67) HDR="да — HLG"; IS_HDR=1 ;; smpte2084) HDR="да — PQ/HDR10"; IS_HDR=1 ;; esac
case "$PIX" in *10le|*10be|*422*) BITDEPTH_NOTE="(10 бит / 4:2:2 — профессиональный формат)";; *) BITDEPTH_NOTE="";; esac
DUR_FMT=$(awk -v d="$DURATION" 'BEGIN{ m=int(d/60); s=d-m*60; printf "%d:%05.2f", m, s }')
SIZE_MB=$(awk -v s="$SIZE" 'BEGIN{ printf "%.1f", s/1048576 }')
BR_MBPS=$(awk -v b="${BR:-0}" 'BEGIN{ printf "%.1f", b/1000000 }')

note "Разрешение:   ${DW}x${DH} ($ORIENT, ${ASPECT}:1), поворот: ${ROT}°"
note "Видео:        $VC ${PROF:-} $PIX${BITDEPTH_NOTE:+ $BITDEPTH_NOTE}, ${FPS_IN} fps"
awk -v s="$SAR_NUM" 'BEGIN{ exit !(s<0.999 || s>1.001) }' && note "Пиксели:      неквадратные (SAR $SAR) — будут приведены к квадратным"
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
        || fail "контактный лист"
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
      fail "9:16 $mode"
    fi
  done
  IFS=$OLDIFS
else
  say "3/4 Вертикальные версии — пропущено"
fi

# =============================================================================
# 4. Прокси 1080p (MP4) — без обрезки и без растягивания
# =============================================================================
#   Горизонтальное/квадратное видео вписывается в 1920×1080, вертикальное — в 1080×1920.
#   Масштаб одинаковый по обеим осям (force_original_aspect_ratio=decrease), полей нет.
#   Неквадратные пиксели (SAR ≠ 1) сначала приводятся к квадратным — без искажения.
#   Видео меньше 1080p не увеличивается (не «выдумываем» пиксели).
PROXY_FILE=""; ANALYSIS_FILE=""; PW=""; PH=""
if [ "$DO_PROXY" = 1 ] || [ "$DO_ANALYSIS" = 1 ]; then
  if [ "$DO_PROXY" = 1 ]; then say "4/4 Прокси 1080p (MP4)"; else say "4/4 Копия для анализа"; fi
  mkdir -p "$OUT/proxy" 2>/dev/null || die "не удалось создать папку proxy: $OUT/proxy" "Нет прав на запись или закончилось место"

  if [ "$ORIENT" = "вертикальное" ]; then BOXW=1080; BOXH=1920; else BOXW=1920; BOXH=1080; fi
  SQ="scale=trunc(iw*sar/2)*2:ih,setsar=1"
  FIT="scale=w='min(${BOXW},iw)':h='min(${BOXH},ih)':force_original_aspect_ratio=decrease:force_divisible_by=2:flags=lanczos,setsar=1"
  if [ -n "$AC" ]; then PA="-map 0:a:0 -c:a aac -b:a 192k -ar 48000"; else PA="-an"; fi

  if [ "$DO_PROXY" = 1 ]; then
    PROXY_FILE="$OUT/proxy/${BASE}_proxy_1080p.mp4"
    [ "$PROXY_FILE" != "$IN" ] || die "внутренняя ошибка: путь прокси совпадает с оригиналом"
    case "$VCODEC" in
      libx264) PV="-c:v libx264 -preset fast -crf 20 -profile:v high -maxrate 16M -bufsize 32M" ;;
      h264_videotoolbox) PV="-c:v h264_videotoolbox -profile:v high -b:v 12M" ;;
      *) PV="-c:v $VCODEC -q:v 3" ;;
    esac
    note "вписать в ${BOXW}×${BOXH} с сохранением пропорций…"
    # shellcheck disable=SC2086
    if ff -i "$IN" -map 0:v:0 -vf "${TONE}${SQ},${FIT},format=yuv420p" $PV \
         -color_primaries bt709 -color_trc bt709 -colorspace bt709 \
         $PA -movflags +faststart -f mp4 "$PROXY_FILE"; then
      PW=$(ffprobe -v error -select_streams v:0 -show_entries stream=width -of csv=p=0 "$PROXY_FILE")
      PH=$(ffprobe -v error -select_streams v:0 -show_entries stream=height -of csv=p=0 "$PROXY_FILE")
      PMB=$(awk -v s="$(wc -c < "$PROXY_FILE" | tr -d ' ')" 'BEGIN{ printf "%.1f", s/1048576 }')
      # Проверка: пропорции совпадают с оригиналом (погрешность округления до чётных пикселей)
      ARCHK=$(awk -v w="$PW" -v h="$PH" -v ow="$DW" -v oh="$DH" -v sar="${SAR_NUM:-1}" \
        'BEGIN{ a=w/h; o=(ow*sar)/oh; d=(a>o?a-o:o-a)/o*100; printf "%.2f", d }')
      note "proxy/$(basename "$PROXY_FILE") — ${PW}×${PH}, $PMB МБ"
      if awk -v d="$ARCHK" 'BEGIN{ exit !(d<=1.0) }'; then
        note "пропорции сохранены (отклонение ${ARCHK}% — округление до чётных пикселей)"
      else
        note "ВНИМАНИЕ: пропорции отличаются на ${ARCHK}% — проверьте исходник"; FAILED="$FAILED пропорции"
      fi
      if [ "$PW" -lt "$BOXW" ] && [ "$PH" -lt "$BOXH" ]; then
        note "исходник меньше 1080p — размер сохранён, увеличение не выполнялось"
      fi
    else
      fail "прокси 1080p"; PROXY_FILE=""
    fi
  fi

  # Лёгкая копия < 10 МБ (опция -A): для отправки через Google Drive на анализ
  if [ "$DO_ANALYSIS" = 1 ]; then
    ANALYSIS_FILE="$OUT/proxy/${BASE}_analysis.mp4"
    VBR=$(awk -v d="$DURATION" 'BEGIN{ b=int(9.5*8*1024/d - 64); if (b>800) b=800; if (b<120) b=120; print b }')
    if [ "$ORIENT" = "вертикальное" ]; then ABW=540; ABH=960; else ABW=960; ABH=540; fi
    AFIT="scale=w='min(${ABW},iw)':h='min(${ABH},ih)':force_original_aspect_ratio=decrease:force_divisible_by=2,setsar=1"
    if [ -n "$AC" ]; then APA="-map 0:a:0 -c:a aac -b:a 64k -ac 1"; else APA="-an"; fi
    case "$VCODEC" in
      libx264) APV="-c:v libx264 -preset veryfast -b:v ${VBR}k -maxrate ${VBR}k -bufsize $((VBR * 2))k" ;;
      *)       APV="-c:v $VCODEC -b:v ${VBR}k" ;;
    esac
    # shellcheck disable=SC2086
    if ff -i "$IN" -map 0:v:0 -vf "${TONE}${SQ},${AFIT},fps=15,format=yuv420p" $APV $APA -movflags +faststart -f mp4 "$ANALYSIS_FILE"; then
      ASIZE=$(wc -c < "$ANALYSIS_FILE" | tr -d ' ')
      note "proxy/$(basename "$ANALYSIS_FILE") — $(awk -v s="$ASIZE" 'BEGIN{ printf "%.1f", s/1048576 }') МБ (для анализа)"
      [ "$ASIZE" -lt 10485760 ] || note "ВНИМАНИЕ: больше 10 МБ — видео слишком длинное, используйте фрагменты"
    else
      fail "копия для анализа"; ANALYSIS_FILE=""
    fi
  fi
else
  say "4/4 Прокси — пропущено"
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
  if [ -n "$PROXY_FILE" ] || [ -n "$ANALYSIS_FILE" ]; then
    echo "## Прокси"
    echo
    [ -z "$PROXY_FILE" ] || echo "- \`proxy/$(basename "$PROXY_FILE")\` — ${PW}×${PH}, MP4 H.264, пропорции исходника (без обрезки и растягивания)"
    [ -z "$ANALYSIS_FILE" ] || echo "- \`proxy/$(basename "$ANALYSIS_FILE")\` — < 10 МБ, для анализа через Google Drive \`1 originals/_proxy/\`"
    echo
  fi
  echo "## Технические данные"
  echo
  echo "- \`info/probe.txt\`, \`info/probe.json\` — полный вывод ffprobe"
  echo "- \`ffmpeg.log\` — журнал обработки"
} > "$REPORT"

if [ -n "$FAILED" ]; then
  say "Завершено с ошибками:$FAILED"
  note "Отчёт: $REPORT"
  note "Журнал: $LOG"
  note "Исходный файл не изменён."
  exit 2
fi
say "Готово"
note "Отчёт: $REPORT"
note "Исходный файл не изменён."
