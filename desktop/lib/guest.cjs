'use strict';
// Node adapter for the TempleOS V5.03 Wasm port. The same kernel owns
// the HolyC compiler, scheduler, drawing callbacks, keyboard and RedSea disk.
const fs = require('node:fs');
const path = require('node:path');
const { gunzipSync } = require('node:zlib');
const WIDTH = 640,
  HEIGHT = 480;
let kernel;

function boot(clock = () => performance.now()) {
  kernel ??= new WebAssembly.Module(gunzipSync(fs.readFileSync(path.join(__dirname, '..', '..', 'docs', 'runtime.wasm.gz'))));
  let os,
    current,
    depth = 0,
    result;
  const workers = new Map();

  // A suspended program can call another compiled module after a wakeup.
  // Never replace its continuation with that of a nested call or worker.
  function resume() {
    depth++;
    try {
      return (result = current(0n, 0n, 0n, 0n, 0n, 0n, 0n));
    } catch (error) {
      os.failed();
      console.error('HolyC task stopped.', error.stack);
      return 0n;
    } finally {
      depth--;
    }
  }
  function execute(ptr, length) {
    const parent = current,
      slot = os.workerModule(ptr);
    const cached = slot > 0 && workers.get(slot);
    try {
      if (cached && cached.id === os.workerIdentity()) current = cached.entry;
      else {
        const code = new WebAssembly.Module(new Uint8Array(os.memory.buffer, ptr, length));
        current = new WebAssembly.Instance(code, { h: { svc: os.svc } }).exports.f;
        if (slot > 0) workers.set(slot, { id: os.workerIdentity(), entry: current });
      }
      return resume();
    } catch (error) {
      os.failed();
      console.error('HolyC module failed.', error.message);
      return 0n;
    } finally {
      if (depth || slot) current = parent;
    }
  }
  const browser = {
    execute,
    resume,
    clock,
    sin: Math.sin,
    cos: Math.cos,
    date: () => (BigInt(Date.now()) << 32n) / 86400000n + (719527n << 32n),
  };
  os = new WebAssembly.Instance(kernel, { browser, math: Math }).exports;
  const mem = new Uint8Array(os.memory.buffer);
  const palette = new Uint32Array(mem.buffer, os.canvasPalette(), 16);
  const bounds = new Int32Array(mem.buffer, os.changedBounds(), 4);
  const [volume] = WebAssembly.Module.customSections(kernel, 'temple.volume.gz');
  if (!volume) throw Error('Missing embedded RedSea disk. Use TempleBox runtime.wasm.');
  const disk = gunzipSync(Buffer.from(volume));
  if (disk.length !== os.volumeBytes()) throw Error('Kernel and disk sizes do not match.');
  mem.set(disk, os.mount());
  os.resize(WIDTH, HEIGHT);
  os.key(110); // Live CD
  os.key(110); // skip the tour
  os.key(324); // maximize the initial terminal
  os.key(323); // F11 restores the completion pane

  function command(line) {
    if (os.inputWaiting() || os.readerWaiting() || os.running()) throw Error('Guest is busy.');
    if (line.length > 500 || /[^ -~]/.test(line)) throw Error('Expected one ASCII prompt line.');
    result = undefined;
    for (const ch of line) os.key(ch.charCodeAt(0));
    os.key(13);
    return result;
  }
  // Stage the entire source via a guest allocation rather than typing source
  // through the command line. No host pathname is interpolated into HolyC.
  function install(source, name = 'Local.HC') {
    if (!/^[A-Za-z][A-Za-z0-9_]{0,20}\.HC$/.test(name)) throw Error('Invalid guest filename.');
    if (!source.length || source.length > 1048576 || source.includes(0))
      throw Error('Expected a nonempty HolyC text file, up to 1 MiB.');
    const p = Number(command('CAlloc(' + (source.length + 1) + ');'));
    if (!Number.isSafeInteger(p) || p <= 0 || p + source.length >= mem.length)
      throw Error('Guest allocation failed.');
    try {
      mem.set(source, p);
      const written = command('FileWrite("' + name + '",' + p + ',' + source.length + ');');
      if (!(written > 0n)) throw Error('Could not create ' + name + ' on the live disk.');
    } finally {
      command('Free(' + p + ');');
    }
  }
  const rgba = new Uint32Array(WIDTH * HEIGHT);
  function paint(dt) {
    const base = os.paint(dt);
    const [left, top, right, bottom] = bounds;
    if (right <= left || bottom <= top) return false;
    for (let y = top; y < bottom; y++) {
      const end = y * WIDTH + right;
      for (let i = y * WIDTH + left; i < end; i++) rgba[i] = palette[mem[base + i]];
    }
    return true;
  }
  function service(afterWake) {
    let awake = false;
    if (os.workerDelay() === 0) {
      os.wakeWorkers();
      awake = true;
    }
    if (os.wakeDelay() === 0) {
      os.wakeTask();
      afterWake?.();
      awake = true;
    }
    return awake;
  }
  return { os, rgba, command, install, service, paint };
}

module.exports = { boot, WIDTH, HEIGHT };
