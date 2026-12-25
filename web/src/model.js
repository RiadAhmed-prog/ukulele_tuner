import { FLATS, PRESETS, SHARPS, evaluate, physics, pitchClass, pull, toHz, toMidi } from './music.js';
import { makeSteadier } from './pitch.js';

const DEFAULTS = { mine: [], selected: 'p0', size: 'Concert', lowG: false, a4: 440, tolerance: 3, filterNoise: true, leftHanded: false, flats: false, holdTone: false };
const none = () => [false, false, false, false];

// Everything the screens show. Follows App/TunerModel.swift.
export class Tuner {
  constructor(store) {
    this.store = store;
    this.settings = { ...DEFAULTS };
    try { Object.assign(this.settings, JSON.parse(store?.getItem('uke-tuner') || '{}')); } catch {}
    Object.assign(this, { tab: 'tune', anyNote: false, sheet: false, block: null, draft: null, pitch: null, lock: null, done: none(), playing: null, mic: 'starting' });
    Object.assign(this, { guided: false, otherString: false, tracked: null, steady: 0, silent: 0, steadier: makeSteadier(), before: null, calm: null, calmAge: 0, changed: () => {} });
  }
  set(values) { Object.assign(this.settings, values); try { this.store?.setItem('uke-tuner', JSON.stringify(this.settings)); } catch {} this.changed(); }

  get phys() { return physics(this.settings.size, this.settings.lowG); }
  get homeID() { return this.settings.size === 'Baritone' ? 'p2' : this.settings.lowG ? 'p1' : 'p0'; }
  get tunings() { return [...this.settings.mine, ...PRESETS]; }
  get tuning() { const all = this.tunings; return all.find((t) => t.id === this.settings.selected) ?? all.find((t) => t.id === this.homeID); }
  get names() { return this.settings.flats ? FLATS : SHARPS; }
  get order() { return this.settings.leftHanded ? [3, 2, 1, 0] : [0, 1, 2, 3]; }
  name(m) { return this.names[pitchClass(m)]; }
  hz(m) { return toHz(m, this.settings.a4); }
  // The hand and colour follow `reading`. The words and numbers follow `words`, which changes only a few times a second.
  get reading() { return this.read(this.pitch); }
  get words() { return this.read(this.pitch === null ? null : this.calm ?? this.pitch); }
  read(pitch) {
    return evaluate({ before: this.before, pitch, notes: this.tuning.notes, phys: this.phys, lock: this.lock, tolerance: this.settings.tolerance, anyNote: this.anyNote, otherString: this.otherString });
  }
  get hint() {
    if (this.mic === 'denied') return 'Microphone is off';
    if (this.mic === 'failed') return 'Can’t hear anything';
    if (this.mic === 'tap') return 'Ready when you are';
    const r = this.words, note = this.name(r.target), far = Math.abs(r.cents) > 50;
    switch (r.kind) {
      case 'idle': return 'Listening…';
      case 'ok': return this.anyNote ? `That’s ${note}, in tune` : 'In tune';
      case 'stop': return 'Stop. Loosen it now';
      case 'ask': return this.lock === null ? 'Which string is this?' : `Is this the ${note} string?`;
      case 'low': return far ? 'Much too low' : 'Too low';
      default: return far ? 'Much too high' : 'Too high';
    }
  }
  get subHint() {
    if (this.mic === 'denied') return 'Tap here and choose Allow';
    if (this.mic === 'failed') return 'Tap here to try again';
    if (this.mic === 'tap') return 'Tap the dial to start listening';
    if (this.anyNote) return 'Highlighted notes belong to your tuning';
    const r = this.words, note = this.name(r.target);
    switch (r.kind) {
      case 'idle': return this.lock === null ? 'Play any string' : `Play the ${note} string (string ${4 - r.string})`;
      case 'ok': return this.done.every(Boolean) ? 'All four strings are ready. Go play!' : 'Now play the next string';
      case 'stop': return `${Math.round(pull((this.calm ?? this.pitch) - this.phys.base[r.string]) * 100)}% of its normal pull. It could snap`;
      case 'ask': return this.lock === null ? 'Tap it below before you turn a peg' : `Check first, then ${r.cents < 0 ? 'tighten' : 'loosen'} it slowly`;
      case 'low': return `Tighten the ${note} string${r.cents < -50 ? ' slowly' : ''}`;
      default: return `Loosen the ${note} string`;
    }
  }

  clearPitch() { Object.assign(this, { pitch: null, calm: null, before: null, otherString: false, steady: 0, silent: 0 }); this.steadier.reset(); }

