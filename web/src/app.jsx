import { render } from 'preact';
import { useEffect, useReducer } from 'preact/hooks';
import { Tuner } from './model.js';
import { SIZES, ZONE_WORD, octave, pitchClass, pull } from './music.js';
import { isListening, pauseMic, playTone, startMic, stopTone } from './audio.js';

const m = new Tuner(safeStorage());
function safeStorage() { try { return window.localStorage; } catch { return null; } }
const demo = new URLSearchParams(location.search).get('demo');
const installed = navigator.standalone === true || matchMedia('(display-mode: standalone)').matches;
const isApple = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
let toneEnd, askInstall = isApple && !installed && !demo, awake = null;

// ---- Listening ----
async function listen() {
  if (demo || m.tab !== 'tune' || document.hidden) return;
  if (!navigator.mediaDevices?.getUserMedia) { m.mic = 'failed'; m.changed(); return; }
  try {
    m.mic = await startMic((hz, level) => m.hear(hz, level), () => m.settings.filterNoise);
    if (m.tab !== 'tune' || document.hidden) pauseMic();
    else if (m.mic === 'on') keepAwake();
  } catch (e) { m.mic = e.name === 'NotAllowedError' ? 'denied' : 'failed'; }
  m.changed();
}
async function keepAwake() { try { if (!awake || awake.released) awake = await navigator.wakeLock.request('screen'); } catch {} }
function rest() { pauseMic(); m.clearPitch(); awake?.release?.().catch(() => {}); awake = null; }
function go(tab) {
  endTone();
  if (m.tab === tab) return;
  m.tab = tab;
  if (tab === 'tune') listen(); else rest();
  m.changed();
}
function endTone() { clearTimeout(toneEnd); stopTone(); m.playing = null; }
function tapTone(i) {
  const was = m.playing;
  endTone();
  if (was !== i) {
    playTone(m.hz(m.tuning.notes[i]), m.settings.holdTone);
    m.playing = i;
    if (!m.settings.holdTone) toneEnd = setTimeout(() => { endTone(); m.changed(); }, 2200);
  }
  m.changed();
}
document.addEventListener('visibilitychange', () => { if (document.hidden) { endTone(); rest(); m.changed(); } else listen(); });
// A phone call or Siri can stop the sound. The next tap brings it back.
document.addEventListener('click', () => { if (m.tab === 'tune' && m.mic === 'on' && !isListening()) listen(); });

// ---- Drawing ----
const point = (deg, r) => { const a = ((deg - 90) * Math.PI) / 180; return [Math.cos(a) * r, Math.sin(a) * r]; };
const Tick = ({ deg, from, to, w, o }) => { const [x1, y1] = point(deg, from), [x2, y2] = point(deg, to); return <line {...{ x1, y1, x2, y2 }} stroke="currentColor" stroke-width={w} stroke-linecap="round" opacity={o} />; };
const centsText = (c) => (c === 0 ? 'Spot on' : `${Math.abs(c)} ${Math.abs(c) === 1 ? 'cent' : 'cents'} ${c < 0 ? 'low' : 'high'}`);

