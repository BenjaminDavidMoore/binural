import { Injectable, computed, signal } from '@angular/core';
import { Album, AlbumTrack } from './albums';

export type Waveform = 'sine' | 'square' | 'triangle' | 'sawtooth' | 'custom';
export type Mode = 'off' | 'noise' | 'music';
export type NoiseColor = 'white' | 'pink' | 'brown';

const HARMONIC_COUNT = 8;
// Render duration in seconds. Any frequency that is a multiple of (1/SECONDS)
// completes an integer number of cycles, so the loop seam is sample-perfect.
// 10s × 44.1 kHz = 882,000 samples ≈ 1.7 MB stereo PCM — small enough for
// instant blob creation, large enough that 0.1 Hz precision loops cleanly.
const RENDER_SECONDS = 10;
const RENDER_SAMPLE_RATE = 44100;
// Debounce param-change re-renders so rapid +/- nudges don't trigger 6 renders.
const RENDER_DEBOUNCE_MS = 80;
const MIX_STORAGE_KEY = 'binaural.mixWithOtherApps';

// The Audio Session API (navigator.audioSession, Safari 17+). It is the only
// lever a web page has over the iOS audio-session category, and that category
// is what decides whether our sound coexists with Apple Music / Spotify or
// fights them:
//   'playback' → AVAudioSessionCategoryPlayback: exclusive. Keeps playing with
//                the screen locked and shows on the lock screen, but the moment
//                another app starts audio iOS interrupts us (and vice-versa).
//   'ambient'  → AVAudioSessionCategoryAmbient: mixes with other apps' audio,
//                but follows the ring/silent switch and is suspended when the
//                PWA leaves the foreground or the screen locks.
// WebKit never adds MixWithOthers to the playback category, so there is no
// "both": it is one or the other, hence the user-facing toggle.
type AudioSessionType = 'auto' | 'playback' | 'transient' | 'transient-solo' | 'ambient' | 'play-and-record';
interface NavigatorWithAudioSession extends Navigator {
  audioSession?: { type: AudioSessionType };
}

@Injectable({ providedIn: 'root' })
export class BinauralAudioService {
  readonly leftFreq = signal(200);
  readonly rightFreq = signal(210);
  readonly waveform = signal<Waveform>('sine');
  readonly customHarmonics = signal<number[]>(
    Array.from({ length: HARMONIC_COUNT }, (_, i) => (i === 0 ? 1 : 0))
  );

  readonly mode = signal<Mode>('off');
  readonly noiseColor = signal<NoiseColor>('pink');
  readonly album = signal<Album | null>(null);
  readonly trackIndex = signal(0);
  readonly ambientVolume = signal(0.35);
  readonly trackLoading = signal(false);
  readonly trackError = signal<string | null>(null);

  readonly masterVolume = signal(0.25);
  readonly isPlaying = signal(false);
  readonly isAmbientPlaying = signal(false);

  // true  → 'ambient' session: plays alongside other apps' audio (default —
  //         the whole point of layering a tone under your own music).
  // false → 'playback' session: exclusive, but survives the lock screen.
  readonly mixWithOtherApps = signal(true);
  // Whether this browser exposes the Audio Session API at all. Everywhere but
  // Safari the toggle is a no-op, so the UI can say so instead of pretending.
  readonly canConfigureAudioSession = signal(false);

  readonly carrier = computed(() => (this.leftFreq() + this.rightFreq()) / 2);
  readonly beat = computed(() => Math.abs(this.rightFreq() - this.leftFreq()));
  readonly isSynced = computed(() => this.leftFreq() === this.rightFreq());

  readonly currentTrack = computed<AlbumTrack | null>(() => {
    const a = this.album();
    if (!a || a.tracks.length === 0) return null;
    const i = this.trackIndex() % a.tracks.length;
    return a.tracks[i];
  });