  hear(hz, level) {
    const p = this.steadier.add(hz === null ? null : toMidi(hz, this.settings.a4), level);
    if (hz === null) {
      this.silent++;
      this.steady = 0;
      if (this.silent === 12) this.steadier.reset();
      if ((this.silent === 19 && this.moveOn()) || (this.silent === 70 && this.pitch !== null)) { this.clearPitch(); this.changed(); }
      return;
    }
    this.silent = 0;
    if (p === null) return;
    if (this.pitch !== null && Math.abs(p - this.pitch) > 1.5) this.moveOn();
    // A jump that lands on another string's note is most likely that other string.
    const notes = this.tuning.notes;
    if (this.lock !== null) {
      const jumped = this.tracked === null || Math.abs(p - this.tracked) > 2.5;
      const nearLocked = Math.abs(p - notes[this.lock]) < 1;
      this.otherString = jumped && !nearLocked && notes.some((n, i) => i !== this.lock && Math.abs(p - n) < 1);
      if (!this.otherString) this.tracked = p;
    } else this.otherString = false;
    this.pitch = p;
    const r = this.reading;
    if (++this.calmAge >= 6 || this.calm === null || r.kind !== this.before?.kind || r.target !== this.before?.target || Math.abs(p - this.calm) > 0.15) { this.calm = p; this.calmAge = 0; }
    this.before = r;
    if (!this.anyNote) {
      this.steady = r.kind === 'ok' ? this.steady + 1 : 0;
      if (this.steady === 6) this.done[r.string] = true;
      else if (this.done[r.string] && ['low', 'high', 'stop'].includes(r.kind) && Math.abs(r.cents) > this.settings.tolerance + 2) this.done[r.string] = false;
    }
    this.changed();
  }
  // While stepping through a new tuning, goes to the next string once this one is in tune.
  moveOn() {
    if (!this.guided || this.lock === null || !this.done[this.lock]) return false;
    const next = this.done.indexOf(false);
    this.lock = next < 0 ? null : next;
    this.guided = this.lock !== null;
    this.tracked = null;
    this.otherString = false;
    return true;
  }
  toggleLock(i) { Object.assign(this, { lock: this.lock === i ? null : i, guided: false, tracked: null, otherString: false, steady: 0, before: null }); this.changed(); }

  pick(t) {
    const { problem } = this.phys.judge(t.notes);
    if (problem) {
      this.block = `${t.name} ${problem === 'high' ? 'would pull a string too hard' : 'is too low for the strings you have on'}. Fit the right strings, then update My ukulele in Settings.`;
    } else { this.use(t.id, true); this.sheet = false; }
    this.changed();
  }
  use(id, stepByStep) {
    this.set({ selected: id });
    Object.assign(this, { done: none(), lock: stepByStep ? 0 : null, guided: stepByStep, tracked: null });
    this.clearPitch();
  }
  add() { Object.assign(this, { draft: { id: null, name: 'My tuning', notes: [...this.phys.base], string: 0 }, sheet: false }); this.changed(); }
  edit(t) {
    const ph = this.phys, mine = t.id[0] === 'm';
    const notes = t.notes.map((n, i) => (ph.zone(n - ph.base[i]) === 'stop' ? ph.best(i, n) : n));
    Object.assign(this, { draft: { id: mine ? t.id : null, name: mine ? t.name : `${t.name} copy`, notes, string: 0 }, sheet: false });
    this.changed();
  }
  cancelDraft() { Object.assign(this, { draft: null, sheet: true, block: null }); this.changed(); }
  saveDraft() {
    const d = this.draft, t = { id: d.id ?? `m${Date.now()}`, name: d.name.trim() || 'My tuning', notes: d.notes };
    this.set({ mine: d.id ? this.settings.mine.map((x) => (x.id === d.id ? t : x)) : [...this.settings.mine, t] });
    this.draft = null;
    if (!this.phys.judge(t.notes).problem) { this.use(t.id, true); Object.assign(this, { tab: 'tune', anyNote: false }); }
    else { if (this.settings.selected === t.id) this.use(this.homeID, false); this.sheet = true; }
    this.changed();
  }
  deleteDraft() {
    const { id } = this.draft;
    this.set({ mine: this.settings.mine.filter((t) => t.id !== id) });
    if (this.settings.selected === id) this.use(this.homeID, false);
    Object.assign(this, { draft: null, sheet: true, block: null });
    this.changed();
  }
  // Different strings are on, so go back to the tuning they are made for.
  refit(values) {
    const before = String(this.phys.base);
    this.set(values);
    if (String(this.phys.base) !== before || this.phys.judge(this.tuning.notes).problem) this.use(this.homeID, false);
  }
}
