// Finds the pitch of a plucked string by comparing the sound with a delayed copy of itself
// (the McLeod pitch method). Follows App/PitchDetector.swift.
export const WINDOW = 4096;

export function makeDetector(sampleRate) {
  const minLag = Math.floor(sampleRate / 1100), maxLag = Math.min(Math.floor(sampleRate / 62), WINDOW / 2);
  const match = new Float64Array(maxLag + 3), x = new Float64Array(WINDOW);
  const refine = (i) => {
    const a = match[i - 1], b = match[i], c = match[i + 1], d = a - 2 * b + c;
    return d === 0 ? i : i + (0.5 * (a - c)) / d;
  };
  return function detect(input, minLevel, minClarity) {
    const n = WINDOW;
    let mean = 0, energy = 0;
    for (let i = 0; i < n; i++) mean += input[i];
    mean /= n;
    for (let i = 0; i < n; i++) { x[i] = input[i] - mean; energy += x[i] * x[i]; }
    detect.level = Math.sqrt(energy / n);
    if (detect.level < minLevel) return null;
    let m = 2 * energy;
    for (let t = 0; t <= maxLag + 1; t++) {
      let r = 0;
      for (let i = 0, end = n - t; i < end; i++) r += x[i] * x[i + t];
      if (t > 0) m -= x[t - 1] * x[t - 1] + x[n - t] * x[n - t];
      match[t] = m > 0 ? (2 * r) / m : 0;
    }
    let t = 1, best = 0;
    while (t < maxLag && match[t] > 0) t++;
    const peaks = [];
    while (t < maxLag) {
      while (t < maxLag && match[t] <= 0) t++;
      let top = -1;
      while (t < maxLag && match[t] > 0) {
        if (match[t] > match[t - 1] && match[t] >= match[t + 1] && (top < 0 || match[t] > match[top])) top = t;
        t++;
      }
      if (top >= minLag) { peaks.push(top); best = Math.max(best, match[top]); }
    }
    if (!peaks.length || best < minClarity) return null;
    const first = peaks.find((p) => match[p] >= 0.9 * best);
    // Measuring over several vibrations gives a much finer answer than measuring one.
    let period = refine(first);
    for (let k = 2; k * period < maxLag - 2; k++) {
      const guess = Math.round(k * period);
      let top = guess;
      for (let j = guess - 2; j <= guess + 2; j++) if (match[j] > match[top]) top = j;
      if (Math.abs(top - guess) === 2 || match[top] < 0.8 * match[first]) break;
      period = refine(top) / k;
    }
    return sampleRate / period;
  };
}

const median = (v) => {
  const s = [...v].sort((a, b) => a - b), h = s.length >> 1;
  return s.length % 2 ? s[h] : (s[h - 1] + s[h]) / 2;
};

// Steadies the readings, about 23 a second, so the hand glides instead of shaking:
//  - A string is sharp for a moment just after it is plucked, so that moment is skipped.
//  - The middle of the last few readings is used, so one wrong reading changes nothing.
//  - Small changes are followed slowly and big ones quickly, so it is calm but keeps up with the peg.
//    In the first half second it settles faster, so a short note still gets the right answer.
//  - When the note has nearly faded away, the last good answer stays.
export function makeSteadier() {
  const SKIP = 3, KEEP = 7;
  let recent = [], strays = [], value = null, skip = 0, last = 0, peak = 0, age = 0;
  return {
    reset() { recent = []; strays = []; value = null; skip = 0; last = 0; peak = 0; age = 0; },
    // Returns the steady pitch, or null when there is nothing new to show.
    add(midi, level = 1) {
      if (level > last * 1.6) { skip = SKIP; peak = level; age = 0; recent = []; strays = []; }
      last = level;
      peak = Math.max(peak, level);
      if (midi === null || level < peak * 0.05) return null;
      if (skip > 0) { skip--; return null; }
      if (recent.length && Math.abs(midi - median(recent)) > 0.6) {
        strays.push(midi);
        if (strays.length < 3) return null;
        recent = strays;
        strays = [];
      } else {
        strays = [];
        recent.push(midi);
        if (recent.length > KEEP) recent.shift();
      }
      if (recent.length < 3) return null;
      const middle = median(recent);
      const gap = value === null ? Infinity : Math.abs(middle - value);
      value = gap > 1 ? middle : value + (middle - value) * Math.min(0.6, (age++ < 10 ? 0.25 : 0.05) + (gap * 6) ** 2);
      return value;
    },
  };
}
