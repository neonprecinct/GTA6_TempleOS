'use strict';
// SDL2 ABI. All SDL buffers belong to the Node host, never to HolyC.
const { WIDTH, HEIGHT } = require('./guest.cjs');
const path = require('node:path');
if (require('node:os').endianness() !== 'LE') throw Error('TempleBox requires a little-endian host.');
let koffi, lib;
try {
  koffi = require('koffi');
} catch (error) {
  throw Error(
    'Koffi is missing for this platform. Run npm ci --ignore-scripts in TempleBox. ' + error.message,
  );
}
// Look for a packaged SDL2 in the application folder first. An explicit
// absolute path is useful when testing a platform-specific distribution.
const local = (name) => path.join(__dirname, '..', name);
const libraries = {
  linux: [local('libSDL2-2.0.so.0'), 'libSDL2-2.0.so.0', 'libSDL2.so'],
  win32: [local('SDL2.dll')],
  darwin: [
    local('libSDL2-2.0.0.dylib'),
    local('SDL2.framework/SDL2'),
    '/opt/homebrew/opt/sdl2/lib/libSDL2.dylib',
    '/usr/local/opt/sdl2/lib/libSDL2.dylib',
    '/Library/Frameworks/SDL2.framework/SDL2',
    'libSDL2.dylib',
  ],
  freebsd: ['libSDL2-2.0.so.0', 'libSDL2.so'],
};
const override = process.env.TEMPLEBOX_SDL2;
if (override && !path.isAbsolute(override)) throw Error('TEMPLEBOX_SDL2 must be an absolute path.');
const candidates = override ? [override] : libraries[process.platform] || [];
let failure = '';
for (const file of candidates) {
  try {
    lib = koffi.load(file);
    break;
  } catch (error) {
    failure = error.message;
  }
}
if (!lib) {
  const hint =
    process.platform === 'linux'
      ? 'On Fedora run sudo dnf install sdl2-compat.'
      : process.platform === 'win32'
        ? 'Place SDL2.dll next to templebox.cjs.'
        : process.platform === 'darwin'
          ? 'Install SDL2 with brew install sdl2.'
          : 'See README.md.';
  throw Error('Could not load SDL2. ' + hint + ' ' + failure);
}
const s = {};
const api = {
  SetMainReady: 'void()',
  Init: 'int(uint32_t)',
  InitSubSystem: 'int(uint32_t)',
  Quit: 'void()',
  GetError: 'str()',
  GetCurrentVideoDriver: 'str()',
  GetCurrentAudioDriver: 'str()',
  GetDisplayUsableBounds: 'int(int, void *)',
  SetHint: 'int(str, str)',
  CreateWindow: 'void *(str, int, int, int, int, uint32_t)',
  DestroyWindow: 'void(void *)',
  SetWindowMinimumSize: 'void(void *, int, int)',
  SetWindowFullscreen: 'int(void *, uint32_t)',
  GetWindowSize: 'void(void *, void *, void *)',
  GetWindowFlags: 'uint32_t(void *)',
  ShowCursor: 'int(int)',
  SetWindowIcon: 'void(void *, void *)',
  CreateRGBSurfaceWithFormatFrom: 'void *(void *, int, int, int, int, uint32_t)',
  FreeSurface: 'void(void *)',
  CreateRenderer: 'void *(void *, int, uint32_t)',
  DestroyRenderer: 'void(void *)',
  GetRendererOutputSize: 'int(void *, void *, void *)',
  CreateTexture: 'void *(void *, uint32_t, int, int, int)',
  DestroyTexture: 'void(void *)',
  UpdateTexture: 'int(void *, void *, const void *, int)',
  RenderClear: 'int(void *)',
  RenderCopy: 'int(void *, void *, void *, void *)',
  RenderPresent: 'void(void *)',
  RenderReadPixels: 'int(void *, void *, uint32_t, void *, int)',
  PollEvent: 'int(void *)',
  PushEvent: 'int(void *)',
  StartTextInput: 'void()',
  StopTextInput: 'void()',
  OpenAudioDevice: 'uint32_t(str, int, void *, void *, int)',
  CloseAudioDevice: 'void(uint32_t)',
  PauseAudioDevice: 'void(uint32_t, int)',
  ClearQueuedAudio: 'void(uint32_t)',
  GetQueuedAudioSize: 'uint32_t(uint32_t)',
  QueueAudio: 'int(uint32_t, const void *, uint32_t)',
};
for (const [name, signature] of Object.entries(api))
  s[name] = lib.func(signature.replace('(', ' SDL_' + name + '('));