function Dial() {
  const w = m.words, heard = m.calm ?? m.pitch;
  const r = m.reading, ok = r.kind === 'ok', stop = r.kind === 'stop', has = m.pitch !== null, unsure = stop || r.kind === 'ask';
  const shown = unsure ? Math.round(heard) : r.target;
  const hand = ok ? '#0F3A36' : stop ? '#fff' : '#FFB224';
  const half = m.settings.tolerance * 2.6 + 1.5, [ax, ay] = point(-half, 142), [bx, by] = point(half, 142);
  const mine = m.tuning.notes.map(pitchClass);
  const deg = m.anyNote ? m.pitch * 30 : Math.max(-50, Math.min(50, r.cents)) * 2.6;
  const label = m.mic === 'tap' ? 'Start listening' : has ? `${m.name(r.target)}, ${centsText(w.cents)}` : 'Dial. No note heard';
  return (
    <button class={`dial ${r.kind}`} aria-label={label} onClick={() => { if (m.mic !== 'on') listen(); }}>
      <svg viewBox="-165 -165 330 330" aria-hidden="true">
        {m.anyNote ? <g>
          {[...Array(60).keys()].map((i) => <Tick key={i} deg={i * 6} from={153} to={159} w={i % 5 ? 1.5 : 3} o={i % 5 ? 0.5 : 1} />)}
          {m.names.map((n, i) => {
            const [x, y] = point(i * 30, 126), hit = has && i === pitchClass(r.target);
            const fill = hit ? (ok ? '#0F3A36' : '#FFB224') : mine.includes(i) ? (ok ? '#A9F0D3' : '#2C5F58') : 'none';
            return <g key={i}><circle cx={x} cy={y} r="19" fill={fill} /><text x={x} y={y + 6.5} text-anchor="middle" font-size="19" font-weight="800" fill={hit ? (ok ? '#fff' : '#0F2E2A') : 'currentColor'}>{n}</text></g>;
          })}
        </g> : <g>
          <path d={`M${ax} ${ay}A142 142 0 0 1 ${bx} ${by}`} fill="none" stroke={ok ? '#A9F0D3' : stop ? '#D9736B' : '#2FA583'} stroke-width="16" />
          {[...Array(21).keys()].map((i) => { const c = i * 5 - 50, big = c % 25 === 0; return <Tick key={i} deg={c * 2.6} from={big ? 126 : 136} to={148} w={big ? 4 : 2.5} o={big ? 1 : 0.65} />; })}
          <text x="-58" y="134" text-anchor="middle" font-size="15" font-weight="800" fill="currentColor">Low</text>
          <text x="58" y="134" text-anchor="middle" font-size="15" font-weight="800" fill="currentColor">High</text>
        </g>}
      </svg>
      {has && <svg key={m.anyNote ? 'any' : 'mine'} class="hand" viewBox="-165 -165 330 330" style={{ transform: `rotate(${deg}deg)` }} aria-hidden="true"><rect x="-5" y={m.anyNote ? -105 : -147} width="10" height={m.anyNote ? 60 : 100} rx="5" fill={hand} /></svg>}
      <span class="hub">
        {has ? <>
          <span class={`note ${m.name(shown).length > 1 ? 'wide' : ''}`}>{m.name(shown)}<span class="oct">{octave(shown)}</span></span>
          <span class="hz">{m.hz(heard).toFixed(1)} Hz</span>
          <span class="cents">{unsure ? `aiming for ${m.hz(r.target).toFixed(0)} Hz` : centsText(w.cents)}</span>
        </> : <span class="wait">{m.mic === 'tap' ? <>Tap<br />to start</> : <>Play<br />a string</>}</span>}
      </span>
    </button>
  );
}

function Hint() {
  const text = <><span class={`big ${m.reading.kind === 'stop' ? 'red' : ''}`}>{m.hint}</span><span class="small">{m.subHint}</span></>;
  return m.mic === 'on' || m.mic === 'starting' ? <div class="hint" role="status">{text}</div> : <button class="hint" onClick={listen}>{text}</button>;
}

function Strings() {
  const r = m.reading, notes = m.tuning.notes;
  return <div class="strings">{m.order.map((i) => {
    const locked = m.lock === i, done = m.done[i], act = m.pitch !== null && r.string === i && r.kind !== 'ask';
    return <button key={i} class={`string ${done ? 'done' : act ? 'act' : ''} ${locked ? 'lock' : ''}`} aria-pressed={locked} aria-label={`String ${4 - i}, ${m.name(notes[i])}`} onClick={() => m.toggleLock(i)}>
      <span class="n">{m.name(notes[i])}</span><span class="b">{m.hz(notes[i]).toFixed(0)} Hz</span><span class="h st">{done ? '✓ In tune' : locked ? 'This one' : act ? 'Hearing' : 'Not yet'}</span>
    </button>;
  })}</div>;
}