  // The three playback elements. Each one is a plain HTMLAudioElement whose src
  // is a blob: URL (rendered WAV) for binaural/noise, or a remote URL for
  // music. Critically, none of them are routed through createMediaElementSource
  // — that's the iOS background-suspension trap. As long as an element has a
  // real src and is playing, iOS keeps it producing audio when the PWA is
  // backgrounded or the screen is locked.
  private binauralEl: HTMLAudioElement | null = null;
  private binauralUrl: string | null = null;
  private musicEl: HTMLAudioElement | null = null;
  private noiseEl: HTMLAudioElement | null = null;
  private noiseUrl: string | null = null;

  private renderTimer: ReturnType<typeof setTimeout> | null = null;
  private wakeLock: WakeLockSentinel | null = null;

  constructor() {
    if (typeof document !== 'undefined') {
      document.addEventListener('visibilitychange', this.handleVisibilityChange);
    }
    if (typeof navigator !== 'undefined') {
      this.canConfigureAudioSession.set(
        !!(navigator as NavigatorWithAudioSession).audioSession
      );
    }
    this.mixWithOtherApps.set(this.loadMixPreference());
    this.applyAudioSessionType();
  }

  private handleVisibilityChange = () => {
    if (typeof document === 'undefined') return;
    if (document.visibilityState !== 'visible') return;
    if (!this.anyPlaying()) return;
    // Reacquire wake lock when returning to foreground — iOS releases it on
    // backgrounding.
    this.acquireWakeLock();
    // In 'ambient' mode iOS suspends our elements while we are backgrounded or
    // locked; pick them back up on return. In 'playback' mode they either kept
    // playing or were interrupted by another app — resuming there would yank
    // the audio away from that app, so leave it to the user.
    if (this.mixWithOtherApps()) this.resumePausedElements();
  };

  // -- audio session (mix vs exclusive) --------------------------------------

  setMixWithOtherApps(mix: boolean) {
    if (this.mixWithOtherApps() === mix) return;
    this.mixWithOtherApps.set(mix);
    this.saveMixPreference(mix);
    this.applyAudioSessionType();
    // WebKit recomputes the session category when the type changes, but a
    // play() nudge makes sure elements that were interrupted under the old
    // category come back under the new one.
    if (this.anyPlaying()) this.resumePausedElements();
  }

  private applyAudioSessionType() {
    if (typeof navigator === 'undefined') return;
    const session = (navigator as NavigatorWithAudioSession).audioSession;
    if (!session) return;
    try {
      session.type = this.mixWithOtherApps() ? 'ambient' : 'playback';
    } catch {
      /* type not supported by this WebKit build; leave it on auto */
    }
  }

  private resumePausedElements() {
    const els: (HTMLAudioElement | null)[] = [];
    if (this.isPlaying()) els.push(this.binauralEl);
    if (this.isAmbientPlaying()) els.push(this.noiseEl, this.musicEl);
    for (const el of els) {
      if (el && el.paused && el.src) {
        el.play().catch(() => {
          /* may need a user gesture; the play button will re-trigger */
        });
      }
    }
  }

  private loadMixPreference(): boolean {
    try {
      const raw = globalThis.localStorage?.getItem(MIX_STORAGE_KEY);
      return raw === null || raw === undefined ? true : raw === 'true';
    } catch {
      return true;
    }
  }

  private saveMixPreference(mix: boolean) {
    try {
      globalThis.localStorage?.setItem(MIX_STORAGE_KEY, String(mix));
    } catch {
      /* private mode or storage disabled */
    }
  }

  // -- frequency setters ----------------------------------------------------

  setLeftFreq(hz: number) {
    const v = this.clampFreq(hz);
    this.leftFreq.set(v);
    if (this.isPlaying()) this.scheduleBinauralRender();
  }

  setRightFreq(hz: number) {
    const v = this.clampFreq(hz);
    this.rightFreq.set(v);
    if (this.isPlaying()) this.scheduleBinauralRender();
  }

  nudgeLeft(delta: number) {
    this.setLeftFreq(this.leftFreq() + delta);
  }

  nudgeRight(delta: number) {
    this.setRightFreq(this.rightFreq() + delta);
  }