function check(rc) {
  if (rc === null || rc < 0) throw Error(s.GetError() || 'SDL2 error');
  return rc;
}
const FORMAT = 0x16762004; // SDL_PIXELFORMAT_ABGR8888, matching canvasPalette on little-endian systems
const CENTER = 0x2fff0000;
function icon(win) {
  // Pixel-art isometric box. SDL copies the pixels when setting the icon.
  const pixels = new Uint32Array(32 * 32);
  for (let y = 0; y < 32; y++)
    for (let x = 0; x < 32; x++) {
      const dx = Math.abs(x - 15.5),
        dy = dx * 0.5;
      if (dx > 14 || y < 1 + dy || y > 30 - dy) continue;
      const edge = y < 3 + dy || y > 28 - dy || dx > 12 || Math.abs(y + dy - 15) < 1 || (dx < 1 && y > 14);
      pixels[y * 32 + x] = edge ? 0xff552200 : y + dy < 15 ? 0xff55ffff : x < 16 ? 0xffffff55 : 0xffff5555;
    }
  const surface = s.CreateRGBSurfaceWithFormatFrom(pixels, 32, 32, 32, 128, FORMAT);
  if (surface) {
    s.SetWindowIcon(win, surface);
    s.FreeSurface(surface);
  }
}
function open({ scale, fullscreen = false, muted = false } = {}) {
  let win,
    renderer,
    texture,
    closed = false,
    cursor = true;
  const audio = new Speaker(muted);
  const view = new Int32Array(4),
    size = new Int32Array(4);
  const w = size.subarray(0, 1),
    h = size.subarray(1, 2),
    ow = size.subarray(2, 3),
    oh = size.subarray(3, 4);
  function close() {
    if (closed) return;
    closed = true;
    audio.close();
    s.StopTextInput();
    if (texture) s.DestroyTexture(texture);
    if (renderer) s.DestroyRenderer(renderer);
    if (win) s.DestroyWindow(win);
    s.Quit();
  }
  function layout() {
    s.GetWindowSize(win, w, h);
    check(s.GetRendererOutputSize(renderer, ow, oh));
    const factor = Math.min(ow[0] / WIDTH, oh[0] / HEIGHT);
    view[2] = Math.round(WIDTH * factor);
    view[3] = Math.round(HEIGHT * factor);
    view[0] = (ow[0] - view[2]) >> 1;
    view[1] = (oh[0] - view[3]) >> 1;
  }
  function point(x, y) {
    // Input uses window units, rendering uses pixels on high-DPI monitors.
    const px = Math.floor((((x * ow[0]) / w[0] - view[0]) * WIDTH) / view[2]);
    const py = Math.floor((((y * oh[0]) / h[0] - view[1]) * HEIGHT) / view[3]);
    return [px, py];
  }
  function toggle() {
    check(s.SetWindowFullscreen(win, s.GetWindowFlags(win) & 1 ? 0 : 0x1001));
    layout();
  }
  function showCursor(visible) {
    if (visible !== cursor) {
      s.ShowCursor(+visible);
      cursor = visible;
    }
  }
  function present(frame, capture = false) {
    if (frame) {
      if (!(frame instanceof Uint32Array) || frame.length !== WIDTH * HEIGHT)
        throw Error('Invalid framebuffer');
      check(s.UpdateTexture(texture, null, frame, WIDTH * 4));
    }
    check(s.RenderClear(renderer));
    check(s.RenderCopy(renderer, texture, null, view));
    let pixels;
    if (capture) {
      pixels = Buffer.alloc(view[2] * view[3] * 4);
      check(s.RenderReadPixels(renderer, view, FORMAT, pixels, view[2] * 4));
    }
    s.RenderPresent(renderer);
    return pixels;
  }
  function resetTexture() {
    if (texture) s.DestroyTexture(texture);
    texture = null;
    texture = check(s.CreateTexture(renderer, FORMAT, 1, WIDTH, HEIGHT));
  }
  try {
    s.SetMainReady();
    process.env.SDL_VIDEO_X11_WMCLASS ??= 'TempleBox';
    s.SetHint('SDL_APP_NAME', 'TempleBox');
    s.SetHint('SDL_RENDER_SCALE_QUALITY', '0');
    s.SetHint('SDL_VIDEO_X11_NET_WM_BYPASS_COMPOSITOR', '0');
    check(s.Init(0x20)); // video and events
    const desktop = new Int32Array(4);
    s.GetDisplayUsableBounds(0, desktop);
    scale ??= desktop[2] >= 1300 && desktop[3] >= 1010 ? 2 : 1;
    win = check(
      s.CreateWindow(
        'TempleBox | TempleOS 5.03',
        CENTER,
        CENTER,
        WIDTH * scale,
        HEIGHT * scale,
        0x04 | 0x20 | 0x2000,
      ),
    ); // shown, resizable, allow high DPI
    s.SetWindowMinimumSize(win, WIDTH, HEIGHT);
    icon(win);
    renderer = check(s.CreateRenderer(win, -1, 0) || s.CreateRenderer(win, -1, 1));
    resetTexture();
    if (fullscreen) toggle();
    else layout();
    s.StartTextInput();
    return {
      audio,
      point,
      toggle,
      present,
      layout,
      resetTexture,
      showCursor,
      close,
      driver: s.GetCurrentVideoDriver(),
    };
  } catch (error) {
    close();
    throw error;
  }
}