function Fine() {
  const r = m.reading;
  return <div class="fine" aria-hidden="true"><div class="track"><i class="bar" /><i class="mid" />{m.pitch !== null && <i class={`dot ${r.kind}`} style={{ left: `${50 + r.cents}%` }} />}</div><div class="ends"><span>Low</span><span style={{ color: 'var(--ink)' }}>Fine tuning</span><span>High</span></div></div>;
}

const Mode = () => <div class="seg">{[['My strings', false], ['Any note', true]].map(([label, v]) => <button key={label} class={m.anyNote === v ? 'sel' : ''} aria-pressed={m.anyNote === v} onClick={() => { m.anyNote = v; m.before = null; m.changed(); }}>{label}</button>)}</div>;
const Tabs = () => [['tune', 'Tune'], ['ear', 'By ear'], ['settings', 'Settings']].map(([id, label]) => <button key={id} class={`tab ${m.tab === id ? 'on' : ''}`} aria-pressed={m.tab === id} onClick={() => go(id)}>{label}</button>);
const openSheet = () => { m.sheet = true; m.block = null; m.changed(); };
const Switch = ({ label, k, before, style }) => <button class="switch" style={style} role="switch" aria-checked={m.settings[k]} onClick={() => { before?.(); m.set({ [k]: !m.settings[k] }); }}><span>{label}</span><i /></button>;

const Tune = () => <div class="page">
  <button class="pill" onClick={openSheet}><span class="h">{m.tuning.name}</span><span class="b muted">{m.tuning.notes.map((n) => m.name(n)).join(' ')}</span><svg viewBox="0 0 14 9" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M2 2l5 5 5-5" /></svg></button>
  <Mode /><Dial /><Hint />{m.anyNote ? <Fine /> : <Strings />}
</div>;

const PLACES = ['4th string (top)', '3rd string', '2nd string', '1st string (bottom)'];
const Ear = () => <div class="page scroll">
  <h1 class="title">Tune by ear</h1>
  <p class="s muted" style={{ marginTop: '4px', fontSize: '1.6rem', lineHeight: '2.4rem' }}>Tap a string to hear its note, then match it.</p>
  <div style={{ display: 'flex', flexDirection: 'column', gap: '1.2rem', marginTop: '2rem' }}>{m.order.map((i) => {
    const n = m.tuning.notes[i], on = m.playing === i;
    return <button key={i} class={`ear ${on ? 'act' : ''}`} aria-pressed={on} onClick={() => tapTone(i)}><span class="n">{m.name(n)}</span><span class="b" style={{ flex: 1 }}>{PLACES[i]}<br />{m.hz(n).toFixed(0)} Hz</span><span class="h">{on ? 'Playing' : 'Play'}</span></button>;
  })}</div>
  <div class="card" style={{ marginTop: '2rem', padding: '0.5rem 2rem' }}><Switch k="holdTone" label="Hold the note until I tap again" before={endTone} /></div>
</div>;