  setCarrier(hz: number) {
    const b = this.beat();
    const half = b / 2;
    this.setLeftFreq(hz - half);
    this.setRightFreq(hz + half);
  }

  setBeat(hz: number) {
    const c = this.carrier();
    const half = Math.max(0, hz) / 2;
    this.setLeftFreq(c - half);
    this.setRightFreq(c + half);
  }

  nudgeCarrier(delta: number) {
    this.setCarrier(this.carrier() + delta);
  }

  nudgeBeat(delta: number) {
    this.setBeat(this.beat() + delta);
  }

  sync() {
    const c = this.carrier();
    this.setLeftFreq(c);
    this.setRightFreq(c);
  }

  nudgeSync(delta: number) {
    const target = this.carrier() + delta;
    this.setLeftFreq(target);
    this.setRightFreq(target);
  }

  smartNudge(delta: number) {
    if (this.isSynced()) this.nudgeSync(delta);
    else this.nudgeBeat(delta);
  }

  setWaveform(w: Waveform) {
    this.waveform.set(w);
    if (this.isPlaying()) this.scheduleBinauralRender();
  }

  setCustomHarmonic(index: number, amplitude: number) {
    const arr = [...this.customHarmonics()];
    arr[index] = amplitude;
    this.customHarmonics.set(arr);
    if (this.waveform() === 'custom' && this.isPlaying()) {
      this.scheduleBinauralRender();
    }
  }

  // -- ambient setters ------------------------------------------------------

  setMode(m: Mode) {
    this.mode.set(m);
    if (this.isAmbientPlaying()) this.switchAmbientSource();
  }

  setNoiseColor(c: NoiseColor) {
    this.noiseColor.set(c);
    if (this.isAmbientPlaying() && this.mode() === 'noise') {
      this.startNoise();
    }
  }

  setAlbum(a: Album | null) {
    const isSameAlbum = a?.id === this.album()?.id;
    this.album.set(a);
    if (!isSameAlbum) this.trackIndex.set(0);
    if (this.isAmbientPlaying() && this.mode() === 'music') {
      this.startMusic();
    }
  }

  // -- volume setters -------------------------------------------------------

  setAmbientVolume(v: number) {
    const vv = this.clamp01(v);
    this.ambientVolume.set(vv);
    if (this.noiseEl) this.noiseEl.volume = vv;
    if (this.musicEl) this.musicEl.volume = vv;
  }

  setMasterVolume(v: number) {
    const vv = this.clamp01(v);
    this.masterVolume.set(vv);
    if (this.binauralEl) this.binauralEl.volume = vv;
  }

  // -- transport ------------------------------------------------------------

  async start() {
    if (this.isPlaying()) return;
    this.applyAudioSessionType();
    await this.refreshBinaural();
    this.isPlaying.set(true);
    this.acquireWakeLock();
    this.updateMediaSession();
  }

  async stop() {
    if (!this.isPlaying()) return;
    if (this.binauralEl) {
      this.binauralEl.pause();
    }
    this.isPlaying.set(false);
    if (!this.isAmbientPlaying()) this.releaseWakeLock();
    this.updateMediaSession();
  }

  async toggle() {
    if (this.isPlaying()) await this.stop();
    else await this.start();
  }

  async startAmbient() {
    if (this.isAmbientPlaying()) return;
    if (this.mode() === 'off') return;
    this.applyAudioSessionType();
    this.switchAmbientSource();
    this.isAmbientPlaying.set(true);
    this.acquireWakeLock();
    this.updateMediaSession();
  }

  async stopAmbient() {
    if (!this.isAmbientPlaying()) return;
    this.teardownNoise();
    this.teardownMusic();
    this.isAmbientPlaying.set(false);
    if (!this.isPlaying()) this.releaseWakeLock();
    this.updateMediaSession();
  }

  async toggleAmbient() {
    if (this.isAmbientPlaying()) await this.stopAmbient();
    else await this.startAmbient();
  }

  // -- binaural rendering ---------------------------------------------------

