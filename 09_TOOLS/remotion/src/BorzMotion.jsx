import React from 'react';
import {Easing, AbsoluteFill, OffthreadVideo, Img, Sequence, staticFile, useCurrentFrame, interpolate, spring} from 'remotion';

/* BORZ motion library — reference-level elements (REF_11/12/14), smooth: no flashes, no shake.
   Fonts are NOT in the repo (licences): put them into public/fonts/ (see README).
   Head tracks come from head_track.py: JSON [[cx, top, width], ...] per frame. */
export const RED = '#B01020';
export const GRADE = 'contrast(1.05) saturate(1.04)';
export const ff = `
@font-face{font-family:'MBlack';src:url(${staticFile('fonts/Montserrat-Black.ttf')});}
@font-face{font-family:'UBlack';src:url(${staticFile('fonts/Unbounded-Black.ttf')});}
@font-face{font-family:'Druk';src:url(${staticFile('fonts/DrukCyr-Medium.ttf')});}
@font-face{font-family:'InterSB';src:url(${staticFile('fonts/Inter-SemiBold.ttf')});}
@font-face{font-family:'Serif';src:url(${staticFile('fonts/Playfair-SemiBoldItalic.ttf')});}
@font-face{font-family:'MMed';src:url(${staticFile('fonts/Montserrat-Medium.ttf')});}
@font-face{font-family:'MItalic';src:url(${staticFile('fonts/Montserrat-MediumItalic.ttf')});}`;
/* Playfair has no Chechen palochka (Ӏ): the browser takes that glyph from Montserrat Italic */
export const cl = () => ({extrapolateLeft: 'clamp', extrapolateRight: 'clamp'});
export const EZ = Easing.bezier(0.2, 0.7, 0.2, 1);
export const ease = (f, a, b) => interpolate(f, [a, b], [0, 1], {...cl(), easing: EZ});
export const fade = (f, to, n = 4) => interpolate(f, [to - n, to], [1, 0], cl());

export const big = {fontFamily: 'MBlack', fontSize: 94, color: 'white', letterSpacing: -2, textShadow: '0 8px 30px rgba(0,0,0,.55)'};
export const acc = {...big, color: RED};
/* small lowercase line: Montserrat Medium (user asked to replace the serif italic) */
export const scr = {fontFamily: 'MMed', fontSize: 58, color: 'white', letterSpacing: 0, textShadow: '0 4px 18px rgba(0,0,0,.65)'};
export const serif = {fontFamily: "'Serif', 'MItalic'", fontStyle: 'italic', fontSize: 72, color: 'white', letterSpacing: -1, textShadow: '0 6px 22px rgba(0,0,0,.6)'};

/* smoothed head track: [cx, cy, r] */
export const track = (data, f) => {
  const pts = [];
  for (let i = f - 4; i <= f + 4; i++) { const p = data[Math.max(0, Math.min(data.length - 1, i))]; if (p) pts.push(p); }
  const med = (k) => { const v = pts.map((p) => p[k]).sort((a, b) => a - b); return v[Math.floor(v.length / 2)]; };
  const w = med(2);
  return [med(0), med(1) + w * 0.62, w * 0.5];
};

export const Word = ({at, children, style}) => {
  const f = useCurrentFrame();
  if (f < at) return null;
  const s = ease(f, at, at + 9);
  return <span style={{display: 'inline-block', margin: '0 12px', opacity: s, filter: `blur(${10 * (1 - s)}px)`,
    transform: `translateY(${(1 - s) * 26}px) scale(${0.94 + 0.06 * s})`, ...style}}>{children}</span>;
};
export const Line = ({y, from, to, children}) => {
  const f = useCurrentFrame();
  if (f < from || f >= to) return null;
  return <div style={{position: 'absolute', top: y, left: 72, width: 936, textAlign: 'center', whiteSpace: 'nowrap', opacity: fade(f, to)}}>{children}</div>;
};

