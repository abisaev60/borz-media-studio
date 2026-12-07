"""Builds an SFX track from events.  Usage:
   python3 sfx_mix.py SFX_DIR events.json DURATION_S out.wav
   events.json: [["name", frame_25fps, rel_gain_dB, max_len_s], ...]
   pk = peak dB of each file, on = seconds from file start to its hit (so the hit lands exactly on the frame)."""
import json, subprocess, sys
pk={'typing':-9.3,'swoosh':0.0,'riser':-6.3,'ding':-7.8,'swipe':-1.0,'paper':-3.1,'notif':-3.2,'camera':-5.8,'click':-3.9,
    'glass':-0.9,'glitch':-0.3,'pop':-2.0,'whoosh':-1.5,'impact':-0.4,'buzzer':-0.3}
on={'typing':.09,'swoosh':1.1,'riser':2.5,'ding':.02,'swipe':.18,'paper':.2,'notif':.06,'camera':.19,'click':.11,
    'glass':.27,'glitch':.37,'pop':.03,'whoosh':.71,'impact':1.95,'buzzer':0}
ext={'impact':'mp3','notif':'mp3'}
d, ev, D, out = sys.argv[1], json.load(open(sys.argv[2])), float(sys.argv[3]), sys.argv[4]
args=['ffmpeg','-v','error','-y']; fc=[]; lab=[]
for i,(n,fr,g,ln) in enumerate(ev):
    st=max(0,fr/25-on[n]); ss=max(0,on[n]-fr/25); ln=ln+on[n]-ss
    args+=['-i',f"{d}/{n}.{ext.get(n,'wav')}"]
    fc.append(f"[{i}]atrim={ss}:{ss+ln},asetpts=PTS-STARTPTS,aresample=48000,aformat=channel_layouts=stereo,volume={-3-pk[n]+g}dB,"
              f"afade=t=out:st={max(0,ln-0.3)}:d=0.3,adelay={int(st*1000)}:all=1[a{i}]"); lab.append(f"[a{i}]")
fc.append(''.join(lab)+f"amix=inputs={len(ev)}:normalize=0:duration=longest,apad=whole_dur={D}[out]")
subprocess.run(args+['-filter_complex',';'.join(fc),'-map','[out]','-t',str(D),out],check=True)