  private scheduleBinauralRender() {
    if (this.renderTimer !== null) clearTimeout(this.renderTimer);
    this.renderTimer = setTimeout(() => {
      this.renderTimer = null;
      if (this.isPlaying()) {
        this.refreshBinaural().catch(() => {
          /* render fails are non-fatal */
        });
      }
    }, RENDER_DEBOUNCE_MS);
  }

  private async refreshBinaural() {
    const blob = await this.renderBinauralWav();
    const url = URL.createObjectURL(blob);

    if (!this.binauralEl) {
      const el = new Audio();
      el.loop = true;
      el.preload = 'auto';
      el.setAttribute('playsinline', 'true');
      el.setAttribute('webkit-playsinline', 'true');
      // Don't append to DOM — detached audio elements still play. iOS doesn't
      // require the element to be in the tree for background playback as long
      // as it has a real (non-streaming) src.
      this.binauralEl = el;
    }

    const wasPlaying = !this.binauralEl.paused;
    const currentTime = this.binauralEl.currentTime || 0;

    // Swap src; revoke the previous blob URL after the swap completes so the
    // browser doesn't hold the old buffer in memory.
    const previousUrl = this.binauralUrl;
    this.binauralUrl = url;
    this.binauralEl.src = url;
    this.binauralEl.volume = this.masterVolume();
    // Resume from approximately the same loop position to minimise the audible
    // gap when params change mid-playback. The new render aligns with the loop
    // because the duration is a multiple of all valid frequency periods.
    this.binauralEl.currentTime = currentTime % RENDER_SECONDS;
    try {
      await this.binauralEl.play();
    } catch {
      /* iOS may block if called outside user gesture; will retry on next tap */
    }

    if (previousUrl) {
      // Defer revoke a little so the audio element finishes handing off.
      setTimeout(() => URL.revokeObjectURL(previousUrl), 200);
    }

    // Suppress the unused warning for wasPlaying; useful for future logic.
    void wasPlaying;
  }

  private async renderBinauralWav(): Promise<Blob> {
    const length = RENDER_SAMPLE_RATE * RENDER_SECONDS;
    // OfflineAudioContext renders synchronously off the main thread (in a
    // worker-like context inside the browser) and produces a static AudioBuffer
    // we can encode and ship to the audio element.
    const offline = new OfflineAudioContext({
      numberOfChannels: 2,
      length,
      sampleRate: RENDER_SAMPLE_RATE,
    });

    // Explicit channel routing: L oscillator → channel 0, R → channel 1.
    const merger = offline.createChannelMerger(2);
    merger.connect(offline.destination);

    const gainL = offline.createGain();
    const gainR = offline.createGain();
    gainL.gain.value = 0.5;
    gainR.gain.value = 0.5;

    const oscL = offline.createOscillator();
    const oscR = offline.createOscillator();
    this.applyOscillatorType(offline, oscL);
    this.applyOscillatorType(offline, oscR);
    oscL.frequency.value = this.leftFreq();
    oscR.frequency.value = this.rightFreq();

    oscL.connect(gainL);
    gainL.connect(merger, 0, 0);
    oscR.connect(gainR);
    gainR.connect(merger, 0, 1);

    oscL.start();
    oscR.start();

    const buffer = await offline.startRendering();
    return this.audioBufferToWavBlob(buffer);
  }

  private applyOscillatorType(ctx: BaseAudioContext, osc: OscillatorNode) {
    const w = this.waveform();
    if (w === 'custom') {
      const harm = this.customHarmonics();
      const real = new Float32Array(harm.length + 1);
      const imag = new Float32Array(harm.length + 1);
      for (let i = 0; i < harm.length; i++) {
        imag[i + 1] = harm[i];
      }
      const wave = ctx.createPeriodicWave(real, imag, {
        disableNormalization: false,
      });
      osc.setPeriodicWave(wave);
    } else {
      osc.type = w as OscillatorType;
    }
  }

  // -- ambient (noise / music) ---------------------------------------------

