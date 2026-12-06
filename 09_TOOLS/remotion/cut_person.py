# Вырезает человека из кадров: python3 cut_person.py frames/ public/person/ [models/multiclass.tflite]
# Вход: frames/f_0001.png ...  Выход: PNG с прозрачным фоном p_0000.png ...
import sys, glob, os, numpy as np, mediapipe as mp
from PIL import Image, ImageFilter
from mediapipe.tasks.python import vision, BaseOptions
src, dst = sys.argv[1], sys.argv[2]
seg=vision.ImageSegmenter.create_from_options(vision.ImageSegmenterOptions(base_options=BaseOptions(model_asset_path=sys.argv[3] if len(sys.argv)>3 else 'models/multiclass.tflite'),output_confidence_masks=True))
prev=None
for i,f in enumerate(sorted(glob.glob(src+'/f_*.png'))):
    r=seg.segment(mp.Image.create_from_file(f))
    p=1-np.array(r.confidence_masks[0].numpy_view()).squeeze()
    if prev is not None: p=0.6*p+0.4*prev
    prev=p
    a=(np.clip((p-0.35)/0.3,0,1)*255).astype('uint8')
    a=Image.fromarray(a).filter(ImageFilter.GaussianBlur(1.2))
    im=Image.open(f).convert('RGB'); im.putalpha(a)
    im.save(f'{dst}/p_{i:04d}.png', compress_level=3)
seg.close(); print("done", i+1)
