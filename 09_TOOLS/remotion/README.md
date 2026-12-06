# BORZ Remotion — моушн-шаблон Reels

Собирает фрагменты Reels «кодом»:
- текст **за человеком**;
- слова влетают с пружиной, размытием и поворотом;
- камера медленно наезжает, на акценте — удар с тряской;
- вспышки, RGB-сдвиг, пиксели акцентного цвета.

Запускается в облачной сессии Claude (Linux). На iPhone ничего ставить не нужно.

> Тексты конкретного ролика лежат в `src/edit.json`, он **не попадает в git** (репозиторий открытый). Образец полей — `src/edit.example.json`.

## Подготовка (один раз за сессию)

```sh
cd 09_TOOLS/remotion
npm install
pip install mediapipe fonttools
apt-get install -y libegl1 libgles2          # нужно MediaPipe
mkdir -p models public/fonts
curl -L -o models/multiclass.tflite https://storage.googleapis.com/mediapipe-models/image_segmenter/selfie_multiclass_256x256/float32/latest/selfie_multiclass_256x256.tflite
```

### Шрифты

Шрифты берутся из github.com/google/fonts. Лицензия у всех — OFL.

Статичные файлы:
- `MarckScript-Regular.ttf`;
- `RussoOne-Regular.ttf`.

Вариативные — из них через fontTools делаются нужные начертания (пример — Black, wght 900):
- `Montserrat[wght].ttf` → `Montserrat-Black.ttf`;
- `Unbounded[wght].ttf` → `Unbounded-Black.ttf`.

```python
from fontTools.ttLib import TTFont; from fontTools.varLib import instancer
instancer.instantiateVariableFont(TTFont("Montserrat[wght].ttf"), {"wght": 900}).save("Montserrat-Black.ttf")
```

Положить в `public/fonts/`:
- `Montserrat-Black.ttf`;
- `Unbounded-Black.ttf`;
- `MarckScript-Regular.ttf`.

## Сборка фрагмента

1. Исходник 1080×1920 (копия `hqN.mp4` из Drive `_proxy`) → отрезок в `public/clip.mp4`:
   ```sh
   ffmpeg -ss СТАРТ -t ДЛИНА -i hq2.mp4 -c:v libx264 -crf 14 -pix_fmt yuv420p -r 25 -c:a aac -b:a 192k public/clip.mp4
   ```
2. Кадры → вырезанный человек (PNG с прозрачностью):
   ```sh
   mkdir -p frames public/person && ffmpeg -i public/clip.mp4 frames/f_%04d.png
   python3 cut_person.py frames public/person models/multiclass.tflite
   ```
3. Заполнить `src/edit.json`: кадры при 25 fps (кадр = секунда × 25).
   - `lines` — субтитры. Стиль `script` — рукописный, `big` — жирный, `accent` — жирный акцентным цветом.
   - `behind` — огромное слово за человеком.
   - `punch` — кадр удара камеры.
   - `flashes` — вспышки.
   - `pixels` — пиксели.
4. Рендер:
   ```sh
   npx remotion render src/index.jsx Borz out/borz.mp4 --codec=h264 --crf=16 --concurrency=4 \
     --browser-executable=/opt/pw-browsers/chromium_headless_shell-1243/chrome-headless-shell-linux64/chrome-headless-shell
   ```

## Правила, которые выяснили на практике

- **Текст держать ≥ 1,5 с на фразу.** Быстрее не успевают прочитать.
- **Фон не затемнять и не размывать.** Человек и фон в одной цветокоррекции, вырезку не видно. Вырезка нужна только для слова за головой.
- **Склейку ставить после конца слова.** Проверять по графику громкости, шаг 50 мс.
- **Акцентный цвет BORZ:** тёмно-красный `#B01020`.