const Chips = ({ cols, items }) => <div class="chips" style={{ gridTemplateColumns: `repeat(${cols},minmax(0,1fr))`, marginTop: '0.8rem' }}>{items.map(([label, on, act, note]) => <button key={label} class={`chip ${on ? 'on' : ''}`} aria-pressed={on} style={note ? { height: '4.8rem', fontSize: '1.6rem' } : null} onClick={act}>{label}{note && <><br /><span class="b" style={{ fontSize: '1.3rem' }}>{note}</span></>}</button>)}</div>;
function Settings() {
  const s = m.settings, step = (d) => () => m.set({ a4: Math.max(415, Math.min(466, s.a4 + d)) });
  const head = { fontSize: '1.7rem', lineHeight: '2.4rem' }, sub = { fontSize: '1.4rem', lineHeight: '2rem' };
  return <div class="page scroll" style={{ gap: '1rem', paddingBottom: '0.8rem' }}>
    <h1 class="title">Settings</h1>
    <div class="card" style={{ padding: '1.2rem 1.6rem 1.4rem' }}>
      <div class="h" style={head}>My ukulele</div><div class="s muted" style={sub}>Used to work out what each string can take</div>
      <Chips cols={4} items={SIZES.map((x) => [x, s.size === x, () => m.refit({ size: x })])} />
      {s.size !== 'Baritone' && <Chips cols={2} items={[['High G string', !s.lowG, () => m.refit({ lowG: false })], ['Low G string', s.lowG, () => m.refit({ lowG: true })]]} />}
    </div>
    <div class="card" style={{ padding: '1rem 2rem', display: 'flex', alignItems: 'center', gap: '0.8rem' }}>
      <div style={{ flex: 1 }}><div class="h" style={head}>Reference pitch</div><div class="s muted" style={sub}>440 is the usual one</div></div>
      <button class="step" aria-label="Lower reference pitch" onClick={step(-1)}>−</button><span class="k" style={{ width: '4.4rem', textAlign: 'center', fontSize: '1.9rem' }}>{s.a4}</span><button class="step" aria-label="Raise reference pitch" onClick={step(1)}>+</button>
    </div>
    <div class="card" style={{ padding: '1.2rem 2rem 1.4rem' }}><div class="h" style={head}>How strict is “in tune”?</div>
      <Chips cols={3} items={[['Relaxed', 5, '±5 cents'], ['Normal', 3, '±3 cents'], ['Exact', 1, '±1 cent']].map(([l, v, note]) => [l, s.tolerance === v, () => { m.done = [false, false, false, false]; m.set({ tolerance: v }); }, note])} /></div>
    <div class="card" style={{ padding: '0.4rem 2rem' }}><Switch k="filterNoise" label="Ignore background noise" /><Switch k="leftHanded" label="Left-handed string order" /><Switch k="flats" label="Show flats (B♭) not sharps (A♯)" /></div>
  </div>;
}

function Sheet() {
  const close = () => { m.sheet = false; m.changed(); };
  return <div class="shade" onClick={(e) => { if (e.target === e.currentTarget) close(); }}><div class="sheet" role="dialog" aria-label="Choose a tuning">
    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}><h1 class="k" style={{ fontSize: '2.6rem' }}>Choose a tuning</h1><button class="done-btn" onClick={close}>Done</button></div>
    {m.block && <div class="block" role="alert">{m.block}</div>}
    <div class="scroll" style={{ marginTop: '1rem', display: 'flex', flexDirection: 'column', gap: '0.8rem', minHeight: 0 }}>
      <button class="add" onClick={() => m.add()}>+ Add my own tuning</button>
      {m.tunings.map((t) => {
        const v = m.phys.judge(t.notes), sel = t.id === m.tuning.id;
        return <div key={t.id} class={`tuning ${sel ? 'sel' : ''}`}>
          <button class="main" aria-pressed={sel} onClick={() => m.pick(t)}><span style={{ minWidth: 0 }}><span class="h" style={{ fontSize: '1.7rem', lineHeight: '2.2rem' }}>{t.name}</span><span class="s">{m.hz(Math.min(...t.notes)).toFixed(0)} to {m.hz(Math.max(...t.notes)).toFixed(0)} Hz</span><span class="h" style={{ color: v.problem ? 'var(--red)' : v.tight ? '#8A4B00' : '#0B6B56' }}>{v.text}</span></span><span class="k" style={{ fontSize: '1.7rem', whiteSpace: 'nowrap' }}>{t.notes.map((n) => m.name(n)).join(' ')}</span></button>
          <button class="edit" aria-label={`Edit ${t.name}`} onClick={() => m.edit(t)}>Edit</button>
        </div>;
      })}
    </div>
  </div></div>;
}

