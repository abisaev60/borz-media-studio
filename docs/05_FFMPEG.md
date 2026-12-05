# 5. Обработка видео через FFmpeg

**FFmpeg** — бесплатный консольный инструмент для обработки видео. Скрипты BORZ лежат в [`09_TOOLS/ffmpeg/`](../09_TOOLS/ffmpeg/) и работают на Mac, Linux, Windows (WSL/Git Bash) и на iPhone через приложение **a-Shell** (см. [IPHONE_16_PRO_MAX.md](IPHONE_16_PRO_MAX.md)).

> **Безопасность исходников:** скрипты только *читают* исходный файл и пишут **новый** файл. Если имена входа и выхода совпадают, скрипт останавливается. Работайте с **копией** файла с Google Drive в локальной папке, а не с файлом на Drive напрямую.

## Скрипты BORZ

| Скрипт | Что делает |
|---|---|
| `borz_analyze.sh [опции] ВИДЕО` | **Всё в одном**: информация, кадры, версии 9:16, прокси 1080p (MP4, пропорции исходника; `-A` — копия < 10 МБ) и отчёт в отдельной папке. Инструкция: [BORZ_ANALYZE_IPHONE.md](BORZ_ANALYZE_IPHONE.md) |
| `probe.sh ВИДЕО` | Проверяет файл на требования Reels: 1080×1920, H.264, SDR, AAC, 30–40 сек. Только чтение. |
| `reels_export.sh ВХОД ВЫХОД [crop\|blur\|fit]` | Делает вертикальный MP4 1080×1920 для Reels: HDR → SDR, −14 LUFS, faststart |
| `scene_detect.sh ВИДЕО [порог]` | Находит склейки в референсе и сохраняет кадры и таймкоды |
| `burn_subtitles.sh ВИДЕО СУБТИТРЫ ВЫХОД` | Вшивает `.srt` / `.ass` в фирменном стиле BORZ |

Запуск: `sh 09_TOOLS/ffmpeg/<скрипт>.sh …`. Скрипты написаны на POSIX `sh` (без bash), чтобы работать и в a-Shell.

### Переменные окружения

| Переменная | По умолчанию | Значение |
|---|---|---|
| `FPS` | `30` | Частота кадров на выходе |
| `VBITRATE` | `20M` | Битрейт видео |
| `VCODEC` | `libx264` | На iPhone/Mac можно `h264_videotoolbox` (аппаратное кодирование) |
| `TONEMAP` | `auto` | `auto` — HDR переводится в SDR автоматически; `on` / `off` — принудительно |
| `LOUDNORM` | `on` | Выравнивание громкости до −14 LUFS |
| `FONTS_DIR` | — | Папка со шрифтами для субтитров |

Пример: `VCODEC=h264_videotoolbox FPS=60 sh 09_TOOLS/ffmpeg/reels_export.sh in.mov out.mp4 blur`

## Шпаргалка команд

### Информация о файле

```sh
ffprobe -v error -show_entries format=duration:stream=codec_name,width,height,r_frame_rate,color_transfer -of compact in.mov
```

### Обрезка по времени (без перекодирования, мгновенно)

```sh
ffmpeg -ss 00:00:05 -to 00:00:12 -i in.mov -c copy part.mov
```

> Без перекодирования обрезка идёт по ближайшему ключевому кадру. Для точной обрезки уберите `-c copy`.

### Склейка нескольких фрагментов (одинаковые параметры)

```sh
printf "file 'part1.mp4'\nfile 'part2.mp4'\nfile 'part3.mp4'\n" > list.txt
ffmpeg -f concat -safe 0 -i list.txt -c copy joined.mp4
```

### Скорость

```sh
# ускорить в 2 раза (видео + звук)
ffmpeg -i in.mp4 -filter_complex "[0:v]setpts=0.5*PTS[v];[0:a]atempo=2.0[a]" -map "[v]" -map "[a]" fast.mp4
# замедлить до 50 % (снято в 60 fps → плавный слоумо в 30 fps)
ffmpeg -i in.mp4 -vf "setpts=2.0*PTS" -r 30 -an slow.mp4
```

### Звук

```sh
# извлечь звук для расшифровки или субтитров
ffmpeg -i in.mov -vn -ac 1 -ar 16000 voice.wav
# заменить звук музыкой (музыка обрезается по длине видео)
ffmpeg -i video.mp4 -i music.mp3 -map 0:v -map 1:a -c:v copy -c:a aac -shortest out.mp4
# смешать голос и музыку (музыка тише на 18 dB)
ffmpeg -i video.mp4 -i music.mp3 -filter_complex "[1:a]volume=-18dB[m];[0:a][m]amix=inputs=2:duration=first[a]" -map 0:v -map "[a]" -c:v copy -c:a aac out.mp4
# нормализовать громкость до −14 LUFS
ffmpeg -i in.mp4 -af loudnorm=I=-14:TP=-1:LRA=11 -c:v copy -c:a aac out.mp4
```

### Обложка и кадры

```sh
# один кадр на 3-й секунде — для обложки
ffmpeg -ss 3 -i in.mp4 -frames:v 1 -q:v 2 cover.jpg
# превью: кадр каждую секунду
ffmpeg -i in.mp4 -vf fps=1,scale=270:-2 thumbs_%03d.jpg
```

### Логотип и графика

```sh
ffmpeg -i in.mp4 -i logo.png -filter_complex "[1:v]scale=180:-1[l];[0:v][l]overlay=W-w-140:260" -c:a copy out.mp4
```

Другие примеры анимаций — в [04_ANIMATIONS.md](04_ANIMATIONS.md).

### Лёгкая цветокоррекция

```sh
ffmpeg -i in.mp4 -vf "eq=contrast=1.08:saturation=1.15:brightness=0.02" -c:a copy graded.mp4
# применить LUT (.cube из 09_TOOLS или 4 BRAND)
ffmpeg -i in.mp4 -vf "lut3d=borz.cube" -c:a copy graded.mp4
```

### Пакетная обработка папки

```sh
for f in *.MOV; do sh 09_TOOLS/ffmpeg/reels_export.sh "$f" "${f%.*}_9x16.mp4" crop; done
```

## Типовой сценарий

```
1. Скопировать исходники с Drive (1 originals/<код>) в локальную папку
2. sh probe.sh IMG_0412.MOV                         — что за файл
3. смонтировать в CapCut / LumaFusion  или  обрезать и склеить через FFmpeg
4. sh reels_export.sh montage.mov ролик_9x16.mp4    — 1080×1920, SDR, −14 LUFS
5. sh burn_subtitles.sh ролик_9x16.mp4 SUB_v01.srt ролик_FINAL.mp4
6. sh probe.sh ролик_FINAL.mp4                      — финальная проверка
7. Загрузить ролик_FINAL.mp4 на Drive → 8 EXPORTS/<код>/ (вручную)
8. Добавить запись в GitHub → 08_EXPORTS/EXPORT_LOG.md
```

## Если что-то не работает

| Ошибка | Решение |
|---|---|
| `Unknown encoder 'libx264'` | `VCODEC=h264_videotoolbox` (iPhone/Mac) или `VCODEC=h264` |
| `No such filter: 'zscale'` / бледные цвета | Снимайте без HDR или экспортируйте SDR из CapCut/LumaFusion |
| `No such filter: 'subtitles'` | Сборка без libass: вшейте субтитры в CapCut |
| Шрифт не тот | Укажите `FONTS_DIR=` с файлами шрифта |
| Видео с iPhone повёрнуто | FFmpeg учитывает поворот автоматически. Если нет — добавьте `-vf transpose=1` |
