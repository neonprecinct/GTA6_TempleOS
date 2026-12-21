const assert = require('node:assert/strict');
const path = require('path');
const root=__dirname;
process.env.SDL_VIDEODRIVER='dummy';
process.env.SDL_AUDIODRIVER='dummy';
const { start, parse } = require(root+'/templebox.cjs');
const { s } = require(root+'/lib/sdl.cjs');
function push(kind, fill) {
  const e = Buffer.alloc(64);
  e.writeUInt32LE(kind);
  fill(e);
  assert.equal(s.PushEvent(e), 1);
}
function key(code, sym = 0, text = '') {
  const event = (e) => { e.writeInt32LE(code, 16);e.writeInt32LE(sym, 20); };
  push(0x300, event);
  if (text) push(0x303,(e)=>e.write(text, 12, 'ascii'));
  push(0x301, event);
}
const app=start({...parse(['--run',path.join(root,'..','docs','AutoExec.HC'),'--scale','1']), manual:true});
const { guest:g,step,display }=app;
const { os,rgba }=g;
const sleep=(ms)=>new Promise(r=>setTimeout(r,ms))
const hotwire=()=>key(44,32,' ');
const pixel=(x,y)=>rgba[640*y+x]
const until=async(fn,to=14000)=>{
 let end=performance.now()+to;
 do {step();if(fn())return;await sleep(6);}while(performance.now()<end);
 throw Error('Timeout '+String(fn));
}
;(async()=>{
try {
 await until(()=>os.drawingWait()===1&&os.soundHz()>0&&display.audio.id>0);
 assert.deepEqual(display.present(rgba,true),Buffer.from(rgba.buffer));
 console.log('PASS',process.version,'TempleOS, SDL readback, PC speaker and title');
 key(16,109,'m');await until(()=>os.soundHz()===0);key(16,109,'m');await until(()=>os.soundHz()>0);
 hotwire();await until(()=>pixel(147,14)===0xff555555);
 key(19,112,'p');await until(()=>pixel(110,133)===0xffffff55&&os.soundHz()===0);
 key(19,112,'p');await until(()=>pixel(110,133)!==0xffffff55);
 for(let j=0;j<6;j++){
    await until(()=>pixel(147+15*j,14)===0xff55ffff,4500);
    if(!j)key(79);
    if(j===2)key(80);
    if(j===3)key(4,97,'a');
    if(j===4)key(7,100,'d');
    if(j===5)key(79);
 }
 await until(()=>pixel(147,14)===0xff555555,3000)
 await until(()=>pixel(147,14)===0xff55ffff,3000)
 assert.equal(pixel(555,12),0xff555555);
 console.log('PASS pause, arrows, A/D, seven floppies, no strikes, still running');
 key(23,116,'t');await until(()=>pixel(147,14)!==0xff55ffff);
 hotwire();await until(()=>pixel(147,14)===0xff555555);key(79)
 await until(()=>pixel(555,12)===0xff5555ff,4500);key(80);
 await until(()=>pixel(581,12)===0xff5555ff,4500);key(79);
 await until(()=>pixel(147,14)===0xff55ffff,4500);key(80);
 await until(()=>pixel(162,14)===0xff55ffff,4500);
 await until(()=>pixel(110,133)===0xff5555ff,4500);
 assert.equal(pixel(607,12),0xff5555ff);
 hotwire();await until(()=>pixel(607,12)===0xff555555);
 key(41,27);await until(()=>os.inputWaiting()===0);
 assert.equal(os.soundHz(),0);assert.equal(g.command("7*6;"),42n);
 console.log('PASS title, three strikes incl. two chore calls, retry and Esc to prompt');
 // Exercise the actual desktop after the game releases its input queue.
 os.terminalMenu();
 key(67);step();
 const menu=os.terminalMenu();
 assert(menu);
 assert.equal(Buffer.from(os.memory.buffer,menu+1,4).toString('ascii'),'File');
 key(41);step();assert.equal(os.terminalMenu(),0);
 const mouse=(kind,x,y)=>push(kind,e=>{e[16]=1;e[18]=1;e.writeInt32LE(x,20);e.writeInt32LE(y,24);});
 mouse(0x400,405,3);step();assert(os.terminalMenu());
 mouse(0x401,405,3);mouse(0x400,405,44);mouse(0x402,405,44);step();
 assert.equal(os.inputWaiting(),2);
 key(41);step();assert.equal(os.inputWaiting(),0);
 assert.equal(g.command('1+2;'),3n);
 console.log('PASS desktop F10, top edge, drag to FileMgr, Esc and HolyC prompt');
}finally{app.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
