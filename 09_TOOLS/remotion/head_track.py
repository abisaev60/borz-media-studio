import sys, glob, json, numpy as np
from PIL import Image
d=sys.argv[1]; out=[]
for f in sorted(glob.glob(d+'/p_*.png')):
    a=np.array(Image.open(f).split()[3])>128
    rows=np.where(a.sum(1)>12)[0]
    if len(rows)==0: out.append(None); continue
    top=int(rows[0])
    # head width: median width in band top+40..top+160
    band=a[top+40:top+160]
    xs=[np.where(r)[0] for r in band if r.sum()>0]
    w=float(np.median([x[-1]-x[0] for x in xs])); cx=float(np.median([(x[0]+x[-1])/2 for x in xs]))
    out.append([round(cx),top,round(w)])
json.dump(out,open(sys.argv[2],'w')); print(out[::10])