/* video + layers behind and in front of the cut-out person (local frames) */
export const Scene = ({src, len, person, back, front, pFrom = 0, pTo = 0}) => {
  const f = useCurrentFrame();
  const sc = interpolate(f, [0, len], [1.0, 1.05]);
  const showP = person && f >= pFrom && f < pTo;
  return <AbsoluteFill style={{transform: `scale(${sc})`}}>
    <OffthreadVideo src={staticFile(src)} style={{width: '100%', height: '100%', filter: GRADE}}/>
    {back}
    {showP && <Img src={staticFile(`${person}/p_${String(Math.min(f, len - 1)).padStart(4, '0')}.png`)}
      style={{position: 'absolute', width: '100%', height: '100%', filter: GRADE}}/>}
    {front}
  </AbsoluteFill>;
};

/* REF_12: text curved over the head, follows it */
export const Arc = ({data, at, to, text, size = 58, color = 'white', gap = 1.55, id}) => {
  const f = useCurrentFrame();
  if (f < at || f >= to) return null;
  const [cx, cy, r0] = track(data, f);
  const r = Math.max(130, r0 * gap + size * 0.6);
  const s = ease(f, at, at + 12);
  const rot = -28 * (1 - s);
  return <svg width="1080" height="1920" style={{position: 'absolute', left: 0, top: 0, opacity: s * fade(f, to),
    filter: `blur(${6 * (1 - s)}px) drop-shadow(0 4px 14px rgba(0,0,0,.6))`}}>
    <defs><path id={id} d={`M ${cx - r} ${cy} A ${r} ${r} 0 0 1 ${cx + r} ${cy}`}/></defs>
    <g transform={`rotate(${rot} ${cx} ${cy})`}>
      <text fontFamily="Serif, MItalic" fontStyle="italic" fontSize={size} fill={color} letterSpacing="1">
        <textPath href={`#${id}`} startOffset="50%" textAnchor="middle">{text}</textPath></text>
    </g>
  </svg>;
};

/* REF_14: thin HUD ring around the head with a label chip */
export const HudRing = ({data, at, to, label}) => {
  const f = useCurrentFrame();
  if (f < at || f >= to) return null;
  const [cx, cy, r0] = track(data, f);
  const R = r0 * 1.9 + 30, Cc = 2 * Math.PI * R, t = f - at;
  const draw = ease(f, at, at + 16), rot = t * 1.3, op = fade(f, to, 6);
  const a = (rot - 40) * Math.PI / 180, lx = cx + R * Math.cos(a), ly = cy + R * Math.sin(a);
  return <AbsoluteFill style={{opacity: op}}>
    <svg width="1080" height="1920" style={{position: 'absolute', left: 0, top: 0}}>
      <circle cx={cx} cy={cy} r={R} fill="none" stroke="rgba(255,255,255,.8)" strokeWidth="3"
        strokeDasharray={`${Cc * draw} ${Cc}`} transform={`rotate(${-90 + rot} ${cx} ${cy})`}/>
      <circle cx={cx} cy={cy} r={R + 24} fill="none" stroke="rgba(255,255,255,.35)" strokeWidth="2" strokeDasharray="4 14"
        opacity={draw} transform={`rotate(${-rot * 0.6} ${cx} ${cy})`}/>
      <circle cx={lx} cy={ly} r="8" fill={RED} opacity={draw}/>
    </svg>
    <div style={{position: 'absolute', left: lx + 16, top: ly - 26, padding: '8px 18px', borderRadius: 10, background: RED,
      fontFamily: 'InterSB', fontSize: 30, color: 'white', letterSpacing: 2, opacity: ease(f, at + 10, at + 18), whiteSpace: 'nowrap'}}>{label}</div>
  </AbsoluteFill>;
};

