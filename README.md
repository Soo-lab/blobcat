# BlobCat

A small blob-cat that lives on top of your Dock. A native AppKit app with no
third-party dependencies and no web views. The only network use is the optional
weather, described below. It asks for no
Accessibility or Screen Recording permission.

Requires macOS 13 or later and the Command Line Tools (`xcode-select --install`).
Xcode is not needed.

On holidays and weekends the pet dresses up (**Holiday Outfits** turns it off, **Try Outfit**
previews one). Diwali dates are listed up to 2030. Wiggle the mouse over the pet to make it
purr; keep going and it gets dizzy.

**Weather** shows on a small card beside the first pet, apart from any holiday outfit. It is off until you choose **Weather > Set City**. The city name is sent to
[open-meteo.com](https://open-meteo.com) once, then coordinates rounded to about a kilometre
every 30 minutes. **Turn Off Weather** forgets the city.

**Claude Code** hooks can call `pet claude start|waiting|done`, so the pet shows when Claude
is working, needs you or has finished. Add them to `~/.claude/settings.json` under `hooks`:
`UserPromptSubmit`, `PermissionRequest` and `Stop`, each running for example
`pet claude done >/dev/null 2>&1 || true`.

## Build and run

```sh
./build.sh
open BlobCat.app
```

There is no Dock icon. Look for the 🐱 in the menu bar. After rebuilding, quit the
running pet and open it again.

## Playing with it

| You do | The pet does |
| --- | --- |
| Click it | Is happy |
| Drag and drop it | Dangles, falls and lands |
| Leave the keyboard and mouse alone for 5 minutes | Falls asleep (a click also wakes it) |
| Work for 50 minutes without a 5 minute break | Suggests a break, then again every 15 minutes |
| Run low on battery (20% or less, unplugged) | Looks worried |
| Plug in the charger | Perks up |
| Report a build with `pet notify` | Celebrates or sulks |

It walks along the top of the Dock, or along the bottom of the screen when the
Dock is hidden or at the side. Clicks pass through everywhere except on the cat
itself, and it never takes keyboard focus.

## The `pet` command

```sh
make; pet notify $?
```

Exit code 0 makes the pet celebrate. Any other code makes it sulk. The pet must
be running; otherwise the command says so and exits with status 69. Bad usage
exits with status 64. `pet help` shows the usage.

To put `pet` on your PATH, run this once from the project folder, then open a new
terminal window:

```sh
echo "export PATH=\"$PWD/BlobCat.app/Contents/Resources/bin:\$PATH\"" >> ~/.zshrc
```

If you move `BlobCat.app` elsewhere, update that line in `~/.zshrc`.

## Menu

- **Hide Pet / Show Pet**
- **Mute Messages**: the pet still animates, without speech bubbles.
- **Size**: Small, Medium, Large or Extra Large.
- **Custom Art**: Draw Art, Export Templates, Open Art Folder, Reload Art.
- **Launch at Login**: macOS may ask you to approve it under System Settings,
  General, Login Items. Put the app where you want to keep it before turning
  this on. It is unavailable when the app is started with `swift run`.
- **Quit BlobCat**

The pet hides while its display shows something full screen, and comes back afterwards.

**Play Animation** in the menu shows any animation for 5 seconds. Otherwise they
play only on their triggers. Apple AI art is drawn at 48x40.

**Pets** adds up to four pets; they share the same art. When two come close they
interact: hello, chat, dance, high five, squabble, nap or tag. **Call Pets
Together** sends one over now, and **Interact** picks which one.

Pets sparkle in when added and float away as ghosts when removed. A pet that had
played with the removed one goes to look for it and cries. Fling a pet and it
bounces and gets dizzy. **Give Snack** drops a cookie the pets race for.
Pets walking into each other sometimes collide, bounce apart and see stars. These
effects also apply to custom art.

**Sit on Windows** (on by default): drag a pet above a window and let go. It rides
along when the window moves and falls when it closes. When a window fills the screen
height, the pet stands inside it just under its tabs (**Sit Under Tabs**). It reads
window positions only, never titles or contents, and needs no permission.

Pets also climb the sides of the screen (**Climb Screen Edges**); the **Climb** menu
sends them at once.

**Sounds** (off by default) adds small synthesised squeaks and thuds.

**Git reactions:** run `pet git install` inside a repository. Pets then react to
commits, merges and pushes. Existing hooks are left alone. The push reaction comes
as the push starts, because git has no hook for when it finishes.

To launch from the desktop, add a shortcut once:

```sh
ln -s "$PWD/BlobCat.app" ~/Desktop/BlobCat.app
```

## Your own pixel art

Choose **Custom Art > Draw Art…** for the built-in editor: pick an animation,
draw on the grid with the color wheel, then press **Save**. Pencil (P), eraser (E),
fill (F), color picker (I), undo (Cmd+Z), frames, live preview and image import are
there. A checkmark marks states with their own saved art.

**Text to art:** type a description above the grid and press **Draw**; it replaces
the current frame (Undo works). **Word rules** works offline with a fixed vocabulary,
for example "black cat with a white belly". **Apple AI** uses Apple's on-device
Image Playground and needs macOS 15.4 or later with Apple Intelligence turned on.

**Import Image** takes a picture of any size. A frame or strip with 24x20
proportions is used as it is; anything else is converted to one frame, with the
plain background removed (up to 144x120).

**Auto-Animate All** makes every animation from the frame you are looking at, then
**Save All** writes them. It uses fixed rules (move, squash, stretch, small effects),
not AI, so it does not redraw eyes or legs.

You can also use another editor:

The art folder is `~/Library/Application Support/BlobCat/Skin`.

1. Choose **Custom Art > Export Templates**. This writes the built-in cat as one
   PNG per state and opens the folder. Existing files are never overwritten.
2. Edit the files in any pixel art editor.
3. Choose **Custom Art > Reload Art**.

Each file is a horizontal strip of frames, named after its state:

| File | When it plays | Frames per second |
| --- | --- | --- |
| `idle.png` | Sitting | 2 |
| `walk.png` | Walking | 8 |
| `sleep.png` | Asleep | 2 |
| `happy.png` | Petted, charging, break reminder | 6 |
| `worried.png` | Low battery | 4 |
| `dragged.png` | Being dragged | 6 |
| `falling.png` | Falling | 1 |
| `landing.png` | Landing | 1 |
| `celebrate.png` | Build succeeded | 6 |
| `sulk.png` | Build failed | 2 |

- Each frame is 24x20 pixels, or a whole multiple of that (48x40, 72x60, ...).
  A four-frame walk at 24x20 is a 96x20 image. You can use any number of frames.
- Use a transparent background. Transparent pixels also let clicks through.
- Draw the cat facing right. It is mirrored automatically when it faces left.
- A missing file falls back: `falling` and `landing` use `dragged`, `celebrate`
  uses `happy`, `sulk` uses `worried`, and everything uses `idle` after that.
  With no usable file, the built-in cat is drawn.

So if you only draw `idle.png`, delete the other exported files to use your art
everywhere. Files with a wrong size or name are listed under **Custom Art** with
the reason.

## Tests

```sh
swift run PetCoreTests
```

The behaviour logic lives in `Sources/PetCore`, separate from AppKit, so it can be
tested without opening a window.
