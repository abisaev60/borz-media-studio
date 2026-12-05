# 09_TOOLS — инструменты BORZ MEDIA STUDIO

Эта папка есть только в GitHub, на Google Drive её нет.

| Путь | Что это | Документация |
|---|---|---|
| `ffmpeg/borz_analyze.sh` | **Главный инструмент**: информация, кадры для анализа, версии 9:16 и прокси 1080p (MP4, без обрезки и растягивания) в одной папке | [docs/BORZ_ANALYZE_IPHONE.md](../docs/BORZ_ANALYZE_IPHONE.md) |
| `ffmpeg/probe.sh` | Проверка файла на требования Reels (только чтение) | [docs/05_FFMPEG.md](../docs/05_FFMPEG.md) |
| `ffmpeg/reels_export.sh` | Экспорт 1080×1920 9:16: crop / blur / fit, HDR → SDR, −14 LUFS | [docs/06_EXPORT_9x16.md](../docs/06_EXPORT_9x16.md) |
| `ffmpeg/scene_detect.sh` | Поиск склеек в референсе: кадры и таймкоды | [docs/01_REFERENCE_ANALYSIS.md](../docs/01_REFERENCE_ANALYSIS.md) |
| `ffmpeg/burn_subtitles.sh` | Вшивание `.srt` / `.ass` в фирменном стиле | [docs/03_SUBTITLES.md](../docs/03_SUBTITLES.md) |

Скрипты написаны на POSIX `sh` и работают на Mac, Linux и в a-Shell на iPhone ([docs/IPHONE_16_PRO_MAX.md](../docs/IPHONE_16_PRO_MAX.md)).
Исходные файлы скрипты не изменяют: результат всегда записывается в новый файл.