  private switchAmbientSource() {
    // Tear down whichever isn't currently selected, then start the right one.
    if (this.mode() === 'noise') {
      this.teardownMusic();
      this.startNoise();
    } else if (this.mode() === 'music') {
      this.teardownNoise();
      this.startMusic();
    } else {
      this.teardownNoise();
      this.teardownMusic();
    }
  }

  private async startNoise() {
    this.teardownNoise();

    const blob = await this.renderNoiseWav();
    const url = URL.createObjectURL(blob);
    this.noiseUrl = url;

    const el = new Audio();
    el.loop = true;
    el.preload = 'auto';
    el.setAttribute('playsinline', 'true');
    el.setAttribute('webkit-playsinline', 'true');
    el.src = url;
    el.volume = this.ambientVolume();
    this.noiseEl = el;
    try {
      await el.play();
    } catch {
      /* user gesture may be required */
    }
  }

  private renderNoiseWav(): Promise<Blob> {
    return new Promise((resolve) => {
      // Noise doesn't need OfflineAudioContext — generating the samples
      // directly is faster and simpler. 4 seconds of mono noise loops fine.
      const sampleRate = RENDER_SAMPLE_RATE;
      const durationSec = 4;
      const numSamples = sampleRate * durationSec;
      const data = new Float32Array(numSamples);

      const color = this.noiseColor();
      if (color === 'white') {
        for (let i = 0; i < numSamples; i++) data[i] = Math.random() * 2 - 1;
      } else if (color === 'pink') {
        // Paul Kellet's pink-noise approximation.
        let b0 = 0,
          b1 = 0,
          b2 = 0,
          b3 = 0,
          b4 = 0,
          b5 = 0,
          b6 = 0;
        for (let i = 0; i < numSamples; i++) {
          const white = Math.random() * 2 - 1;
          b0 = 0.99886 * b0 + white * 0.0555179;
          b1 = 0.99332 * b1 + white * 0.0750759;
          b2 = 0.969 * b2 + white * 0.153852;
          b3 = 0.8665 * b3 + white * 0.3104856;
          b4 = 0.55 * b4 + white * 0.5329522;
          b5 = -0.7616 * b5 - white * 0.016898;
          const pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362;
          b6 = white * 0.115926;
          data[i] = pink * 0.11;
        }
      } else {
        let last = 0;
        for (let i = 0; i < numSamples; i++) {
          const white = Math.random() * 2 - 1;
          last = (last + 0.02 * white) / 1.02;
          data[i] = last * 3.5;
        }
      }

      // Wrap as a mono AudioBuffer-shaped object and encode.
      const fakeBuffer = {
        numberOfChannels: 1,
        sampleRate,
        length: numSamples,
        getChannelData: () => data,
      } as unknown as AudioBuffer;

      resolve(this.audioBufferToWavBlob(fakeBuffer));
    });
  }

  private startMusic() {
    this.teardownMusic();

    const album = this.album();
    if (!album || album.tracks.length === 0) {
      this.trackError.set('no album selected');
      return;
    }
    this.trackError.set(null);
    this.trackLoading.set(true);

    const el = new Audio();
    // No crossOrigin — without createMediaElementSource we don't need CORS.
    el.preload = 'auto';
    el.setAttribute('playsinline', 'true');
    el.setAttribute('webkit-playsinline', 'true');
    el.addEventListener('ended', this.handleTrackEnded);
    el.addEventListener('canplay', () => this.trackLoading.set(false));
    el.addEventListener('error', () => {
      this.trackLoading.set(false);
      this.trackError.set('failed to load track');
    });

    const track = album.tracks[this.trackIndex() % album.tracks.length];
    el.src = track.url;
    el.volume = this.ambientVolume();
    this.musicEl = el;

    el.play().catch((err: unknown) => {
      const msg = err instanceof Error ? err.message : 'playback blocked';
      this.trackError.set(msg);
    });
  }

