# BORZ MEDIA STUDIO

Рабочая система для производства **Instagram Reels**: вертикальные ролики 9:16, 1080×1920, длительностью 30–40 секунд.

Проект хранится в двух местах:

| Где | Что хранится | Зачем |
|---|---|---|
| **Google Drive** — папка «Borz media stıdio» | **Медиа**: видео, аудио, фото, графика, рендеры | Большие файлы, доступ с iPhone через приложение «Файлы», общий доступ |
| **GitHub** — этот репозиторий | **Тексты**: сценарии, монтажные листы, субтитры, скрипты FFmpeg, инструкции | История версий, шаблоны, автоматизация |

> **Правило:** видео, аудио и фото в GitHub **не загружаются**. Файл `.gitignore` блокирует `.mp4`, `.mov`, `.wav`, `.mp3`, `.jpg`, `.heic`, `.png` и другие медиаформаты.

---

## Связь между Google Drive и GitHub

### Соответствие папок

| Google Drive («Borz media stıdio») | GitHub (этот репозиторий) | Что лежит на Drive | Что лежит в GitHub |
|---|---|---|---|
| `1 originals` | `01_ORIGINALS/` | Исходники со съёмки (.mov / .mp4) | Только список исходников и заметки (`.md`) |
| `2 REFERENCES` | `02_REFERENCES/` | Скачанные референсы, скриншоты | Разборы референсов, ссылки (`.md`) |
| `3 AUDIO` | `03_AUDIO/` | Музыка, звуковые эффекты (SFX), голос (VO) | Список треков, лицензии, BPM (`.md`) |
| `4 BRAND` | `04_BRAND/` | Логотипы PNG, шрифты, фирменные видео | Брендбук, цвета HEX, правила (`.md`, `.svg`) |
| `5 SCRIPTS` | `05_SCRIPTS/` | PDF/фото раскадровок (по желанию) | **Основное место**: сценарии и монтажные листы |
| `6 SUBTITLES` | `06_SUBTITLES/` | Копии готовых `.srt` для монтажа | **Основное место**: `.srt`, `.ass`, стили |
| `7 GRAPHICS` | `07_GRAPHICS/` | Плашки PNG, анимации .mov, проекты | Технические задания (ТЗ) на анимации, `.svg`, пресеты |
| `8 EXPORTS` | `08_EXPORTS/` | **Готовые ролики** и обложки | Журнал экспортов (`EXPORT_LOG.md`) |
| — (на Drive нет) | `09_TOOLS/` | — | Скрипты FFmpeg, пресеты, чек-листы |

### Как связаны файлы

Связь держится на **одинаковых именах**. Каждый ролик получает код:

```
ГГГГ-ММ-ДД_тема          например: 2026-12-05_borz-intro
```

С этим кодом создаётся подпапка и на Drive, и в GitHub:

```
Drive:   1 originals/2026-12-05_borz-intro/IMG_0412.MOV
GitHub:  05_SCRIPTS/2026-12-05_borz-intro/EDIT_v01.md      ← ссылается на IMG_0412.MOV
GitHub:  06_SUBTITLES/2026-12-05_borz-intro/SUB_v01.srt
Drive:   8 EXPORTS/2026-12-05_borz-intro/2026-12-05_borz-intro_FINAL.mp4
GitHub:  08_EXPORTS/EXPORT_LOG.md                          ← запись об экспорте
```

В монтажном листе исходник указывается **именем файла и таймкодом**, например `IMG_0412.MOV @ 00:12`. Ссылки на Drive в репозиторий не вставляются: репозиторий публичный.

### Порядок работы

```
 iPhone 16 Pro Max ──съёмка──▶ Google Drive / 1 originals
        │
        ├─ разбор референсов ──▶ GitHub / 02_REFERENCES      (docs/01)
        ├─ монтажный лист ─────▶ GitHub / 05_SCRIPTS         (docs/02)
        ├─ субтитры .srt ──────▶ GitHub / 06_SUBTITLES  ──копия──▶ Drive / 6 SUBTITLES
        ├─ ТЗ на анимацию ─────▶ GitHub / 07_GRAPHICS   ──рендер──▶ Drive / 7 GRAPHICS
        ├─ обработка FFmpeg ───  скрипты из GitHub / 09_TOOLS, медиа с Drive   (docs/05)
        └─ экспорт 9:16 ───────▶ Drive / 8 EXPORTS  +  запись в GitHub / 08_EXPORTS/EXPORT_LOG.md
```

