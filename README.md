# Grand Theft AUTOEXEC VI · Chore Chase

**[Play on GitHub Pages](https://neonprecinct.github.io/GTA6_TempleOS/)** · [HolyC source](docs/AutoExec.HC)

Hotwire the car and see how far you can get down Floppy Beach before somebody hands you a broom. Dodge police cars, roadworks, tire piles, washing machines and three girlfriends with a growing list of chores.

[![A left bend at sunset. Lola wants the dog walked, a patrol car blocks the middle lane and a floppy marks the clear lane.](images/gameplay.png)](https://neonprecinct.github.io/GTA6_TempleOS/)

The car follows the road. Tap once per lane change, or twice to cross both lanes. The floppy always marks a clear lane. The first seven rows introduce the obstacles. After that, the layout changes with each run and the car speeds up.

| Action | Keyboard | Touch |
| --- | --- | --- |
| Start or retry | Space | Start / Retry |
| Change lanes | ← / → or A / D | ◀ / ▶ |
| Pause or resume | P | Pause |
| Toggle the radio | M | Sound |
| Return to title | T | Title |

Each metre earns one point. Each disk adds 100. Six in a row clear one strike, or earn a 600-point bonus if you have no strikes. Missing a disk resets the streak. Three strikes end the run. Your best score lasts until you close the game or reload the page.

## How it runs

TempleOS compiles [AutoExec.HC](docs/AutoExec.HC) when the game starts. HolyC draws the car, road and skyline, generates obstacles, checks collisions, scores each run and plays the soundtrack. The [browser host](docs/index.html) loads TempleOS through WebAssembly, sends input and presents its 640 × 480 screen and speaker output.

## Run locally

From the repository root, start a static server and open [localhost:8000](http://localhost:8000/).

```sh
python3 -m http.server 8000 --bind 127.0.0.1 --directory docs
```

The browser loads the game and compressed runtime from the same directory over HTTP. You can edit the HolyC file and refresh to play your changes.

## Linux desktop

TempleBox uses Node.js 22 or later and SDL2. Recent Fedora releases provide the SDL2 library in `sdl2-compat`.

```sh
cd desktop
npm ci
node play.cjs
```

Use Alt+Enter for fullscreen or start with `node play.cjs --scale 2`. Esc returns to the temporary TempleOS prompt. Move to the top edge or press **F10** to open the pull-down menus. Use the arrows and Enter to choose a command. Esc dismisses the menu. Run `npm test` in the desktop directory for a headless test of the actual game, including steering, disk collection, strikes and retry.

## GitHub Pages

In **Settings → Pages**, select **Deploy from a branch**, choose **main** and **/docs**, then save. The site uses relative paths and requires no build step. Only the files in `docs/` are served.

## Credits and runtime

Terry A. Davis created TempleOS and HolyC. The car shading follows the surface-normal and dithering techniques in `T:/Demo/Graphics/Shading.HC`. This independent arcade parody uses original artwork and music.

The kernel and disk come from [neonprecinct/TemplsOSWASM at ad3f628](https://github.com/neonprecinct/TemplsOSWASM/tree/ad3f628023238c89a78e74b6781861a539979571). To rebuild the included runtime from that revision, run `node tools/build-runtime.cjs /path/to/TemplsOSWASM`. The script adds the compressed disk to the kernel as a Wasm custom section. Both versions of the game load the same runtime and HolyC file.

The optional desktop host uses [Koffi](https://koffi.dev/) and [SDL2](https://www.libsdl.org/).