/* giant word between background and person */
export const Behind = ({at, to, children, top, font = 'Druk', size, color, ls = 2}) => {
  const f = useCurrentFrame();
  if (f < at || f >= to) return null;
  const s = ease(f, at, at + 12);
  return <div style={{position: 'absolute', top, width: '100%', textAlign: 'center', fontFamily: font, fontSize: size, lineHeight: 1,
    color, letterSpacing: ls, opacity: s * fade(f, to, 5), transform: `scale(${1.12 - 0.12 * s})`, filter: `blur(${16 * (1 - s)}px)`,
    textShadow: '0 24px 70px rgba(0,0,0,.35)'}}>{children}</div>;
};

/* giant red "3" with ring */
export const Three = ({at, to}) => {
  const f = useCurrentFrame();
  if (f < at || f >= to) return null;
  const draw = ease(f, at + 4, at + 22), rot = (f - at) * 1.4;
  const cx = 540, cy = 615, R = 330, Cc = 2 * Math.PI * R;
  return <AbsoluteFill style={{opacity: fade(f, to, 5)}}>
    <Behind at={at} to={to + 10} top={205} font="UBlack" size={760} color={RED} ls={0}>3</Behind>
    <svg width="1080" height="1920" style={{position: 'absolute', left: 0, top: 0}}>
      <circle cx={cx} cy={cy} r={R} fill="none" stroke="white" strokeWidth="5" strokeLinecap="round"
        strokeDasharray={`${Cc * draw} ${Cc}`} transform={`rotate(${-120 + rot} ${cx} ${cy})`}/>
      <circle cx={cx} cy={cy} r={R + 28} fill="none" stroke="rgba(255,255,255,.45)" strokeWidth="2" strokeDasharray="4 14"
        opacity={draw} transform={`rotate(${-rot * 0.7} ${cx} ${cy})`}/>
    </svg>
  </AbsoluteFill>;
};

/* chapter marker */
export const Marker = ({from, to, n, label}) => {
  const f = useCurrentFrame();
  if (f < from || f >= to) return null;
  const s = ease(f, from + 3, from + 14), l = ease(f, from + 8, from + 20);
  return <div style={{position: 'absolute', left: 96, top: 262, opacity: s * fade(f, to, 6), transform: `translateY(${(1 - s) * 24}px)`,
    filter: `blur(${8 * (1 - s)}px)`}}>
    <div style={{fontFamily: 'UBlack', fontSize: 132, color: 'white', lineHeight: 1, letterSpacing: -4, textShadow: '0 8px 30px rgba(0,0,0,.45)'}}>{n}</div>
    <div style={{marginTop: 14, width: 190 * l, height: 7, borderRadius: 4, background: RED}}/>
    <div style={{...scr, fontSize: 52, marginTop: 10, opacity: l}}>{label}</div>
  </div>;
};

/* REF_12: red hand-drawn line that draws itself */
export const Squiggle = ({at, to, d, len = 1600}) => {
  const f = useCurrentFrame();
  if (f < at || f >= to) return null;
  const k = ease(f, at, at + 16);
  return <svg width="1080" height="1920" style={{position: 'absolute', left: 0, top: 0, opacity: fade(f, to, 5)}}>
    <path d={d} fill="none" stroke={RED} strokeWidth="7" strokeLinecap="round" strokeDasharray={`${len * k} ${len}`}
      style={{filter: 'drop-shadow(0 4px 10px rgba(0,0,0,.3))'}}/>
  </svg>;
};