Скрипты FFmpeg **читают и пишут файлы только в локальной рабочей папке** (на iPhone или компьютере). Папки Google Drive скрипты не меняют: готовый файл вы загружаете на Drive сами.

---

## Технические разделы

| № | Раздел | Документ | Шаблоны и инструменты |
|---|---|---|---|
| 1 | Анализ видеореференсов | [docs/01_REFERENCE_ANALYSIS.md](docs/01_REFERENCE_ANALYSIS.md) | `02_REFERENCES/REFERENCE_ANALYSIS_TEMPLATE.md`, `09_TOOLS/ffmpeg/scene_detect.sh` |
| 2 | Подготовка монтажных листов | [docs/02_EDIT_SHEETS.md](docs/02_EDIT_SHEETS.md) | `05_SCRIPTS/REELS_EDIT_SHEET_TEMPLATE.md` |
| 3 | Создание субтитров | [docs/03_SUBTITLES.md](docs/03_SUBTITLES.md) | `06_SUBTITLES/SUBTITLE_TEMPLATE.srt`, `06_SUBTITLES/BORZ_STYLE.ass`, `09_TOOLS/ffmpeg/burn_subtitles.sh` |
| 4 | Создание анимаций | [docs/04_ANIMATIONS.md](docs/04_ANIMATIONS.md) | `07_GRAPHICS/ANIMATION_SPEC_TEMPLATE.md` |
| 5 | Обработка видео через FFmpeg | [docs/05_FFMPEG.md](docs/05_FFMPEG.md) | `09_TOOLS/ffmpeg/*.sh` |
| 6 | Экспорт вертикальных видео 9:16 | [docs/06_EXPORT_9x16.md](docs/06_EXPORT_9x16.md) | `09_TOOLS/ffmpeg/reels_export.sh`, `08_EXPORTS/EXPORT_LOG.md` |
| 🔎 | Анализ видео + версии 9:16 одной командой | [docs/BORZ_ANALYZE_IPHONE.md](docs/BORZ_ANALYZE_IPHONE.md) | `09_TOOLS/ffmpeg/borz_analyze.sh` |
| 📱 | Работа с iPhone 16 Pro Max | [docs/IPHONE_16_PRO_MAX.md](docs/IPHONE_16_PRO_MAX.md) | — |

---

## Назначение папок

| Папка | Назначение |
|---|---|
| `01_ORIGINALS` | Исходники со съёмки. Сами файлы лежат на Drive, здесь только описи. Оригиналы не редактируются. |
| `02_REFERENCES` | Референсы и их разборы: хуки, ритм, склейки, приёмы. |
| `03_AUDIO` | Музыка, SFX, голос. Сами файлы на Drive, здесь список и лицензии. |
| `04_BRAND` | Фирменный стиль: логотип, шрифты, цвета, интро и аутро. |
| `05_SCRIPTS` | Сценарии и монтажные листы. |
| `06_SUBTITLES` | Субтитры `.srt` / `.ass` и их стили. |
| `07_GRAPHICS` | Графика и анимации: в GitHub — ТЗ и векторные файлы, на Drive — рендеры. |
| `08_EXPORTS` | Готовые ролики: сами файлы на Drive, здесь журнал экспортов. |
| `09_TOOLS` | Скрипты FFmpeg, пресеты, чек-листы. Есть только в GitHub. |

## Правило именования

```
ГГГГ-ММ-ДД_тема_ТИП_vNN.расширение
```

| Тип | Пример |
|---|---|
| Исходник | исходное имя с iPhone (`IMG_0412.MOV`) внутри папки ролика |
| Монтажный лист | `2026-12-05_borz-intro_EDIT_v01.md` |
| Субтитры | `2026-12-05_borz-intro_SUB_v02.srt` |
| Черновой рендер | `2026-12-05_borz-intro_EXPORT_v03.mp4` |
| Финал | `2026-12-05_borz-intro_FINAL.mp4` |

## Параметры Reels (кратко)

| Параметр | Значение |
|---|---|
| Контейнер / кодеки | MP4, H.264 High, AAC-LC 48 kHz |
| Разрешение | 1080×1920 (9:16) |
| Частота кадров | 30 fps (25 или 60 — если так снято) |
| Битрейт | 15–25 Мбит/с |
| Цвет | SDR Rec.709. HDR с iPhone переводится в SDR. |
| Громкость | около −14 LUFS, пик не выше −1 dBTP |
| Безопасная зона | текст не ближе ~250 px к верху, ~400 px к низу и ~120 px к правому краю |

Подробнее — в [docs/06_EXPORT_9x16.md](docs/06_EXPORT_9x16.md).