function Editor() {
  const d = m.draft, ph = m.phys, note = d.notes[d.string], base = ph.base[d.string], zone = ph.zone(note - base), letter = m.name(note);
  const upd = (v) => { m.draft = { ...m.draft, ...v }; m.changed(); };
  const j = ph.betterString(note, d.string), better = j === null ? '' : ` ${letter} sits better on string ${4 - j}.`;
  const advice = { ok: 'Good for this string.', tight: 'Reachable, but tighter than normal. Go up slowly.', loose: `Safe, but loose. It may buzz.${better}`, floppy: `Too loose to sound good, and the higher ${letter} may snap it.${better}`, stop: 'These strings can’t safely reach this. Pick the note again.' }[zone];
  const at = (x) => Math.max(1, Math.min(99, pull(x) * 50));
  return <div class="editor"><div class="scroll">
    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flex: 'none' }}><button class="h" style={{ height: '4.4rem', fontSize: '1.6rem', width: '7.6rem', textAlign: 'left' }} onClick={() => m.cancelDraft()}>Cancel</button><h1 class="k" style={{ fontSize: '2rem' }}>{d.id ? 'Edit tuning' : 'New tuning'}</h1><button class="done-btn on" style={{ width: '7.6rem' }} onClick={() => m.saveDraft()}>Save</button></div>
    <label class="b muted" for="tname" style={{ marginTop: '1rem', fontSize: '1.4rem', lineHeight: '2rem' }}>Name</label>
    <input id="tname" class="name" maxlength="22" autocomplete="off" value={d.name} onInput={(e) => upd({ name: e.target.value })} onKeyDown={(e) => { if (e.key === 'Enter') e.target.blur(); }} />
    <h2>1. Pick a string</h2>
    <div class="chips" style={{ gridTemplateColumns: 'repeat(4,1fr)', flex: 'none' }}>{d.notes.map((n, i) => <button key={i} class={`chip ${i === d.string ? 'on' : ''}`} aria-pressed={i === d.string} style={{ height: '7.4rem', borderRadius: '1.6rem', fontSize: '1.2rem', lineHeight: '1.6rem' }} onClick={() => upd({ string: i })}>String {4 - i}<br /><span class="k" style={{ fontSize: '2.4rem', lineHeight: '2.8rem' }}>{m.name(n)}</span><br />{ZONE_WORD[ph.zone(n - ph.base[i])]}</button>)}</div>
    <h2>2. Pick its note</h2>
    <div class="chips" style={{ gridTemplateColumns: 'repeat(6,1fr)', flex: 'none' }}>{m.names.map((n, c) => <button key={c} class={`chip ${pitchClass(note) === c ? 'on' : ''}`} aria-pressed={pitchClass(note) === c} style={{ height: '4.6rem', fontSize: '1.8rem' }} onClick={() => upd({ notes: d.notes.map((x, i) => (i === d.string ? ph.best(i, c) : x)) })}>{n}</button>)}</div>
    <h2>The app picks the frequency</h2>
    <div class="chips" style={{ flex: 'none' }}>{[note + 12, note, note - 12].map((n) => { const z = ph.zone(n - base), hit = n === note; return <div key={n - note} class={`oct-row ${hit ? 'sel' : ''}`}><span class="k" style={{ width: '8.6rem', fontSize: '1.8rem' }}>{m.hz(n).toFixed(0)} Hz</span><span class="h" style={{ flex: 1, color: hit ? 'var(--ink)' : z === 'stop' ? 'var(--red)' : 'var(--muted)' }}>{hit ? `Picked: ${ZONE_WORD[z].toLowerCase()}` : z === 'stop' ? 'Blocked: may snap' : 'Skipped: too loose'}</span><span class="b">{Math.round(pull(n - base) * 100)}% pull</span></div>; })}</div>
    <div class="card" style={{ marginTop: '1.4rem', padding: '1.2rem 1.6rem' }}>
      <div class="track" style={{ height: '2.4rem' }}><i class="bar" style={{ top: '0.7rem', height: '1rem', borderRadius: '0.5rem', background: '#E9B8B3' }} /><i style={{ left: `${at(-4)}%`, width: `${at(ph.comfortable) - at(-4)}%`, top: '0.7rem', height: '1rem', borderRadius: '0.5rem', background: '#2FA583' }} /><i class="mid" style={{ left: `${at(note - base)}%`, top: 0, width: '0.6rem', height: '2.4rem', marginLeft: '-0.3rem' }} /></div>
      <div class="ends" style={{ fontSize: '1.3rem', lineHeight: '1.8rem' }}><span>Floppy</span><span>Comfortable pull</span><span>May snap</span></div>
      <p class="b" style={{ marginTop: '0.6rem', fontSize: '1.5rem', lineHeight: '2.1rem' }}>{advice}</p>
    </div>
    {d.id && <button class="h" style={{ marginTop: '0.6rem', height: '4.4rem', flex: 'none', fontSize: '1.6rem', color: 'var(--red)' }} onClick={() => m.deleteDraft()}>Delete this tuning</button>}
  </div></div>;
}

