import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Tuner } from '../src/model.js';
import { SIZES, PRESETS, evaluate, physics, pitchClass, pull, toHz } from '../src/music.js';
import { WINDOW, makeDetector } from '../src/pitch.js';

function pluck(hz, rate, noise) {
  const out = new Float32Array(WINDOW);
  for (let i = 0; i < WINDOW; i++) {
    const t = (i + 2048) / rate;
    let s = 0;
    for (let h = 1; h <= 8; h++) s += h ** -1.1 * Math.exp(-t * (1.5 + h * 1.2)) * Math.sin(2 * Math.PI * h * hz * Math.sqrt(1 + 2e-5 * h * h) * t + h * 1.3);
    out[i] = 0.1 * s + noise * (Math.random() * 2 - 1);
  }
  return out;
}
test('finds every string note at both microphone speeds', () => {
  for (const rate of [44100, 48000]) {
    const detect = makeDetector(rate);
    for (let n = 41; n <= 76; n++) for (const c of [-40, 0, 25]) {
      const hz = toHz(n + c / 100), got = detect(pluck(hz, rate, 0.004), 0.002, 0.85);
      assert.ok(got, `missed ${hz}`);
      assert.ok(Math.abs(1200 * Math.log2(got / hz)) < 5, `${got} for ${hz}`);
    }
  }
});
test('silence and hiss are not notes', () => {
  const detect = makeDetector(48000);
  assert.equal(detect(new Float32Array(WINDOW), 0.002, 0.85), null);
  for (let k = 0; k < 50; k++) assert.equal(detect(Float32Array.from({ length: WINDOW }, () => 0.05 * (Math.random() * 2 - 1)), 0.002, 0.85), null);
});
test('E on the second string is the safe one, and no pick passes the limit', () => {
  assert.equal(physics('Concert', false).best(2, 4), 64);
  assert.equal(pull(12), 4);
  for (const size of SIZES) for (const low of [false, true]) {
    const p = physics(size, low);
    for (let i = 0; i < 4; i++) for (let c = 0; c < 12; c++) {
      const n = p.best(i, c);
      assert.equal(pitchClass(n), c);
      assert.ok(n - p.base[i] <= 2);
      assert.equal(p.zone(n + 12 - p.base[i]), 'stop');
    }
  }
});
test('ready-made tunings are checked against the strings', () => {
  assert.equal(physics('Concert', false).judge(PRESETS[1].notes).problem, 'strings');
  assert.equal(physics('Concert', true).judge(PRESETS[0].notes).problem, 'high');
  assert.ok(physics('Tenor', false).judge(PRESETS[3].notes).tight);
  assert.ok(!physics('Soprano', false).judge(PRESETS[3].notes).tight);
});
test('dial advice', () => {
  const read = (pitch, lock, otherString = false) => evaluate({ pitch, lock, otherString, notes: [67, 60, 64, 69], phys: physics('Concert', false), tolerance: 3, anyNote: false }).kind;
  assert.deepEqual([read(64.02, null), read(63.8, null), read(62.6, null), read(62.6, 1), read(60, 3), read(69, 2, true)], ['ok', 'low', 'ask', 'stop', 'ask', 'ask']);
});
test('steps through a new tuning, and refuses an unsafe one', () => {
  const m = new Tuner(null);
  m.pick(PRESETS[0]);
  for (let i = 0; i < 12; i++) m.hear(392);
  assert.ok(m.done[0]);
  for (let i = 0; i < 20; i++) m.hear(null);
  assert.equal(m.lock, 1);
  m.pick(PRESETS[1]);
  assert.ok(m.block);
  assert.equal(m.tuning.id, 'p0');
});
test('asks about the wrong string, and stops an overwound one', () => {
  const a = new Tuner(null), b = new Tuner(null);
  a.toggleLock(2);
  for (let i = 0; i < 8; i++) a.hear(440);
  assert.equal(a.reading.kind, 'ask');
  b.toggleLock(2);
  for (let i = 0; i <= 60; i++) b.hear(toHz(64 + i * 0.05));
  assert.equal(b.reading.kind, 'stop');
});
test('own tunings are added, kept after closing, edited and deleted', () => {
  const box = {}, store = { getItem: (k) => box[k] ?? null, setItem: (k, v) => { box[k] = v; } };
  const m = new Tuner(store);
  m.add(); m.draft.name = 'Mine'; m.draft.notes[1] = 62; m.saveDraft();
  const again = new Tuner(store);
  assert.equal(again.tuning.name, 'Mine');
  assert.deepEqual(again.tuning.notes, [67, 62, 64, 69]);
  again.edit(again.tuning); again.deleteDraft();
  assert.equal(new Tuner(store).tuning.id, 'p0');
});
test('the hand stays calm on a shaky note, and still follows the peg', () => {
  let seed = 3;
  const shake = () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648 - 0.5) * 0.12;
  const m = new Tuner(null), seen = [];
  m.toggleLock(2);
  m.hear(toHz(64.2), 0.1);
  for (let i = 0; i < 60; i++) { m.hear(toHz(63.85 + shake() + (i % 17 === 5 ? 12 : 0)), 0.1 - i * 0.001); if (i > 12) seen.push(m.pitch); }
  assert.ok(Math.max(...seen) - Math.min(...seen) < 0.08, 'a 12-cent shake shows as less than 8');
  for (let i = 0; i < 30; i++) m.hear(toHz(64), 0.05);
  assert.equal(m.reading.kind, 'ok');
});
test('stays in tune at the edge instead of flickering', () => {
  const m = new Tuner(null), kinds = new Set();
  m.toggleLock(2);
  for (let i = 0; i < 20; i++) m.hear(toHz(64), 0.1);
  for (let i = 0; i < 60; i++) { m.hear(toHz(64.033 + (i % 8 < 4 ? 0.008 : -0.008)), 0.1); kinds.add(m.reading.kind); }
  assert.deepEqual([...kinds], ['ok']);
  for (let i = 0; i < 30; i++) m.hear(toHz(64.08), 0.1);
  assert.equal(m.reading.kind, 'high');
});
