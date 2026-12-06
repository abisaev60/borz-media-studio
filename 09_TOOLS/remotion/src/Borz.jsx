// BORZ: моушн-шаблон Reels. Текст за человеком, кинетические слова,
// наезд камеры, удар с тряской, вспышки, пиксели. Всё задаётся в edit.json.
import React from 'react';
import {AbsoluteFill, OffthreadVideo, Img, staticFile, useCurrentFrame, spring, interpolate, useVideoConfig} from 'remotion';

const fontFaces = `
@font-face{font-family:'MBlack';src:url(${staticFile('fonts/Montserrat-Black.ttf')});}
@font-face{font-family:'UBlack';src:url(${staticFile('fonts/Unbounded-Black.ttf')});}
@font-face{font-family:'Script';src:url(${staticFile('fonts/MarckScript-Regular.ttf')});}
`;

const camera = (f, dur, punch) => {
  const base = interpolate(f, [0, dur], [1.0, 1.07]);
  const p = punch != null && f >= punch ? interpolate(f, [punch, punch + 2, punch + 12], [0, 0.16, 0.10], {extrapolateRight: 'clamp'}) : 0;
  const amp = punch != null && f >= punch ? Math.max(0, 22 * (1 - (f - punch) / 10)) : 0;
  return {transform: `translate(${amp * Math.sin(f * 2.7)}px,${amp * Math.cos(f * 3.3)}px) scale(${base + p})`};
};

const Word = ({at, children, style}) => {
  const f = useCurrentFrame(); const {fps} = useVideoConfig();
  if (f < at) return null;
  const s = spring({frame: f - at, fps, config: {damping: 11, stiffness: 180, mass: 0.6}});
  const blur = interpolate(f - at, [0, 5], [14, 0], {extrapolateRight: 'clamp'});
  return <span style={{display: 'inline-block', margin: '0 10px', opacity: Math.min(1, (f - at) / 2), filter: `blur(${blur}px)`,
    transform: `translateY(${(1 - s) * 60}px) scale(${0.6 + 0.4 * s}) rotate(${(1 - s) * -6}deg)`, ...style}}>{children}</span>;
};

const Line = ({children, y, from, to}) => {
  const f = useCurrentFrame();
  if (f < from || f >= to) return null;
  const out = interpolate(f, [to - 3, to], [1, 0], {extrapolateLeft: 'clamp'});
  return <div style={{position: 'absolute', top: y, width: '100%', textAlign: 'center', opacity: out, whiteSpace: 'nowrap'}}>{children}</div>;
};

const Behind = ({at, to, text, color, size, y}) => {
  const f = useCurrentFrame(); const {fps} = useVideoConfig();
  if (f < at || f >= to) return null;
  const s = spring({frame: f - at, fps, config: {damping: 14, stiffness: 160}});
  const blur = interpolate(f - at, [0, 4], [24, 0], {extrapolateRight: 'clamp'});
  const rgb = f - at < 4 ? 14 * (1 - (f - at) / 4) : 0;
  const st = {position: 'absolute', top: y, width: '100%', textAlign: 'center', fontFamily: 'UBlack', fontSize: size,
    lineHeight: 1, letterSpacing: -6, transform: `scale(${1.6 - 0.6 * s})`, filter: `blur(${blur}px)`};
  return <>
    {rgb > 0 && <div style={{...st, color: 'rgba(0,255,255,.6)', transform: st.transform + ` translateX(${-rgb}px)`}}>{text}</div>}
    {rgb > 0 && <div style={{...st, color: 'rgba(255,0,60,.6)', transform: st.transform + ` translateX(${rgb}px)`}}>{text}</div>}
    <div style={{...st, color}}>{text}</div>
  </>;
};

const Pixels = ({at, to, seed, accent}) => {
  const f = useCurrentFrame();
  if (f < at || f >= to) return null;
  return <>{Array.from({length: 9}, (_, i) => {
    const r = (n) => { const x = Math.sin(seed * 99 + i * 12.9898 + n * 78.233) * 43758.5453; return x - Math.floor(x); };
    return r(Math.floor((f - at) / 2)) > 0.35 ? <div key={i} style={{position: 'absolute', left: 120 + r(1) * 840, top: 520 + r(2) * 900,
      width: 16 + r(3) * 34, height: 16 + r(3) * 34, background: i % 3 ? accent : 'white', opacity: .9}}/> : null;
  })}</>;
};

export const Borz = ({edit}) => {
  const f = useCurrentFrame();
  const A = edit.accent;
  const styles = {
    big: {fontFamily: 'MBlack', fontSize: 112, color: 'white', letterSpacing: -2, textShadow: '0 8px 30px rgba(0,0,0,.55)'},
    accent: {fontFamily: 'MBlack', fontSize: 112, color: A, letterSpacing: -2, textShadow: '0 8px 30px rgba(0,0,0,.55)'},
    script: {fontFamily: 'Script', fontSize: 92, color: 'white', textShadow: '0 6px 20px rgba(0,0,0,.6)'},
  };
  const flash = edit.flashes.some((x) => f >= x && f < x + 2) ? 0.6 : 0;
  const last = edit.durationInFrames - 1;
  return (
    <AbsoluteFill style={{background: 'black'}}>
      <style>{fontFaces}</style>
      <AbsoluteFill style={camera(f, edit.durationInFrames, edit.punch)}>
        <OffthreadVideo src={staticFile(edit.clip)} style={{width: '100%', height: '100%', filter: edit.grade}}/>
        {edit.behind.map((b, i) => <Behind key={i} {...b} color={b.color === 'accent' ? A : b.color}/>)}
        <Img src={staticFile(`${edit.personDir}/p_${String(Math.min(f, last)).padStart(4, '0')}.png`)}
          style={{position: 'absolute', width: '100%', height: '100%', filter: edit.grade}}/>
      </AbsoluteFill>
      <AbsoluteFill style={{background: 'radial-gradient(ellipse at 50% 45%, rgba(0,0,0,0) 55%, rgba(0,0,0,.35) 100%)'}}/>
      {edit.lines.map((l, i) => <Line key={i} y={l.y} from={l.from} to={l.to}>
        {l.words.map((w, j) => <Word key={j} at={w.at} style={{...styles[w.style], ...(w.size ? {fontSize: w.size} : {})}}>{w.text}</Word>)}
      </Line>)}
      {edit.pixels.map((p, i) => <Pixels key={i} {...p} accent={A}/>)}
      <AbsoluteFill style={{background: 'white', opacity: flash}}/>
    </AbsoluteFill>
  );
};