// The design is drawn at 390 wide (iPhone) and 1180 x 820 (iPad); one design pixel is 0.1rem.
let wide = false;
function fit() {
  const w = innerWidth, h = innerHeight;
  wide = w > h && w >= 1000;
  const k = wide ? Math.min(w / 1180, h / 790) : Math.min(w / 390, h / 752);
  document.documentElement.style.fontSize = `${Math.max(0.5, k) * 10}px`;
}
addEventListener('resize', () => { if (document.activeElement?.tagName !== 'INPUT') { fit(); m.changed(); } });

function App() {
  const [, redraw] = useReducer((n) => n + 1, 0);
  useEffect(() => { m.changed = () => redraw(); listen(); }, []);
  const body = m.tab === 'ear' ? <Ear /> : <Settings />;
  return <div class={wide ? 'wide' : ''} style={{ display: 'contents' }}>
    {wide ? <div class="pad">
      <div style={{ display: 'flex', justifyContent: 'space-between' }}><div class="tabs"><Tabs /></div>{m.tab === 'tune' && <Mode />}</div>
      {m.tab === 'tune' ? <div style={{ flex: 1, minHeight: 0, display: 'flex', gap: '5.6rem', alignItems: 'center' }}>
        <div style={{ width: '56rem', flex: 'none', display: 'flex', flexDirection: 'column', alignItems: 'center' }}><Dial /><Hint /></div>
        <div style={{ flex: 1, minWidth: 0, display: 'flex', flexDirection: 'column', gap: '1.4rem' }}><button class="on h" style={{ height: '7.2rem', borderRadius: '2.4rem', padding: '0 2.8rem', display: 'flex', alignItems: 'center', justifyContent: 'space-between', fontSize: '2rem' }} onClick={openSheet}><span>{m.tuning.name}</span><span>Change tuning</span></button>{m.anyNote ? <Fine /> : <Strings />}</div>
      </div> : <div class="column">{body}</div>}
    </div> : <div class="phone">{m.tab === 'tune' ? <Tune /> : body}<nav aria-label="Main"><Tabs /></nav></div>}
    {askInstall && !m.sheet && !m.draft && <div class="install"><span style={{ flex: 1 }}>To get the icon: tap Share, then Add to Home Screen.</span><button onClick={() => { askInstall = false; m.changed(); }}>OK</button></div>}
    {m.sheet && <Sheet />}{m.draft && <Editor />}
  </div>;
}

// Fixed screens, for checking against the design.
if (demo) {
  const sample = { id: 'm1', name: 'C minor 6', notes: [67, 60, 63, 69] };
  m.store = null; m.mic = 'on';
  Object.assign(m, { main: { pitch: 66.68 }, intune: { pitch: 63.99, done: [true, true, true, false] }, any: { anyNote: true, pitch: 66.18 }, sheet: { pitch: 66.68, sheet: true }, ear: { tab: 'ear', playing: 1 }, settings: { tab: 'settings' }, stop: { lock: 2, pitch: 66.8, done: [true, true, false, false] }, editor: { draft: { id: null, name: 'My tuning', notes: [67, 60, 64, 69], string: 2 } } }[demo]);
  if (demo === 'sheet') m.settings.mine = [sample];
}
if (location.hash === '#test') window.tuner = m;
fit();
render(<App />, document.getElementById('app'));
if ('serviceWorker' in navigator && !demo) navigator.serviceWorker.register('sw.js').catch(() => {});
navigator.storage?.persist?.().catch(() => {});