  private handleTrackEnded = () => {
    const album = this.album();
    if (!album || album.tracks.length === 0 || !this.musicEl) return;
    const next = (this.trackIndex() + 1) % album.tracks.length;
    this.trackIndex.set(next);
    this.trackError.set(null);
    this.trackLoading.set(true);
    this.musicEl.src = album.tracks[next].url;
    this.musicEl.volume = this.ambientVolume();
    this.musicEl.play().catch((err: unknown) => {
      this.trackLoading.set(false);
      const msg = err instanceof Error ? err.message : 'playback blocked';
      this.trackError.set(msg);
    });
    this.updateMediaSession();
  };

  skipNext() {
    const album = this.album();
    if (!album || !this.isAmbientPlaying() || this.mode() !== 'music') return;
    this.handleTrackEnded();
  }

  skipPrev() {
    const album = this.album();
    if (!album || album.tracks.length === 0 || !this.musicEl) return;
    if (!this.isAmbientPlaying() || this.mode() !== 'music') return;
    const prev = (this.trackIndex() - 1 + album.tracks.length) % album.tracks.length;
    this.trackIndex.set(prev);
    this.trackError.set(null);
    this.trackLoading.set(true);
    this.musicEl.src = album.tracks[prev].url;
    this.musicEl.volume = this.ambientVolume();
    this.musicEl.play().catch((err: unknown) => {
      this.trackLoading.set(false);
      const msg = err instanceof Error ? err.message : 'playback blocked';
      this.trackError.set(msg);
    });
    this.updateMediaSession();
  }

  private teardownNoise() {
    if (this.noiseEl) {
      this.noiseEl.pause();
      this.noiseEl.removeAttribute('src');
      this.noiseEl.load();
      this.noiseEl = null;
    }
    if (this.noiseUrl) {
      URL.revokeObjectURL(this.noiseUrl);
      this.noiseUrl = null;
    }
  }

  private teardownMusic() {
    if (this.musicEl) {
      this.musicEl.pause();
      this.musicEl.removeEventListener('ended', this.handleTrackEnded);
      this.musicEl.removeAttribute('src');
      this.musicEl.load();
      this.musicEl = null;
    }
    this.trackLoading.set(false);
  }

  // -- system integrations --------------------------------------------------

  private anyPlaying(): boolean {
    return this.isPlaying() || this.isAmbientPlaying();
  }

  private async acquireWakeLock() {
    if (typeof navigator === 'undefined' || !('wakeLock' in navigator)) return;
    if (this.wakeLock) return;
    try {
      const sentinel = await (
        navigator as Navigator & {
          wakeLock: { request: (type: 'screen') => Promise<WakeLockSentinel> };
        }
      ).wakeLock.request('screen');
      this.wakeLock = sentinel;
      sentinel.addEventListener('release', () => {
        this.wakeLock = null;
      });
    } catch {
      /* permission denied or unsupported */
    }
  }

  private releaseWakeLock() {
    this.wakeLock?.release().catch(() => {
      /* already released */
    });
    this.wakeLock = null;
  }

  private updateMediaSession() {
    if (typeof navigator === 'undefined' || !('mediaSession' in navigator)) return;
    const ms = navigator.mediaSession;
    const playing = this.anyPlaying();

    if (!playing) {
      ms.playbackState = 'paused';
      return;
    }

    let subtitle = '';
    if (this.isPlaying()) {
      subtitle = `${Math.round(this.leftFreq())} / ${Math.round(this.rightFreq())} Hz · ${this.beat().toFixed(1)} Hz beat`;
    } else {
      subtitle = 'ambient layer';
    }

    try {
      ms.metadata = new MediaMetadata({
        title: 'Binaural — Frequency Lab',
        artist: subtitle,
        album: this.sessionLabel(),
        artwork: [
          { src: 'icons/icon-192x192.png', sizes: '192x192', type: 'image/png' },
          { src: 'icons/icon-384x384.png', sizes: '384x384', type: 'image/png' },
          { src: 'icons/icon-512x512.png', sizes: '512x512', type: 'image/png' },
        ],
      });
    } catch {
      /* MediaMetadata may not exist on older browsers */
    }
    ms.playbackState = 'playing';

    const safeSet = (action: MediaSessionAction, handler: (() => void) | null) => {
      try {
        ms.setActionHandler(action, handler);
      } catch {
        /* unsupported action */
      }
    };
    safeSet('play', () => {
      if (!this.isPlaying()) this.start();
    });
    safeSet('pause', () => {
      if (this.isPlaying()) this.stop();
      if (this.isAmbientPlaying()) this.stopAmbient();
    });
    safeSet('stop', () => {
      if (this.isPlaying()) this.stop();
      if (this.isAmbientPlaying()) this.stopAmbient();
    });
    safeSet('nexttrack', this.mode() === 'music' ? () => this.skipNext() : null);
    safeSet('previoustrack', this.mode() === 'music' ? () => this.skipPrev() : null);
  }

