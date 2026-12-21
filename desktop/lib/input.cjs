'use strict';
// SDL scancodes are USB positions. The guest uses PC/AT codes, including
// the 0x80 bit on extended keys. Adapted from the port's input.js/browser.js.
const { WIDTH, HEIGHT } = require('./guest.cjs');
const SHIFT = 0x200,
  CTRL = 0x400,
  ALT = 0x800;
const pc = new Uint8Array(256);
pc.set(
  [30, 48, 46, 32, 18, 33, 34, 35, 23, 36, 37, 38, 50, 49, 24, 25, 16, 19, 31, 20, 22, 47, 17, 45, 21, 44],
  4,
);
pc.set(
  [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 28, 1, 14, 15, 57, 12, 13, 26, 27, 43, 43, 39, 40, 41, 51, 52, 53, 58],
  30,
);
pc.set(
  [
    59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 87, 88, 183, 70, 0, 210, 199, 201, 211, 207, 209, 205, 203, 208,
    200,
  ],
  58,
);
pc.set([69, 181, 55, 74, 78, 156, 79, 80, 81, 75, 76, 77, 71, 72, 73, 82, 83, 86], 83);
pc.set([29, 42, 56, 0, 157, 54, 184, 0], 224);
const commandKey = {
  40: 13,
  41: 27,
  42: 8,
  43: 9,
  74: 292,
  75: 297,
  76: 127,
  77: 291,
  78: 298,
  79: 295,
  80: 293,
  81: 296,
  82: 294,
  88: 13,
};
function modifiers(mod) {
  return (
    (mod & 3 ? SHIFT : 0) |
    (mod & 0xc0 ? CTRL : 0) |
    (mod & 0x300 ? ALT : 0) |
    (mod & 0x2000 ? 0x1000 : 0) |
    (mod & 0x1000 ? 0x2000 : 0) |
    (mod & 0x8000 ? 0x4000 : 0)
  );
}
function input(os, display) {
  const held = new Map();
  let pending = null,
    buttons = 0,
    nextPair = 0,
    hover = null;
  const arrows = new Set([79, 80, 81, 82]);
  const reading = () => (os.inputWaiting() && !os.peerTyping()) || os.readerWaiting();
  function release() {
    for (const press of held.values()) {
      if (reading() && os.inputOwner() === press.owner) os.keyEvent(press.ch, press.scan, 0, 1);
    }
    held.clear();
    pending = null;
    buttons = 0;
    hover = null;
    os.releaseKeys();
    os.cancelPointer();
  }
  // Desktop autorepeat typically repeats only the last pressed key.
  // For two-axis steering in a running scene, repeat both physical scans.
  function pair() {
    if (!reading() || os.workerDelay() < 0 || !(os.drawingWait() || os.inputWaiting() === 3)) return null;
    const keys = [];
    for (const [code, press] of held) {
      if (
        arrows.has(code) &&
        !(press.flags & 0xe00) &&
        press.owner === os.inputOwner() &&
        os.inputHeld(press.scan & 127, 0)
      )
        keys.push(press);
    }
    return keys.some((k) => k.scan === 200 || k.scan === 208) &&
      keys.some((k) => k.scan === 203 || k.scan === 205)
      ? keys
      : null;
  }
  function repeatPair(now) {
    if (!held.size) return false;
    if (!os.inputWaiting() && !os.readerWaiting()) {
      held.clear();
      os.releaseKeys();
      return false;
    }
    if (held.size < 2 || now < nextPair) return false;
    const group = pair();
    if (!group || os.inputPending()) return false;
    const rate = os.keyboardRate();
    nextPair = now + (rate < 0 ? 1000 / 30 : ((8 + (rate & 7)) * (1 << ((rate >> 3) & 3)) * 1000) / 240);
    for (const press of group) {
      if (!reading() || os.inputOwner() !== press.owner) break;
      os.keyEvent(press.ch, press.scan, press.flags, 0);
    }
    return true;
  }
  function send(key, ch) {
    const { code, scan, flags, repeat } = key;
    const shift = !!(flags & SHIFT),
      ctrl = !!(flags & CTRL),
      alt = !!(flags & ALT);
    const f = code >= 58 && code <= 69 ? code - 57 : 0;
    const letter = code >= 4 && code <= 29 ? code + 61 : 0;
    if (
      ctrl &&
      alt &&
      !shift &&
      (letter === 78 || code === 43) &&
      os.inputWaiting() &&
      os.focusWaitingTerminal(0, 0, 1)
    ) {
      held.clear();
      return;
    }
    // Both an idle desktop and a waiting program can own a menu.
    if (!shift && !ctrl && !alt) {
      const base = scan & 127;
      if (base === 68 && repeat) return;
      if (os.menuKey([68, 1, 28, 75, 77, 72, 80].includes(base) ? base : 0)) return;
    }
    if (reading()) {
      if (!scan && ch < 0) return;
      if (repeat && held.has(code) && (os.inputPending() > 8 || (arrows.has(code) && pair()))) return;
      const owner = os.inputOwner();
      os.keyEvent(ch, scan, flags, 0);
      if (reading() && owner === os.inputOwner()) {
        if (code) {
          held.set(code, { scan, ch, owner, flags });
          if (!repeat && arrows.has(code)) nextPair = performance.now() + 33;
        } else os.keyEvent(ch, scan, flags, 1);
      } else if (!os.inputWaiting()) os.releaseKeys();
      return;
    }
    // The prompt consumes command IDs. Ed and active programs above
    // receive the physical down and up events with all modifier bits.
    if (repeat && (f || (ctrl && alt))) return;
    if (ctrl && alt) {
      if (letter === 66) os.key(329);
      else if (letter || code === 41 || code === 43) os.shortcut(letter || (code === 41 ? 84 : 78), +shift);
    } else if (ctrl && !os.peerTyping()) {
      if (f && f <= 10) os.key((shift ? 350 : 340) + f - 1);
      else if (code >= 30 && code <= 39) os.key((shift ? 370 : 360) + ((code - 29) % 10));
      else if (letter === 77) os.key(shift ? 332 : 330);
      else if (letter === 79) os.collapseDocument(+shift);
    } else if (!alt && !ctrl) {
      if (f) os.key((shift && { 1: 333, 6: 334, 7: 327 }[f]) || (f <= 10 ? 300 + f : 312 + f));
      else if (shift && code === 41) os.key(28);
      else if (shift && code === 43) os.key(331);
      else if (commandKey[code]) os.key(commandKey[code]);
      else if (ch >= 32 && ch <= 126) os.key(ch);
    }
  }
  function key(e, down) {
    const code = e.readInt32LE(16),
      sym = e.readInt32LE(20),
      mod = e.readUInt16LE(24);
    const flags = modifiers(mod),
      scan = pc[code] || 0,
      repeat = !!e[13];
    pending = null;
    if (!down) {
      const press = held.get(code);
      held.delete(code);
      if (press && reading() && press.owner === os.inputOwner())
        os.keyEvent(press.ch, press.scan, flags, 1);
      else if (press && !held.size) os.releaseKeys();
      return;
    }
    if (mod & 0xc00) return; // leave desktop shortcuts to the window manager
    if (flags & ALT && code === 40) {
      if (!repeat) display.toggle();
      return;
    }
    if (code >= 224 && os.inputWaiting() !== 3) return;
    const event = { code, scan, flags, repeat };
    // SDL_TEXTINPUT supplies the actual layout and shifted punctuation.
    // Pair it with its keydown so typing never reaches the guest twice.
    const printable = (sym >= 32 && sym < 127) || (code >= 84 && code <= 99 && code !== 88);
    if (printable && !(flags & (CTRL | ALT))) pending = event;
    else send(event, sym >= 32 && sym <= 126 ? sym : -1);
  }
  function text(e) {
    const end = e.indexOf(0, 12);
    const value = e.toString('utf8', 12, end < 0 ? 44 : Math.min(end, 44));
    for (const c of value) {
      const ch = c.charCodeAt(0);
      if (ch >= 32 && ch <= 126) send(pending || { code: 0, scan: 0, flags: 0 }, ch);
      pending = null;
    }
  }
  function point(x, y, action, right) {
    if (action === 1 && !right && os.inputWaiting() && os.focusWaitingTerminal(x, y, 0)) return;
    if (action === 1 && right && !os.inputWaiting() && !os.drawingWait()) {
      os.terminalFileMenu(x, y);
      return;
    }
    if (!right && !(action === 2 && buttons & 4) && os.menuPointer(x, y, action)) return;
    if (os.inputWaiting() >= 2 || os.drawingWait()) {
      os.pointerEvent(x, y, [6, 5, 4, 7][action] + (right && action !== 2 ? 4 : 0));
    } else if (!right || (action === 1 && os.macroEditor())) {
      os.mouse(x, y, right ? 4 : action);
    }
  }
  // A polling program can sample a complete click between timer wakes.
  // Keep the click coordinates intact until that poll, then apply any hover.
  function afterWake() {
    // WinMgr.Refresh can span several 1 ms scheduler wakes at 30 Hz.
    if (!hover || performance.now() < hover.until) return;
    const saved = hover;
    hover = null;
    if (saved?.point && saved.owner === os.inputOwner() && os.inputWaiting() === 3)
      point(...saved.point, 2, false);
  }
  function mouse(e, type) {
    if (type === 0x403) {
      const amount = e.readInt32LE(20) * (e.readUInt32LE(24) === 1 ? -1 : 1);
      if (amount) os.wheel(5 * Math.max(-10, Math.min(10, amount)));
      return;
    }
    const [x, y] = display.point(e.readInt32LE(20), e.readInt32LE(24));
    const outside = x < 0 || y < 0 || x >= WIDTH || y >= HEIGHT;
    if (outside && !buttons) {
      os.menuPointer(0, 0, -1);
      display.showCursor(true);
      return;
    }
    if (type === 0x400) {
      if (!buttons && hover && os.inputWaiting() === 3 && hover.owner === os.inputOwner()) {
        hover.point = [x, y];
        return;
      }
      if (buttons || os.inputWaiting() >= 2 || os.drawingWait()) point(x, y, 2, false);
      else if (!os.menuPointer(x, y, 2) && !os.inputWaiting()) os.motion(x, y);
      return;
    }
    const button = e[16];
    if (button !== 1 && button !== 3) return;
    const bit = button === 3 ? 4 : 1;
    if (type === 0x401) {
      hover = null;
      buttons |= bit;
      point(x, y, 1, button === 3);
    } else if (buttons & bit) {
      buttons &= ~bit;
      point(x, y, 0, button === 3);
      if (e[18] === 2) point(x, y, 3, button === 3);
      if (!buttons && os.inputWaiting() === 3)
        hover = { owner: os.inputOwner(), until: performance.now() + 40 };
    }
  }
  function handle(e) {
    const type = e.readUInt32LE(0);
    if (type === 0x300 || type === 0x301) key(e, type === 0x300);
    else if (type === 0x303) text(e);
    else if (type >= 0x400 && type <= 0x403) mouse(e, type);
    else return false;
    return true;
  }
  return { handle, release, repeatPair, afterWake };
}
module.exports = { input };