/* card that flips: "ДИСТРИБЬЮТОР ✓" → "ПОДДЕЛКА ✗" */
export const FlipCard = ({at, flip, to}) => {
  const f = useCurrentFrame();
  if (f < at || f >= to) return null;
  const s = spring({frame: f - at, fps: 25, config: {damping: 16, stiffness: 120}});
  const k = interpolate(f, [flip, flip + 12], [0, 180], {...cl(), easing: Easing.bezier(0.6, 0, 0.3, 1)});
  const face = {position: 'absolute', inset: 0, borderRadius: 40, display: 'flex', alignItems: 'center', gap: 34, padding: '0 46px',
    backfaceVisibility: 'hidden', boxShadow: '0 30px 70px rgba(0,0,0,.35)'};
  const icon = (bg, ch) => <div style={{width: 112, height: 112, borderRadius: 56, background: bg, display: 'flex', alignItems: 'center',
    justifyContent: 'center', fontFamily: 'MBlack', fontSize: 64, color: 'white', flexShrink: 0}}>{ch}</div>;
  return <div style={{position: 'absolute', left: 130, top: 1150, width: 820, height: 190, perspective: 1600,
    opacity: Math.min(1, s * 1.4) * fade(f, to, 5), transform: `translateY(${(1 - s) * 60}px) scale(${0.92 + 0.08 * s})`}}>
    <div style={{position: 'absolute', inset: 0, transformStyle: 'preserve-3d', transform: `rotateX(${k}deg)`}}>
      <div style={{...face, background: 'white'}}>
        {icon('#141414', '✓')}
        <div><div style={{fontFamily: 'InterSB', fontSize: 28, color: '#9A968F', letterSpacing: 4}}>ОФИЦИАЛЬНЫЙ</div>
          <div style={{fontFamily: 'MBlack', fontSize: 66, color: '#141414', letterSpacing: -1}}>ДИСТРИБЬЮТОР</div></div>
      </div>
      <div style={{...face, background: '#141414', transform: 'rotateX(180deg)', border: `4px solid ${RED}`}}>
        {icon(RED, '✕')}
        <div><div style={{fontFamily: 'InterSB', fontSize: 28, color: '#8a8a8a', letterSpacing: 4}}>ПЕРЕКУПЩИК</div>
          <div style={{fontFamily: 'MBlack', fontSize: 66, color: RED, letterSpacing: -1}}>ПОДДЕЛКА</div></div>
      </div>
    </div>
  </div>;
};

/* REF_11: 10×10 grid of "positions" fills up, then dies out → red 0 */
export const rnd = (i) => { const x = Math.sin(i * 12.9898 + 4.1) * 43758.5453; return x - Math.floor(x); };
export const ORDER = Array.from({length: 100}, (_, i) => i).sort((a, b) => rnd(a) - rnd(b));
export const RANK = []; ORDER.forEach((v, i) => { RANK[v] = i; });
export const Grid = ({fillAt, fillEnd, dieAt, dieEnd, to}) => {
  const f = useCurrentFrame();
  if (f < fillAt || f >= to) return null;
  const P = 45, S = 36, X0 = 540 - 5 * P + (P - S) / 2, Y0 = 1135;
  return <div style={{opacity: fade(f, to, 5)}}>{Array.from({length: 100}, (_, i) => {
    const r = RANK[i] / 100;
    const tin = fillAt + r * (fillEnd - fillAt), tdie = dieAt + r * (dieEnd - dieAt);
    const s = ease(f, tin, tin + 5), d = ease(f, tdie, tdie + 5);
    if (s <= 0) return null;
    return <div key={i} style={{position: 'absolute', left: X0 + (i % 10) * P, top: Y0 + Math.floor(i / 10) * P, width: S, height: S, borderRadius: 8,
      background: d > 0 ? `rgba(${255 - 200 * d},${255 - 220 * d},${255 - 215 * d},${0.95 - 0.55 * d})` : 'rgba(255,255,255,.95)',
      boxShadow: '0 6px 16px rgba(0,0,0,.25)', opacity: s, transform: `scale(${0.6 + 0.4 * s})`}}/>;
  })}</div>;
};
export const Count = ({from, to, a, b, c0, c1, y, label, red}) => {
  const f = useCurrentFrame();
  if (f < from || f >= to) return null;
  const k = interpolate(f, [a, b], [0, 1], {...cl(), easing: Easing.bezier(0.5, 0, 0.3, 1)});
  const n = Math.round(c0 + (c1 - c0) * k), s = ease(f, from, from + 9), done = f >= b && red;
  return <div style={{position: 'absolute', top: y, left: 72, width: 936, textAlign: 'center', whiteSpace: 'nowrap', opacity: s * fade(f, to),
    filter: `blur(${8 * (1 - s)}px)`}}>
    <span style={{display: 'inline-block', fontFamily: 'Druk', fontSize: 140, lineHeight: 1, color: done ? RED : 'white', minWidth: 190, textAlign: 'right',
      textShadow: '0 8px 30px rgba(0,0,0,.5)', fontVariantNumeric: 'tabular-nums'}}>{n}</span>
    <span style={{...scr, marginLeft: 22}}>{label}</span>
  </div>;
};