// SDL owns the audio thread. Generate a small queue on the Node thread,
// keeping phase continuous and smoothing the speaker's attack and release.
class Speaker {
  constructor(muted) {
    this.muted = muted;
    this.id = 0;
    this.phase = 0;
    this.gain = 0;
    this.freq = 0;
    this.pcm = new Int16Array(384);
  }
  start() {
    check(s.InitSubSystem(0x10));
    const spec = Buffer.alloc(32); // SDL_AudioSpec, a null callback selects queue mode
    spec.writeInt32LE(48000, 0);
    spec.writeUInt16LE(0x8010, 4); // AUDIO_S16LSB
    spec[6] = 1;
    spec.writeUInt16LE(512, 8);
    this.id = s.OpenAudioDevice(null, 0, spec, null, 0);
    if (!this.id) throw Error(s.GetError());
  }
  pump(hz) {
    if (this.muted) return;
    if (!Number.isFinite(hz) || hz <= 0) hz = 0;
    if (!hz && this.gain === 0) return;
    try {
      const fresh = !this.id;
      if (fresh) this.start();
      if (hz) this.freq = Math.min(hz, 22000);
      const target = hz ? 1200 : 0;
      const step = this.freq / 48000;
      for (let queued = s.GetQueuedAudioSize(this.id); queued < 2304; queued += this.pcm.byteLength) {
        for (let i = 0; i < this.pcm.length; i++) {
          this.gain += (target - this.gain) * 0.015;
          this.pcm[i] = this.phase < 0.5 ? this.gain : -this.gain;
          this.phase += step;
          if (this.phase >= 1) this.phase--;
        }
        check(s.QueueAudio(this.id, this.pcm, this.pcm.byteLength));
        if (!hz && this.gain < 0.1) {
          this.gain = 0;
          break;
        }
      }
      if (fresh) s.PauseAudioDevice(this.id, 0);
    } catch (error) {
      console.warn('Continuing without audio.', error.message);
      this.close();
      this.muted = true;
    }
  }
  silence() {
    if (this.id) s.ClearQueuedAudio(this.id);
    this.gain = 0;
  }
  close() {
    if (this.id) s.CloseAudioDevice(this.id);
    this.id = 0;
  }
}
module.exports = { s, open };
