#!/usr/bin/env node
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { boot } = require('./lib/guest.cjs');
const { input } = require('./lib/input.cjs');

const help = [
  'TempleBox 0.1  |  TempleOS V5.03 on Node.js and SDL2',
  'node templebox.cjs [--demo | --run file.HC] [--scale 1|2|3] [--fullscreen] [--mute]',
  'Alt+Enter toggles fullscreen. Esc goes to TempleOS. Ctrl+Alt+C breaks a waiting task.',
  'Live CD session. Disk changes disappear when you close the window.',
].join('\n');
function parse(args) {
  const opts = {};
  for (let i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--help':
      case '-h':
        return { help: true };
      case '--demo':
        opts.demo = true;
        break;
      case '--run':
        opts.file = args[++i];
        if (!opts.file || !/\.hc$/i.test(opts.file)) throw Error('Pass a .HC file after --run.');
        break;
      case '--scale':
        opts.scale = Number(args[++i]);
        if (![1, 2, 3].includes(opts.scale)) throw Error('Choose a scale of 1, 2 or 3.');
        break;
      case '--fullscreen':
        opts.fullscreen = true;
        break;
      case '--mute':
        opts.muted = true;
        break;
      default:
        throw Error('Unknown option ' + args[i] + '\n' + help);
    }
  }
  if (opts.file && opts.demo) throw Error('Choose either --run or --demo.');
  return opts;
}

function start(opts = {}) {
  const { open, s } = require('./lib/sdl.cjs');
  const source = opts.file || path.join(__dirname, 'examples', 'TempleBox.HC');
  const stat = fs.statSync(source);
  if (!stat.isFile() || stat.size > 1048576) throw Error('Expected a regular file up to 1 MiB.');
  const file = fs.readFileSync(source);
  const display = open(opts);
  let timer,
    closed = false,
    pausedAt = null,
    pausedTotal = 0;
  const clock = () => (pausedAt ?? performance.now()) - pausedTotal;
  function close() {
    if (closed) return;
    closed = true;
    clearTimeout(timer);
    process.off('SIGINT', close);
    process.off('SIGTERM', close);
    display.close();
  }
  try {
    if (display.driver === 'offscreen' && !opts.manual)
      throw Error('Open TempleBox from a graphical desktop with Wayland or X11.');
    const guest = boot(clock),
      { os } = guest;
    const controls = input(os, display);
    const name = opts.file ? 'Local.HC' : 'TempleBox.HC';
    guest.install(file, name);
    if (opts.file || opts.demo) {
      guest.command('Clear;');
      guest.command('#include "' + name + '";');
    } else {
      guest.command(
        'Clear;"\\n  $$BG,BLUE$$$$FG,WHITE$$  TempleBox  $$BG$$$$FG$$   TempleOS V5.03   /   Live CD\\n\\n";' +
          '"  F1 help    F7 word    Shift+F7 passage    Alt+Enter fullscreen\\n";' +
          '"  Run the graphics demo with $$FG,GREEN$$#include \\"TempleBox.HC\\";$$FG$$\\n\\n";',
      );
    }
    const event = Buffer.alloc(64);
    let last = clock(),
      previousBlink = -1,
      dirty = true,
      expose = true;
    let sampleTime = last,
      frames = 0,
      first = true;
    function step() {
      // Bound each batch so continuous pointer activity cannot starve timers.
      for (let n = 0; n < 128 && s.PollEvent(event); n++) {
        const type = event.readUInt32LE(0);
        if (type === 0x100 || (type === 0x200 && event[12] === 14)) return close();
        if (type === 0x200) {
          const kind = event[12];
          if (kind === 13) controls.release(); // keyboard focus lost
          if (kind === 11) {
            os.menuPointer(0, 0, -1);
            display.showCursor(true);
          }
          if ((kind === 7 || kind === 2) && pausedAt === null) {
            pausedAt = performance.now();
            controls.release();
            display.audio.silence();
          }
          if ([1, 8, 9, 12].includes(kind) && pausedAt !== null) {
            pausedTotal += performance.now() - pausedAt;
            pausedAt = null;
          }
          if ([1, 3, 5, 6, 8, 9, 12, 18].includes(kind)) {
            display.layout();
            expose = true;
          }
          dirty = true;
        } else if (type === 0x2000 || type === 0x2001) {
          display.resetTexture();
          os.invalidate();
          dirty = true;
        } else if (pausedAt === null && controls.handle(event)) dirty = true;
      }
      if (pausedAt !== null) return 40;
      if (guest.service(controls.afterWake)) dirty = true;
      if (controls.repeatPair(performance.now())) dirty = true;
      display.audio.pump(os.soundHz());
      const now = clock(),
        delta = Math.floor(now - last);
      if (first || now - sampleTime >= 1000) {
        const d = new Date();
        const fps = first ? 60 : Math.max(1, Math.round((frames * 1000) / (now - sampleTime)));
        os.stats(
          d.getMonth() + 1,
          d.getDate(),
          d.getDay(),
          d.getHours() * 60 + d.getMinutes(),
          d.getSeconds(),
          fps,
        );
        first = false;
        sampleTime = now;
        frames = 0;
        dirty = true;
      }
      const moving = os.running() || os.drawingWait() || os.drawingMessages();
      const blink = Math.floor(now / 200);
      if (
        dirty ||
        (moving && delta >= 16) ||
        blink !== previousBlink ||
        os.wallpaperDue() ||
        os.personalDue()
      ) {
        frames++;
        const changed = guest.paint(Math.max(0, Math.min(40, delta)));
        if (changed || expose) display.present(guest.rgba);
        display.showCursor(!os.localCursor());
        previousBlink = blink;
        dirty = expose = false;
        last = now;
      }
      let delay = moving || display.audio.gain > 0 ? 4 : 10;
      for (const wait of [os.wakeDelay(), os.workerDelay()])
        if (wait >= 0) delay = Math.min(delay, Math.max(1, Math.ceil(wait)));
      return delay;
    }
    function tick() {
      try {
        const delay = step();
        if (!closed) timer = setTimeout(tick, delay);
      } catch (error) {
        close();
        console.error('TempleBox stopped.', error);
        process.exitCode = 1;
      }
    }
    process.once('SIGINT', close);
    process.once('SIGTERM', close);
    if (opts.manual) return { step, display, guest, close };
    console.log(
      'TempleBox  |  SDL2 ' +
        display.driver +
        '  |  Alt+Enter fullscreen  |  Live CD, changes are temporary',
    );
    tick();
  } catch (error) {
    close();
    throw error;
  }
}
if (require.main === module) {
  try {
    const opts = parse(process.argv.slice(2));
    if (opts.help) console.log(help);
    else start(opts);
  } catch (error) {
    console.error('TempleBox could not start.', error.message);
    process.exitCode = 1;
  }
}
module.exports = { start, parse };