export const trans = (f, cuts) => {
  let k = 0;
  for (const c of cuts) { const d = f - c + 0.5; if (Math.abs(d) < 7) k = Math.max(k, 1 - Math.abs(d) / 7); }
  k = k * k * (3 - 2 * k);
  return k > 0 ? {transform: `scale(${1 + 0.06 * k})`, filter: `blur(${16 * k}px) brightness(${1 + 0.12 * k})`} : {};
};

export const Glyph = ({size, grad}) => {
  const c = grad ? 'url(#igg)' : 'white';
  return <svg width={size} height={size} viewBox="0 0 140 140">
    <defs><linearGradient id="igg" x1="0" y1="1" x2="1" y2="0"><stop offset="0" stopColor="#FEDA75"/><stop offset=".35" stopColor="#FA7E1E"/>
      <stop offset=".6" stopColor="#D62976"/><stop offset=".85" stopColor="#962FBF"/><stop offset="1" stopColor="#4F5BD5"/></linearGradient></defs>
    <rect x="6" y="6" width="128" height="128" rx="36" fill="none" stroke={c} strokeWidth="11"/>
    <circle cx="70" cy="70" r="30" fill="none" stroke={c} strokeWidth="11"/><circle cx="106" cy="34" r="8" fill={c}/>
  </svg>;
};


/* Word behind the person that sits IN the shot: vertical colour gradient, the person's soft shadow falls on the letters,
   slight focus blur to match the background. person = cut-out folder, frames p_0000.png… (local frames) */
export const BehindReal = ({at, to, text, y, size, person, len, font = 'Druk', c1 = '#C9182B', c2 = '#5E0610', shadow = [22, 26]}) => {
  const f = useCurrentFrame();
  if (f < at || f >= to) return null;
  const s = ease(f, at, at + 14), id = `br${at}${text.length}`;
  const src = staticFile(`${person}/p_${String(Math.min(f, len - 1)).padStart(4, '0')}.png`);
  const k = 1.08 - 0.08 * s;
  const T = (props) => <text x="540" y={y} textAnchor="middle" fontFamily={font} fontSize={size} letterSpacing="2" {...props}>{text}</text>;
  return <svg width="1080" height="1920" style={{position: 'absolute', left: 0, top: 0, opacity: s * fade(f, to, 6), filter: `blur(${0.8 + 14 * (1 - s)}px)`}}>
    <defs>
      <linearGradient id={id + 'g'} x1="0" y1={y - size * 0.75} x2="0" y2={y} gradientUnits="userSpaceOnUse">
        <stop offset="0" stopColor={c1}/><stop offset="1" stopColor={c2}/></linearGradient>
      <clipPath id={id + 'c'}><T/></clipPath>
      <filter id={id + 'f'} x="-10%" y="-10%" width="120%" height="120%">
        <feColorMatrix type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 0.75 0"/><feGaussianBlur stdDeviation="16"/></filter>
      <filter id={id + 'd'} x="-10%" y="-10%" width="120%" height="140%"><feDropShadow dx="0" dy="18" stdDeviation="22" floodColor="#000" floodOpacity="0.35"/></filter>
    </defs>
    <g transform={`translate(540 ${y}) scale(${k}) translate(-540 ${-y})`}>
      <T fill={`url(#${id}g)`} filter={`url(#${id}d)`}/>
      <g clipPath={`url(#${id}c)`}>
        <image href={src} x={shadow[0]} y={shadow[1]} width="1080" height="1920" filter={`url(#${id}f)`}/>
      </g>
    </g>
  </svg>;
};