  private sessionLabel(): string {
    const parts: string[] = [];
    if (this.isPlaying()) parts.push('binaural');
    if (this.isAmbientPlaying()) {
      if (this.mode() === 'noise') parts.push(`${this.noiseColor()} noise`);
      else if (this.mode() === 'music') parts.push(this.album()?.title ?? 'music');
    }
    return parts.join(' + ') || 'binaural session';
  }

  // -- WAV encoder ----------------------------------------------------------

  /**
   * Encode an AudioBuffer to a 16-bit PCM WAV blob. Supports 1 or 2 channels.
   * Output is interleaved stereo for channelCount=2 (which is what HTML audio
   * elements expect for native L/R playback). No external library required.
   */
  private audioBufferToWavBlob(buffer: AudioBuffer): Blob {
    const channels = Math.min(buffer.numberOfChannels, 2);
    const sampleRate = buffer.sampleRate;
    const length = buffer.length;
    const bytesPerSample = 2;
    const blockAlign = channels * bytesPerSample;
    const dataSize = length * blockAlign;
    const headerSize = 44;
    const fileBuffer = new ArrayBuffer(headerSize + dataSize);
    const view = new DataView(fileBuffer);

    let p = 0;
    const writeStr = (s: string) => {
      for (let i = 0; i < s.length; i++) view.setUint8(p++, s.charCodeAt(i));
    };
    const writeU32 = (n: number) => {
      view.setUint32(p, n, true);
      p += 4;
    };
    const writeU16 = (n: number) => {
      view.setUint16(p, n, true);
      p += 2;
    };

    writeStr('RIFF');
    writeU32(36 + dataSize);
    writeStr('WAVE');
    writeStr('fmt ');
    writeU32(16); // chunk size
    writeU16(1); // PCM
    writeU16(channels);
    writeU32(sampleRate);
    writeU32(sampleRate * blockAlign);
    writeU16(blockAlign);
    writeU16(16); // bits per sample
    writeStr('data');
    writeU32(dataSize);

    // Interleave channels: L0 R0 L1 R1 ... for stereo; sequential for mono.
    const channelData: Float32Array[] = [];
    for (let c = 0; c < channels; c++) channelData.push(buffer.getChannelData(c));

    for (let i = 0; i < length; i++) {
      for (let c = 0; c < channels; c++) {
        let sample = channelData[c][i];
        // Clamp to [-1, 1] and convert to signed 16-bit.
        sample = Math.max(-1, Math.min(1, sample));
        view.setInt16(p, sample < 0 ? sample * 0x8000 : sample * 0x7fff, true);
        p += 2;
      }
    }

    return new Blob([fileBuffer], { type: 'audio/wav' });
  }

  // -- utilities ------------------------------------------------------------

  private clampFreq(hz: number): number {
    if (!Number.isFinite(hz)) return 0;
    // Snap to 0.1 Hz so the 10-second render loop is sample-perfect at any
    // value the UI can produce. (10 s × 0.1 Hz = exactly 1 cycle.)
    return Math.max(20, Math.min(2000, Math.round(hz * 10) / 10));
  }

  private clamp01(v: number): number {
    return Math.max(0, Math.min(1, v));
  }
}
