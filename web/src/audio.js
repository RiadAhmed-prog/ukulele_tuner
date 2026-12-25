import { makeDetector, WINDOW } from './pitch.js';

// All sound stays on the phone. Nothing is recorded or sent.
let ctx = null, stream = null, timer = null, node = null;

const context = () => (ctx ??= new (window.AudioContext || window.webkitAudioContext)());
const session = (type) => { try { if (navigator.audioSession) navigator.audioSession.type = type; } catch {} };
const live = () => !!stream && stream.getAudioTracks().some((t) => t.readyState === 'live');

export async function startMic(onFrame, isQuiet) {
  session('play-and-record');
  const c = context();
  c.resume().catch(() => {});
  if (!live()) {
    // Phone-call clean-up bends the sound of a string, so it is switched off.
    stream = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } });
    node?.disconnect();
    node = null;
  }
  stream.getAudioTracks().forEach((t) => { t.enabled = true; });
  await Promise.race([c.resume(), new Promise((r) => setTimeout(r, 600))]);
  if (c.state !== 'running') return 'tap';
  if (!node) {
    const analyser = c.createAnalyser(), mute = c.createGain();
    analyser.fftSize = WINDOW;
    mute.gain.value = 0;
    node = c.createMediaStreamSource(stream);
    node.connect(analyser); analyser.connect(mute); mute.connect(c.destination);
    node.analyser = analyser;
  }
  const detect = makeDetector(c.sampleRate), buffer = new Float32Array(WINDOW), analyser = node.analyser;
  clearInterval(timer);
  timer = setInterval(() => {
    if (c.state !== 'running' || !live()) return;
    analyser.getFloatTimeDomainData(buffer);
    const quiet = isQuiet();
    const hz = detect(buffer, quiet ? 0.002 : 0.0008, quiet ? 0.85 : 0.75);
    onFrame(hz, detect.level);
  }, 43);
  return 'on';
}

// The microphone is paused, not closed, because the iPhone may ask again each time it is opened.
export function pauseMic() {
  clearInterval(timer);
  timer = null;
  stream?.getAudioTracks().forEach((t) => { t.enabled = false; });
}
export const isListening = () => timer !== null && live() && ctx?.state === 'running';

let tone = null;
export function stopTone() {
  if (!tone) return;
  const { gain, parts } = tone, now = ctx.currentTime;
  gain.gain.cancelScheduledValues(now);
  gain.gain.setTargetAtTime(0, now, 0.02);
  parts.forEach((o) => { try { o.stop(now + 0.15); } catch {} });
  tone = null;
}
export function playTone(hz, hold) {
  stopTone();
  if (!live()) session('playback');
  const c = context();
  c.resume().catch(() => {});
  const now = c.currentTime + 0.02, gain = c.createGain();
  gain.connect(c.destination);
  const parts = [[1, 0.3], [2, 0.12], [3, 0.05], [4, 0.02]].map(([h, level]) => {
    const o = c.createOscillator(), g = c.createGain();
    o.frequency.value = hz * h;
    g.gain.setValueAtTime(0, now);
    g.gain.linearRampToValueAtTime(level, now + 0.005);
    if (!hold) { g.gain.setTargetAtTime(0, now + 0.005, 1 / (1.2 + h * 0.8)); }
    o.connect(g); g.connect(gain); o.start(now);
    if (!hold) o.stop(now + 2.2);
    return o;
  });
  tone = { gain, parts };
}
