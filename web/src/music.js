// Notes are MIDI numbers: 69 is A4 (440 Hz) and each step of 1 is a semitone.
// This file follows App/Music.swift, so the web tuner gives the same advice as the app.
export const SHARPS = ['C', 'C♯', 'D', 'D♯', 'E', 'F', 'F♯', 'G', 'G♯', 'A', 'A♯', 'B'];
export const FLATS = ['C', 'D♭', 'D', 'E♭', 'E', 'F', 'G♭', 'G', 'A♭', 'A', 'B♭', 'B'];
export const SIZES = ['Soprano', 'Concert', 'Tenor', 'Baritone'];
export const PRESETS = [
  { id: 'p0', name: 'Standard', notes: [67, 60, 64, 69] },
  { id: 'p1', name: 'Low G', notes: [55, 60, 64, 69] },
  { id: 'p2', name: 'Baritone', notes: [50, 55, 59, 64] },
  { id: 'p3', name: 'D tuning', notes: [69, 62, 66, 71] },
  { id: 'p4', name: 'Half step down', notes: [66, 59, 63, 68] },
  { id: 'p5', name: 'Slack key', notes: [67, 60, 64, 67] },
];
export const pitchClass = (m) => ((m % 12) + 12) % 12;
export const octave = (m) => Math.floor(m / 12) - 1;
export const toHz = (midi, a4 = 440) => a4 * 2 ** ((midi - 69) / 12);
export const toMidi = (hz, a4 = 440) => 69 + 12 * Math.log2(hz / a4);
export const ZONE_WORD = { stop: 'May snap', tight: 'Tight', ok: 'Safe', loose: 'Loose', floppy: 'Floppy' };

// A string's pitch is f = (1 / 2L) * sqrt(T / mu). L and mu are fixed once a string is on the
// ukulele, so the pull T grows with f squared. 1 is the normal pull, 4 is an octave too high.
export const pull = (semitones) => 2 ** (semitones / 6);

export function physics(size, lowG) {
  const base = size === 'Baritone' ? [50, 55, 59, 64] : [lowG ? 55 : 67, 60, 64, 69];
  const comfortable = size === 'Soprano' ? 2 : 1;
  const zone = (d) => (d >= 3 ? 'stop' : d > comfortable ? 'tight' : d >= -4 ? 'ok' : d >= -7 ? 'loose' : 'floppy');
  // The one octave of a letter that lies from 9 semitones below to 2 above the string's own note.
  const best = (i, c) => { const low = base[i] - 9; return low + pitchClass(c - low); };
  function judge(notes) {
    const zones = notes.map((n, i) => zone(n - base[i]));
    const first = (z) => `string ${4 - zones.indexOf(z)}`;
    if (zones.includes('stop')) return { problem: 'high', text: `Not safe: ${first('stop')} may snap` };
    if (notes.some((n, i) => n - base[i] < -9)) return { problem: 'strings', text: 'Needs different strings' };
    if (zones.includes('tight')) return { tight: true, text: 'Tight. Go slowly' };
    if (zones.includes('floppy')) return { text: `Safe, but ${first('floppy')} is floppy` };
    if (zones.includes('loose')) return { text: 'Safe, but a bit loose' };
    return { text: 'Safe for your strings' };
  }
  function betterString(note, i) {
    const far = (j) => Math.abs(best(j, note) - base[j]);
    const fits = [0, 1, 2, 3].filter((j) => j !== i && zone(best(j, note) - base[j]) === 'ok');
    return fits.length ? fits.reduce((a, b) => (far(b) < far(a) ? b : a)) : null;
  }
  return { base, comfortable, zone, best, judge, betterString };
}

// What the dial should say about one heard pitch.
// `before` is the last reading. It makes the answer stick a little, so it can't flicker at an edge.
export function evaluate({ pitch, notes, phys, lock, tolerance, anyNote, otherString, before = null }) {
  if (pitch === null) return { kind: 'idle', string: lock ?? 0, target: notes[lock ?? 0], cents: 0 };
  const slack = Math.min(2, Math.ceil(tolerance / 2));
  const judge = (c, target) => (Math.abs(c) <= tolerance + (before?.kind === 'ok' && before.target === target ? slack : 0) ? 'ok' : c < 0 ? 'low' : 'high');
  if (anyNote) {
    const target = before && Math.abs(pitch - before.target) < 0.6 ? before.target : Math.round(pitch);
    const cents = Math.round((pitch - target) * 100);
    return { kind: judge(cents, target), string: 0, target, cents };
  }
  let i = lock ?? 0;
  if (lock === null) notes.forEach((n, j) => { if (Math.abs(pitch - n) < Math.abs(pitch - notes[i])) i = j; });
  const cents = Math.round((pitch - notes[i]) * 100);
  let kind = judge(cents, notes[i]);
  if (kind !== 'ok') {
    if (otherString) kind = 'ask';
    else if (lock !== null && cents > 0 && pitch - phys.base[i] > 2.05) kind = 'stop';
    else if (Math.abs(cents) > (lock === null ? 100 : 500)) kind = 'ask';
  }
  return { kind, string: i, target: notes[i], cents };
}
