# gooey

A single-window macOS application foundation written in Meh, with native AppKit
menus, blocking mouse, keyboard and menu events, and a Metal 4 canvas for
primitives, static images, shaped text and layered, animated sprites. Frame events follow the
canvas display’s native refresh cadence. Audio and arbitrary paths remain
future work.

## Build and run

```sh
mehc build
./gooey
./gooey picture.png
```

Requires macOS, AppKit and Meh. Canvas rendering requires macOS 26 or later,
a GPU supporting `MTLGPUFamilyMetal4`, and an SDK with Metal 4 headers; there is
no older-Metal fallback. The demo opens a 1280 × 720 canvas and enforces that
minimum content size. It draws primitives and two translucent sprites sharing
a two-cell sheet. A PNG or JPEG supplied on the command line is also displayed.
The foreground alternates cells with unequal durations of 0.3 and 0.7 seconds.
Canvas text includes a heading, multilingual text with emoji, left/centre/right
alignment and a wrapped paragraph. Blue outlines show the paragraph’s logical
box, gold outlines its ink bounds, and a red line marks the first baseline.
The labels below report measured scene dimensions, baseline and line count.
The foreground sprite uses a warm tint and additive blending; the multilingual
sample demonstrates tinting ordinary glyphs and emoji with additive blending.

The bottom panel shows playback state, mode, current frame, visibility, measured
delivered frames per second and the latest elapsed frame time. Its buttons let
you pause/resume, restart, play once, loop, hide/show the sprite, swap layers and
select scale or expand canvas resizing.
The panel stays anchored to the window bottom during live resizing, including
while playback is paused.
Hiding the sprite keeps its player advancing. Play once leaves the final frame
visible; use Restart to play again or Loop to return to repeating playback.
These are retained canvas controls from the composable `gui` module. Gallery
and Inventory buttons open examples; Command-G and Command-B toggle them.

Click above the panel to centre the foreground sprite at the pointer, or move
it with the arrow keys. Tools → Inspect (Command-I) rotates it clockwise by 15°
and restarts playback. The other Tools commands match the panel buttons:
Command-P pauses/resumes, Command-R restarts, Command-1 plays once, Command-2
loops, Command-V hides/shows and Command-L swaps layers. Command-3 selects scale
mode and Command-4 selects expand mode. Text geometry and measurements remain
the same in either mode; raster resolution follows the current pixel density.
Input changes appear on
the next scheduled frame. The panel stays at the bottom when resizing.

To try suspension, hide or minimise the window, wait, then restore it: animation
resumes without skipping ahead. The first resumed frame reports zero elapsed
time, and the delivery-rate measurement starts again. Resize or expose the
window to check retained redraws. The application menu provides About, Services,
Hide, Hide Others, Show All and Quit; View → Enter/Exit Full Screen uses
Control-Command-F and native validation. Routine input is not logged; errors are
reported and fatal rendering failures close the demo cleanly.

Use `mehc build -F` to rebuild an existing binary.

## Application lifecycle

Construct `new Application(name, width, height, focus)` and check the returned
error. Set `focus` to `true` to activate the application and make its window key,
or `false` to show it without activating it or taking keyboard focus. This
boolean is required; existing three-argument constructors must be updated.
The application owns exactly one main window, its menus and its event loop;
a second live application is rejected, including after shutdown until `Close()`.
All application and menu operations, including cleanup, run on the macOS UI
thread. AppKit may open system panels for About and Services.

Use `Application` as the entry point. `Window` is a native implementation detail;
there is no public constructor for additional windows. With the current Meh
compiler, the entry point includes the native implementation once:

```meh
@dot window
@link darwin framework AppKit
@impl objc windowOpen "window/window.m"
```

`Next()` blocks until input, a custom menu command, an enabled frame event or approved shutdown. Quit,
Command-Q, the close button and `app.Quit()` all request shutdown; the window
stays open until `Next()` calls the handler registered with
`app.SetQuitHandler(handler:fn () bool)`.

The handler runs synchronously before closure. Return `true` to approve or
`false` to cancel and keep the window open. Without a handler, shutdown is
approved. Repeated requests before and during cleanup coalesce into one call;
after cancellation, a new request may call cleanup again. Do not call `Next()`
from cleanup. A cancelled request resumes the blocking event loop.

After approval, `Next()` returns `WindowClosed`. Call `app.Close()` and exit the
loop. `Close()` and destruction release resources idempotently and do not call
cleanup; `Close()` also supports abandoning a partially configured application.
Menus borrowed from the application become invalid when it closes.

## Custom menus and shortcuts

`app.AddMenu(title)` and `menu.AddSubmenu(title)` return a `Menu` and an error.
`menu.AddItem(id, title, key, modifiers)` and `menu.AddSeparator()` return an
error. Check every configuration error. Titles must be nonempty; sibling menu
titles must be distinct. Command IDs must be nonzero and unique across the
application, including nested menus.

Use `Command`, `Option`, `Control` and `Shift`, combined with `|`. These constants
are Cocoa modifier flags, also usable with `Event.Modifiers`. An item without a
shortcut uses `key = ""` and `modifiers = 0`.

```meh
menu, e = app.AddMenu("Tools")
if e == nil { e = menu.AddItem(1, "Inspect", "i", Command) }
```

Keys are native [AppKit key equivalents](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/MenuList/Articles/SettingMenuKeyEquiv.html):
one Unicode character rather than a physical key code. Prefer lower-case letters
with explicit modifiers; an upper-case letter implies `Shift`. Configured
shortcut conflicts are rejected across all menus, including the built-in
Command-Q, Command-H, Option-Command-H and Control-Command-F shortcuts.
Handled shortcuts deliver their menu action without a duplicate `KeyDown`.
Custom selections queue in order and arrive through `app.Next()` as
`MenuCommand`, with the configured ID in `Event.Code`.

## Event fields

Existing event kind numbers remain unchanged: `MouseMoved = 1`, `MouseDown = 2`,
`MouseUp = 3`, `KeyDown = 4`, `KeyUp = 5`, `WindowClosed = 6`.
`MenuCommand = 7`, `Frame = 9` and `Timeout = 10` extend these kinds; 8 is reserved for internal quit requests.

- `Kind`: one of the kinds above.
- `X`, `Y`: top-left scene mouse coordinates; otherwise zero. This changes the
  previous window-local point coordinates, even before canvas initialisation.
- `Code`: mouse button number, physical keyboard key code or custom command ID;
  zero for movement and closure.
- `Modifiers`: Cocoa modifier flags for input; otherwise zero.
- `PointX`, `PointY`: top-left pointer coordinates in AppKit points, alongside scene `X`, `Y`.
- `ScrollX`, `ScrollY`: native scroll deltas for `Scroll = 11`.
- `ClickCount`: native count for pointer presses/releases; `Repeat`: keyboard repeat flag.
- `Timestamp`: monotonic seconds for frame, pointer, activation and GUI wake events.
  `Delta` and `TargetTimestamp` are zero outside frame events.
  `Delta` measures time since the previous delivered frame;
  `TargetTimestamp` is the upcoming presentation time supplied by the display link.

The main window is the destination for input and custom menu commands.

## Canvas and coordinates

`app.Canvas()` returns a `Canvas` and an error. It initialises Metal once and
returns the same canvas subsequently. Failed initialisation leaves the
application and its event loop usable. All drawing and texture operations run
on the UI thread. The native renderer lives in `window/canvas.m`; including
`window/window.m` also includes it. The window module links Metal and QuartzCore.

The canvas captures its reference dimensions when first initialised. Scene
coordinates start at the top left, with one scene unit equal to that initial
width. Both axes use the same scale, so circles remain circular.

`canvas.SetResizeMode(mode)` returns an error and accepts two modes:

- `ScaleContents` (default): keeps the initial scene width and height fixed.
  Resizing or entering fullscreen scales the whole scene uniformly to fit,
  preserving proportions and adding centred margins when the aspect ratio changes.
  Margins use the frame’s clear colour. This suits fixed-size games and presentations.
- `ExpandCanvas`: keeps content at its original size in AppKit points, with the
  origin at the top left. Resizing or entering fullscreen reveals more canvas;
  shrinking clips it. Backing-scale changes preserve that logical size while
  updating pixel resolution. This suits media and utility applications.

`canvas.ResizeMode()` returns the current mode and an error. Switching modes
redraws the retained scene without changing submitted geometry or sorting sprite
layers. Text may upload a raster at the new pixel density; image and sprite
textures are reused. Switching never resets the original reference size.
Invalid modes leave the canvas unchanged; closed canvases reject queries and changes.

```meh
e = canvas.SetResizeMode(ExpandCanvas)
if e != nil { ret e }
size, e = canvas.Size()
if e != nil { ret e }
```

`canvas.Size()` returns a `CanvasSize` and an error. `SceneWidth` and `SceneHeight`
describe the current visible scene bounds: fixed in scale mode, variable in expand
mode. `PixelWidth` and `PixelHeight` describe the full drawable at backing
resolution, excluding window decorations. `PixelsPerUnit` is the current uniform
scale; `OffsetX` and `OffsetY` are the centred viewport’s top-left offsets in
backing pixels (zero in expand mode).

Convert a scene position to backing pixels with
`pixelX = OffsetX + x * PixelsPerUnit` and
`pixelY = OffsetY + y * PixelsPerUnit`. Divide pixel distances, stroke thicknesses
or desired pixel sizes by `PixelsPerUnit` when it is positive. A zero-sized canvas
reports finite metrics; its scale can be zero, so avoid dividing then.

Mouse events use the inverse of the same drawing transform. Positions in centred
margins remain outside the scene bounds, rather than being clamped to its edges.
Before canvas initialisation, mouse coordinates retain their original window-width
normalisation. **Scale mode now fixes the initial scene height**, replacing the
previous behaviour where resizing changed it to the drawable’s aspect ratio.

Anchored GUI elements following edges or the centre, with independently enabled
relative scaling, remain a future feature. The demo’s AppKit panel is separate
from the canvas and continues to follow the window’s bottom edge in either mode.

`Colour` contains floating-point `R`, `G`, `B`, `A` components in `[0, 1]`.
Use `RGBA(r, g, b, a)` for straight-alpha sRGB colours. The renderer converts
colours to linear light for blending and encodes the result as sRGB. Images use
sRGB RGBA8 pixels and linear sampling. Rendering uses 4× multisampling when
supported, otherwise one sample.

Start a frame with `canvas.Begin(clearColour)`, draw in submission order, then
call `canvas.Present()`. Every frame method returns an error. `Begin` replaces
an unfinished frame; drawing and presenting require an open frame. Invalid
arguments leave the current frame and displayed scene intact.

```meh
canvas, e = app.Canvas()
if e == nil { e = canvas.Begin(RGBA(0.0, 0.0, 0.0, 1.0)) }
if e == nil { e = canvas.FillCircle(0.5, 0.3, 0.1, RGBA(1.0, 0.4, 0.2, 1.0)) }
if e == nil { e = canvas.Present() }
```

Drawing methods use scene units throughout:

- `Line(x1, y1, x2, y2, thickness, colour)` draws a line with flat ends.
- `FillRect(x, y, width, height, colour)` and
  `StrokeRect(x, y, width, height, thickness, colour)` use an origin and dimensions.
- `FillCircle(x, y, radius, colour)` and
  `StrokeCircle(x, y, radius, thickness, colour)` use a centre and radius.
- `FillTriangle(x1, y1, x2, y2, x3, y3, colour)` and
  `StrokeTriangle(x1, y1, x2, y2, x3, y3, thickness, colour)` use three vertices.

Strokes are centred on shape boundaries, with mitred rectangle and triangle
corners. Coordinates must be finite and representable; dimensions, radii and
thicknesses must be positive. Geometry is clipped to the canvas. Zero-length
lines and triangles with zero area draw nothing.

`Present` replaces the retained scene. Hidden or zero-sized windows retain it
for later display without an error. Resizing, exposure, fullscreen and backing
scale changes redraw it with the current transform, without new caller input.
Presentation does not schedule animation; enable frame events explicitly with
`app.StartFrames()`.

## Scoped drawing and atomic append

`canvas.Space(space, x, y, width, height)` retains a coordinate space and
rectangular clip for subsequent commands. Space `0` uses scene units; space `1`
uses AppKit points across the full drawable. A width of `-1` removes the explicit
clip. Point drawing remains independent of canvas resize mode. Each batch retains
its viewport and clip, including text and sprites.

`canvas.Stage()` starts a private append transaction inside an open frame.
`canvas.FinishStage(true)` appends its commands atomically; passing `false` discards
them and preserves the pending frame. Nested stages, `Begin` and `Present` during
a stage are rejected. Restore scene space before committing an overlay.
`canvas.Points()` returns content width, height, backing scale and an error.

## Gradients

`canvas.Gradient(x, y, width, height, ax, ay, dx, dy, radial, positions, colours, mode)`
fills a rectangle using two to 64 stops. `positions` contains ordered offsets in
`[0, 1]`; `colours` contains four straight-alpha sRGB components per stop. Stops
are copied into the retained frame and interpolated in linear light.

The axis uses normalised rectangle coordinates. For a linear gradient, `(ax, ay)`
is the start and `(dx, dy)` is the nonzero direction to the end. For a radial
gradient, `(ax, ay)` is the centre and `(dx, dy)` gives positive elliptical radii.
Colours outside the stop range use the nearest stop. `mode` accepts the existing
compositing constants. Gradients honour the current coordinate space and clip.

## Images and resource ownership

`canvas.LoadImage(path)` and `canvas.UploadImage(img:image.Image)` return a
`Texture` and an error. Loading selects PNG or JPEG by file signature, using
Meh's decoders and their allocation limits. The PNG package is copied locally
as [canvaspng](canvaspng/README.md) with an internal ownership fix for backporting
to Meh; JPEG uses the installed package's supported formats. Encoded files are bounded by
`io.DefaultReadAllLimit`; decoding retains `image.DefaultLimit`. PNG animation
is displayed as its default static image. The texture uploads top-left RGBA8
pixels once. File, decode, dimension and GPU allocation errors leave the
displayed scene intact.

`canvas.DrawImage(texture, x, y, width, height)` draws an explicit destination
rectangle; callers choose placement and aspect ratio. `texture.Width()` and
`texture.Height()` return pixel dimensions, or zero after release. `Close()`
and destruction release a texture idempotently. New draws reject closed
textures, while pending and retained frames keep their GPU storage alive.

Canvas and texture handles become invalid when approved shutdown or `Close()`
closes the application. A cancelled quit preserves them; approved cleanup runs
before renderer teardown. One GPU submission is in flight at a time. Allocator
reuse and release wait up to five seconds for completion; timeout errors retain
resources still in use until completion, rather than freeing them prematurely.

## Fonts and text

`DefaultFont(size)`, `Font(name, size)` and `LoadFont(path, size)` return a `Font`
and an error. The first uses the system UI face; the second requires an exact
installed PostScript name, such as `Helvetica`; the third opens a TTF or OTF
face privately, without globally registering it. Size is the em height in scene
units, independent of window size and backing scale. These operations, layout,
measurement, drawing and cleanup run on the macOS UI thread.

`font.Layout(text, options)` returns an immutable `TextLayout` and an error.
`font.Measure(text, options)` returns `TextMetrics` using the same layout
calculation, without allocating GPU resources. Core Text supplies shaping,
kerning, default ligatures, Unicode fallback and bidirectional text. The
[Core Text typesetter](https://developer.apple.com/documentation/coretext/cttypesetter)
creates the retained lines at a fixed internal scale, converted to scene units.

`TextOptions` contains `MaxWidth` and `Alignment`. Zero width disables automatic
wrapping; positive width wraps words and splits oversized words at character
clusters. Alignment accepts `TextLeft` (zero/default), `TextCentre` or `TextRight`.
It uses the supplied width, or the widest line when wrapping is disabled.
CRLF and CR are normalised to LF; explicit empty and trailing lines are preserved.
Empty text has zero dimensions and zero lines. Whitespace advances contribute
to logical width, and height includes full line boxes with Core Text spacing.

`layout.Metrics()` returns `Width`, `Height`, `InkBounds`, `Baseline` and
`LineCount`. `InkBounds` has `X`, `Y`, `Width` and `Height`, relative to the
logical top-left origin; overhanging glyphs can extend outside the logical box.
`Baseline` is the first baseline’s distance from that origin. All distances use
scene units. Metrics on a closed layout are zero.

```meh
font, e = DefaultFont(0.02)
if e != nil { ret e }
options = new TextOptions
options.MaxWidth = 0.4
options.Alignment = TextCentre
layout, e = font.Layout("Hello · 日本語 · العربية · 😀", options)
if e != nil { ret e }
font.Close()
metrics = layout.Metrics()
e = canvas.Begin(RGBA(0.05, 0.05, 0.1, 1.0))
if e == nil { e = canvas.DrawText(layout, 0.1, 0.2, RGBA(1.0, 0.9, 0.7, 1.0)) }
layout.Close()
if e == nil { e = canvas.Present() }
ret e
```

`canvas.DrawText(layout, x, y, colour)` returns an error and positions the logical
box’s top-left at `(x, y)`. Ordinary glyphs use the supplied colour; colour glyphs
such as emoji retain their intrinsic colours and follow the supplied opacity.
Text shares submission order with primitives, images and sprites. Fonts and
layouts support idempotent `Close()` and destruction. Closing a font prevents
new layouts while existing layouts retain its face; closing a layout prevents
new submissions while pending and presented scenes retain it.

Rasterisation uses transparent sRGB RGBA8 textures at the destination’s pixel
density, converting Core Graphics premultiplied output to straight alpha for
the Metal renderer. Each canvas maintains an LRU cache keyed by layout, colour
and density, capped at 128 entries and 64 MiB. Unchanged frames reuse uploads.
Larger valid rasters render without caching. Resizing, backing-scale changes
and exposure redraw retained commands; layout geometry stays unchanged, and
GPU textures stay retained until completion.

Nonfinite arguments, nonpositive font sizes, negative wrapping widths, invalid
alignments, unavailable fonts and closed resources return errors. Resource
limits also reject unrepresentable font sizes and wrapping widths, layouts
over 1,048,576 UTF-16 code units, rasters exceeding 16,384 pixels per axis or
256 MiB, and failed allocations. Failed drawing submissions leave the pending
frame unchanged. No fonts are downloaded automatically. Editable text, caret
geometry, selection, IME, rich text and glyph atlases remain deferred.

## Tint and alpha compositing

`sprite.SetTint(colour)` returns an error and `sprite.Tint()` returns the current
tint. The default is opaque white. Tint RGB multiplies the sampled sprite colour
in linear light; tint alpha multiplies its opacity. For example, a red tint removes
the green and blue channels, while white with alpha `0.5` preserves colour and
halves opacity. `sprite.SetCompositing(mode)` returns an error;
`sprite.Compositing()` reports the current mode.

Text colour is supplied per draw. Use
`canvas.DrawTextWithOptions(layout, x, y, colour, options:TextDrawOptions)` to
select `options.Compositing`. Set `options.TintColourGlyphs = true` to multiply
the colour of all glyphs, including emoji, by the supplied colour and opacity.
The zero/default options preserve intrinsic colour glyphs and use source-over,
matching `DrawText`. Tinting colour glyphs reuses a white text raster, so changing
only that tint does not require a new raster upload.

The source is the sprite or text being drawn; the destination is what earlier
commands left behind. These modes use alpha coverage and linear-light colour:

| Mode | Effect within the drawing rectangle |
| --- | --- |
| `CompositeSourceOver` | Place the source over the destination; the default. |
| `CompositeReplace` | Replace colour and alpha with the source. |
| `CompositeAdd` | Add source and destination colour and alpha, clamped to the target range. |
| `CompositeSourceIn` | Keep the source where the destination has coverage; intersect their alpha. |
| `CompositeSourceOut` | Keep the source where the destination lacks coverage. |
| `CompositeSourceAtop` | Place the source over the destination, keeping destination coverage. |
| `CompositeDestinationOver` | Place the destination over the source. |
| `CompositeDestinationIn` | Keep the destination where the source has coverage. |
| `CompositeDestinationOut` | Remove destination coverage where the source has coverage. |
| `CompositeDestinationAtop` | Place the destination over the source, keeping source coverage. |
| `CompositeXor` | Keep the parts covered by either source or destination alone. |

```meh
e = sprite.SetTint(RGBA(1.0, 0.7, 0.5, 0.8))
if e == nil { e = sprite.SetCompositing(CompositeAdd) }
options = new TextDrawOptions
options.Compositing = CompositeDestinationOut
e = canvas.DrawTextWithOptions(layout, 0.1, 0.2, RGBA(1.0, 1.0, 1.0, 1.0), options)
```

The renderer uses [Metal blend factors](https://developer.apple.com/documentation/metal/mtlblendfactor)
with premultiplied fragment output; public colours and uploaded pixels remain
straight alpha. Clear colours are also premultiplied for correct destination-alpha
behaviour. Drawing affects the transformed sprite rectangle or text ink raster
rectangle, including its small antialiasing border. Outside that rectangle the
destination stays intact. Inside it, transparent texels can clear the destination
with replace or mask modes; zero opacity still participates in those modes.
Empty or whitespace-only text has no ink rectangle and draws nothing.

Invalid tints and modes leave the previous sprite style or pending drawing
unchanged. Submitted snapshots copy tint and compositing, so later changes apply
to the next submission. Style changes do not sort layers. Consecutive sprites
sharing a texture and compositing mode remain instanced together, even with
different tints; a mode change starts a new run and preserves submission order.

## Sprites

The `window` module provides `SpriteRegion`, `SpriteSheet`, `Sprite` and
`SpriteEngine`. Regions retain an immutable texture reference and rectangle in
top-left pixel coordinates. `texture.FullRegion()` and
`texture.Region(x, y, width, height)` return a region and an error. Bounds must
fit an open texture; `region.Width()` and `region.Height()` report pixels.

`new SpriteSheet(texture, cellWidth, cellHeight)` returns a sheet and an error.
Positive integer cell dimensions must divide the texture exactly.
`Columns()`, `Rows()` and `Count()` report the grid dimensions and frame count.
`Frame(index)` returns a region and an error, using zero-based row-major indices.
Use `Texture.Region()` for arbitrary atlas rectangles.

`new Sprite(region, width, height)` returns a sprite and an error. Destination
sizes are positive scene dimensions, independent of region pixel dimensions.
A sprite starts at `(0, 0)`, with rotation zero, pivot `(0.5, 0.5)`, layer zero
and visibility true. Position means the **unrotated top-left corner**. Positive
rotation turns clockwise in degrees, normalised to `[0, 360)`. The pivot uses
normalised local coordinates in `[0, 1]`: `(0, 0)` is the top-left, `(1, 1)` the
bottom-right. Changing it preserves the unrotated placement.

| Changes returning an error | Corresponding getters |
| --- | --- |
| `MoveTo(x, y)`, `Move(dx, dy)` | `Position()` → x, y |
| `Resize(width, height)` | `Size()` → width, height |
| `RotateTo(degrees)`, `Rotate(degrees)` | `Rotation()` → degrees |
| `SetPivot(x, y)` | `Pivot()` → x, y |
| `SetRegion(region)` | `Region()` → region |

Transform arguments must be finite. Invalid changes leave sprite state intact.
`SetLayer(layer:int16)` and `Layer()` use signed 16-bit layers, from −32,768 to
32,767; cast integer literals with `int16(...)` when required by Meh.
`SetVisible(bool)` and `Visible()` control visibility. These setters return no
error.

`new SpriteEngine(canvas)` returns an engine and an error. `Add(sprite)` returns
an error for nil sprites, duplicate membership or a different canvas.
`Remove(sprite)` returns false for an absent sprite; `Clear()` releases all
membership and `Count()` reports members, including hidden sprites. A sprite
may belong to multiple engines on the same canvas. Each engine has independent
ordering: lower layers draw first, equal layers retain addition order, and
removing and re-adding a sprite gives it a new addition position. Stable layer
sorting is cached until membership or layers change.

`engine.Draw()` requires `canvas.Begin(...)` and returns an error. It appends
one immutable snapshot in canvas submission order: earlier primitives or images
remain behind it, later drawings appear ahead. Sprite changes affect the next
`Draw()`, not an already submitted snapshot. Hidden sprites are omitted. All
visible textures, canvas handles and GPU transforms are validated before
anything is appended, so failure leaves the pending frame intact. Position and
size magnitudes above `1e20`, and sizes below the smallest normal GPU float,
are rejected at submission.

```meh
sheet, e = new SpriteSheet(texture, 16, 16)
if e != nil { ret e }
region, e = sheet.Frame(0)
if e != nil { ret e }
sprite, e = new Sprite(region, 0.2, 0.2)
if e != nil { ret e }
engine, e = new SpriteEngine(canvas)
if e != nil { ret e }
e = sprite.MoveTo(0.4, 0.3)
if e == nil { e = sprite.RotateTo(30.0) }
sprite.SetLayer(int16(1))
if e == nil { e = engine.Add(sprite) }
if e == nil { e = canvas.Begin(RGBA(0.0, 0.0, 0.0, 1.0)) }
if e == nil { e = engine.Draw() }
if e == nil { e = canvas.Present() }
ret e
```

Engines retain their sprites, sprites retain their regions, and regions and
sheets retain their texture wrappers. Removal and clearing do not explicitly
close textures. `Texture.Close()` prevents future visible submissions, while
pending and retained snapshots keep their referenced GPU textures alive.
Resizing and exposure redraw submitted snapshots; rotated bounds are culled
at rendering time, so expanding the canvas can reveal sprites previously offscreen.
Application shutdown invalidates all associated handles.

Each engine draw uses one native bridge submission and reusable numeric staging
arrays. Rendering generates six quad vertices per instance and batches only
consecutive sprites sharing a texture and compositing mode, preserving layer and submission order.
GPU instance-buffer capacity grows geometrically and is reused after completion;
completion timeouts preserve buffers and textures still in flight. Sprites use
the existing sRGB sampling, alpha blending and multisampling rules.
## Animation and frame scheduling

`new SpriteAnimation(regions:[]SpriteRegion, durations:[]float64)` returns an
animation and an error. Both input lists are copied; regions and their textures
are retained. Matching, nonempty lists must contain open textures from one
canvas and finite positive durations in seconds. The total and each cumulative
boundary must be representable. `Count()` reports frames and `Duration()` reports
the total seconds. Arbitrary atlas regions and multiple textures are supported.

`new SpritePlayer(sprite, animation, loop:bool)` returns a player and an error.
The sprite and animation must share a canvas. Construction applies frame zero
and starts immediately. Players retain both objects; independent players can
share an animation. Use one player per sprite when independent playback is
needed. Engines do not advance players, so membership in multiple engines
cannot advance playback twice. Explicit updates also advance hidden sprites.

`player.Update(elapsedSeconds)` returns `(changed:bool, error)`. Call it on the
UI thread with finite nonnegative elapsed seconds. It preserves fractional time
and selects a frame directly using cached cumulative boundaries and binary
search, even across large intervals. `changed` reports an actual region change.
Invalid elapsed values, canvas mismatches and failed region changes leave
playback state intact. Changes affect future engine snapshots, without texture
uploads or layer sorting; submitted snapshots remain immutable.

`Pause()` stops advancement; `Resume()` preserves progress. With `loop=false`,
playback completes after the last frame’s duration, leaving that frame displayed.
`Resume()` does not restart completed playback. `Restart()` returns an error and,
on success, applies frame zero, clears progress and starts again. `FrameIndex()`,
`Running()` and `Finished()` expose playback state.

`app.StartFrames()` returns an error, ensures the canvas exists and idempotently
attaches its view’s `CADisplayLink` in common run-loop modes. `app.StopFrames()`
invalidates scheduling and discards pending timing. The default follows the
current display’s native cadence, including changes when moving between displays.
Callbacks record timing and wake AppKit; application code receives `Frame`
through `Next()` and performs animation updates, scene submission and presentation
on the UI thread:

```meh
e = app.StartFrames()
if e != nil { ret e }
for
{
	event = app.Next()
	if event.Kind == WindowClosed { app.Close(); ret nil }
	if event.Kind != Frame { continue }
	changed, e = player.Update(event.Delta)
	if e == nil { e = canvas.Begin(RGBA(0.0, 0.0, 0.0, 1.0)) }
	if e == nil { e = engine.Draw() }
	if e == nil { e = canvas.Present() }
	if e != nil { ret e }
}
```

The first delivered frame after starting or resuming has `Delta = 0`. Hiding,
minimisation, zero-sized windows and system sleep clear pending timing and reset
the baseline; scheduling resumes automatically when drawable again. Suspended
time does not advance animation. Visible rendering stalls coalesce callbacks
into one newest pending frame and one wake notification, retaining elapsed time
between delivered frames and skipping missed presentation slots. Frames alternate
with pending input or menu events, while quit requests retain priority. Internal
wake events, including stale wakes after stopping or restarting, are filtered.
Approved shutdown and `Close()` invalidate scheduling before renderer teardown.
Retained scenes still redraw on exposure and resize.

`MonotonicTime()` returns seconds in the display link’s time domain. The infallible
`new Clock` starts immediately; `Reset()` establishes a new baseline, `Elapsed()`
returns seconds since reset, and `Tick()` returns seconds since the previous tick
or reset. These general clocks keep running during window suspension; frame
`Delta` supplies animation time with suspension excluded.

`app.NextFor(seconds)` returns an event and an error. Zero polls; finite
nonnegative values wait until an event or a monotonic deadline and return
`Timeout` on expiry. Invalid values return an error. Internal notifications and
cancelled quit requests do not restart that deadline. Use display links for
frame scheduling, rather than repeatedly calling `NextFor` as a frame timer.

Fixed-rate scheduling, reverse and ping-pong playback, seeking, playback speeds,
background animation, velocities, collision detection and layer objects
remain deferred.

## Verification

```sh
mehc test composite_test.meh --timeout 45
mehc test text_test.meh --timeout 45
mehc test resize_test.meh --timeout 45
mehc test demo_test.meh --timeout 45
mehc test animation_test.meh --timeout 45
mehc test application_test.meh --timeout 30
mehc test canvas_test.meh --timeout 35
mehc test canvaspng_test.meh --timeout 30
mehc test sprite_test.meh --timeout 45
```

Run with access to the macOS desktop, under an external timeout (for example,
`timeout 90 mehc test sprite_test.meh --timeout 45`). The focused checks exercise ownership,
menu validation, nested menus, command delivery, shortcut consumption, native
menu actions and fullscreen, cleanup ordering, cancellation, repeated requests,
stale handles and idempotent release. Canvas checks use GPU readback for clear
colours, placement, proportions, strokes, clipping, ordering, alpha blending,
image orientation and scaling. They also cover PNG/JPEG loading, bad arguments,
frame sequencing, closed textures, retained redraws and timeout resource safety.
Sprite checks cover regions, grid indexing, transforms, pivots, membership,
signed layers and stable sorting. GPU readback checks verify cropping, rotation,
translucent overlap, mixed submissions and immutable snapshots. They also assert
one instanced draw for 4,096 consecutive sprites, separate alternating texture
runs, capacity reuse, retained resize redraws and timeout safety.
Resize checks cover proportion-preserving scale, centred margins, fixed-size
expansion, retained primitives/images/sprites/text during intermediate live sizes,
coordinate mapping, invalid modes and zero-sized canvases. They simulate completed
edge/corner resize tracking to reject its initiating press and subsequent pointer
events, and verify admitted canvas gestures retain releases outside the canvas.
Demo checks exercise retained canvas buttons, status updates, the minimum content size,
control-panel input isolation and resizing, plus playback modes, movement,
visibility, layer and resize-mode changes, and presentation from real display-link events.
Animation checks cover unequal durations, exact boundaries, looping, completion,
pause/resume, restart, large intervals, independent players, invalid updates and
GPU snapshot ownership. Scheduling checks inject callbacks to verify coalescing,
timestamps, fairness, stale wakes, suspension and shutdown, and include a bounded
real display-link check and timed polling.
Tests open windows with `focus=false`; Hide Others and Show All are inspected
without invoking them, preserving other applications' visibility. The example
supports checking the menus, rendering and shortcuts interactively.
Text checks cover TTF/OTF loading and failures, font/layout ownership, empty
text, whitespace, explicit line breaks, wrapping, alignment, kerning, ligatures,
bidirectional shaping and Unicode fallback. GPU readback verifies measured ink,
placement, transparency, colour, emoji, ordering, retained snapshots, both
resize modes, exposure, upload reuse and both LRU cache limits.
Compositing checks verify all eleven modes against independent alpha equations
with translucent destinations. GPU checks also cover multiplication of sampled
sprite colours, emoji tint, transparent replacement, immutable styles, mixed-mode
batching, invalid submissions and retained resizing.

## Composable canvas GUI

The `gui` module provides retained controls, typed behaviour attachments,
point and scene roots, explicit rectangles, anchors, stacks and fixed-column
grids. Buttons, toggles, radio groups, labels, icons, sliders, progress bars and
separators compose through `Control.Base()` and ordinary `Box` containers.

Set `Base().Paint` to `SolidPaint`, `LinearGradient`, `RadialGradient` or
`ImagePaint`. Gradients accept two to 64 ordered stops; radial axes describe
elliptical radii. Image paints support `Stretch`, `Contain`, `Cover` and `Tile`,
tint and canvas compositing modes. Tile lengths use the root's units.
`StateStyles` supplies idle, hover, pressed, focused and disabled `Appearance`
values without replacing interaction behaviours. Custom backgrounds implement
`BackgroundPaint`. Run `mehc test gui_paint_test.meh` for GPU readback checks.

```meh
@inc gui

ui, e = new gui.GUI(canvas)
if e != nil { println(e.str()); ret }
button = new gui.Button("Restart")
button.Base().ID = "restart"
button.Base().Frame = gui.Rectangle(20, 20, 120, 28)
e = ui.Root().Add(button)
// Route each window event before scene interactions.
consumed, changed, e = ui.Handle(event)
// Drain NextEvent() for user actions; setters do not enqueue actions.
// After canvas.Begin(...), append ui.Draw() before canvas.Present().
// Call ui.Close() before closing the application.
```

The default root covers the drawable in AppKit points. `AddRoot(gui.SceneUnits)`
uses the canvas scene dimensions and resize mode. Attach a `Stack` or `Grid`
with `Base().AttachLayout(...)`; requested frames remain intact across layout.
Padding, margins, fill weights, minimum/maximum sizes, edge anchors and centre
anchors configure shared geometry. `SetVisible` and `SetEnabled` cancel capture
and focus when required. Tab and Shift-Tab traverse visible enabled controls.

Custom classes expose a composed box from `Base()` and implement only their
relevant interfaces. `AttachInput`, `AttachFocus`, `AttachDrag`, `AttachDrop` and
`AttachTransfer` constrain their arguments with capabilities. Independent
behaviour objects attach through the widget's typed methods. Routing invokes
these interface references directly. Built-in behaviours hold weak references
to their control to avoid ownership cycles; GUI shutdown releases attachments.

Labels measure their content when frame dimensions are zero. Default control
sizes, padding and font sizes follow the theme in both root coordinate spaces;
explicit frame dimensions use their root's units. `SetPadding(0)` explicitly
removes a control's default padding.

`ScrollBox` clips a composed `Content()` box. Set its content extent with
`SetExtent` and enable integrated bars with `SetScrollbars(horizontal, vertical)`.
Offsets clamp to the viewport; wheel input at an edge can bubble to an ancestor.
`ScrollBar` is also available independently and queues change/completion events.

`ListView` accepts `SetLabels`, `SetIconLabels` or a `ListDataSource`. Rows have
fixed heights, two overscan rows per edge and stable item keys. Set `RowHeight`
for an explicit root-unit height; zero uses the theme's control height.
Focused, pressed and dragged rows stay bound until their interaction finishes.
Selection survives scrolling and model reordering. Call `Refresh()` after a
source update; removed items cancel interaction and leave selection.
`Multiple` enables Command-click toggling and Shift selection ranges.
Recycling cancels transient state before binding the row to another item.

`TextField` provides native plain-text editing, grapheme selections, clipboard,
undo/redo, placeholders and selectable read-only text. `TextArea(text)` enables
multiline editing and wrapping. Selection indices count grapheme clusters.
`SetText` updates without a user event. User edits queue `Change`; Return queues
`Submit` in a single-line field, while Command-Return submits multiline text.
Marked IME text confirms before submission. AppKit input proxies and candidate
rectangles use the same projection as cached canvas glyph textures.

Run `mehc test gui_test.meh`, `mehc test gui_list_test.meh` and
`mehc test gui_editor_test.meh` for the GUI checks. Built-ins expose macOS
accessibility roles, labels, values, selection and actions; override
`Base().AccessibleLabel` or attach an `AccessibilityProvider` for custom controls.
Native editors retain AppKit text accessibility. Run
`mehc test gui_accessibility_test.meh` for provider and shutdown checks.

Attach `DragSource` and `DropTarget` behaviours with `AttachDrag`, `AttachDrop`
or `AttachTransfer`. Payloads carry typed objects, text and file paths, with copy
and move masks. Dragging begins after five AppKit points and suppresses clicks.
Acceptance is checked again on release; application code applies queued `Drop`
events to its model. Option chooses copy when supported. Cross-root transfers,
rejection, cancellation and source removal use the same routing.
`mehc test gui_drag_test.meh` also verifies previews, delayed tooltips and
indeterminate progress. Explicit text and existing absolute file paths use native
AppKit dragging sessions between applications; object-only payloads stay local.
Native destinations apply the same typed acceptance policies synchronously.
`mehc test gui_native_drag_test.meh` verifies pasteboard conversion and rejection.
Real cross-application dragging, IME candidate interaction and VoiceOver should
also receive manual acceptance checks.

The demo playback panel uses canvas controls and preserves the original button
positions and 1280×720 minimum content size. Toggle the gallery with its button
or Command-G; it includes paints, states, text editing, scrolling and a custom
10,000-item virtualised data source. Toggle the inventory with its button or
Command-B. Its composed slots implement `TransferControl`; application code
applies queued drops, swaps occupied slots on move, and copies into empty slots
with Option. Text representations also allow native interchange. Neither the
GUI nor its drag routing contains inventory-specific rules.

Dropdowns, popup menus, tables, variable-height rows, password/numeric fields,
rich text and file-promise dragging are deferred.

## Shared sprite atlases and GUI animation

`GridSheet(texture, cellWidth, cellHeight, marginX, marginY, spacingX, spacingY)`
adds symmetric source-pixel margins and gaps to equal-cell sheets. Existing
`SpriteSheet`, texture and sprite APIs remain available. Scaled regions clamp
sampling to the selected frame's pixel centres, preventing atlas neighbours
from bleeding into the result.

`SpriteAtlas(texture, density)` registers named rectangles with
`RegisterRegion(name, x, y, width, height, insets, hotspotX, hotspotY)` and clips
with `RegisterClip(name, frameNames, durations)`. Use a floating-point density,
for example `1.0`. `Region(name)` and `Clip(name)` return an asset and an error.
Insets are `[left, top, right, bottom]`; hotspots and all rectangle coordinates
remain in source pixels. `PointWidth()` and `PointHeight()` divide by density.

`LoadAtlas(canvas, manifestPath)` resolves the image relative to the manifest.
`ParseAtlas(texture, jsonText)` validates metadata against an existing texture.
The loader returns an atlas only after every region and clip passes validation;
errors identify the offending entry. Frames are unrotated and untrimmed.
Density defaults to 1. Region and clip names must be nonempty and unique within
their respective lists. Durations are finite, positive seconds.

```json
{
  "image": "assets.png",
  "density": 2,
  "regions": [
    {"name": "idle", "rect": [0, 0, 64, 64],
     "insets": [8, 8, 8, 8], "hotspot": [2, 2]},
    {"name": "lit", "rect": [64, 0, 64, 64],
     "insets": [8, 8, 8, 8]}
  ],
  "clips": [
    {"name": "pulse", "frames": [
      {"region": "idle", "duration": 0.15},
      {"region": "lit", "duration": 0.25}
    ]}
  ]
}
```

`AnimationPlayer(clip, loop)` provides independent playback without binding a
sprite. `Region()`, `Update(seconds)`, `Pause()`, `Resume()`, `Restart()`,
`FrameIndex()`, `Running()` and `Finished()` mirror sprite playback;
`SpritePlayer` remains the sprite-binding wrapper.

GUI images accept `Widget.Region` and `Widget.Animation`, or
`Icon.SetRegion(region)` and `Icon.SetAnimation(clip)`. `RegionIcon` and
`AnimatedIcon` are convenience factories. `RegionPaint(region)` and
`ClipPaint(clip)` preserve the image paint's fit, tint and compositing options.
`NineSlicePaint(region)` uses the region's insets; set its `Clip` for animation.
Corners retain their point dimensions, borders stretch along one axis, and the
centre stretches along both. Small destinations reduce all four destination
insets by the same factor.

Use these paints in the existing `StateStyles` appearances. Each widget has
independent clip playback and restarts when its visual state changes. Route
window events through `GUI.Handle`; GUI wakes advance animation even when scene
playback is paused. `Draw` and resize redraws never advance it. Hidden,
minimised and clipped widgets suspend animation scheduling.

## Configurable pointers and drag previews

`GUI.Cursors` is a `CursorTheme` with `Background`, `Action`, `Grab`, `Move`,
`Copy`, `Forbidden` and `Text` roles. Its default constructor uses AppKit
presets. `Widget.Cursor` overrides the inferred widget role. Text editing uses
an OS I-beam in the supplied custom theme.

Set `GUI.SoftwareCursors=true` to draw custom pointer frames as canvas sprites
and hide the OS cursor while the pointer is inside. OS presets, including the
I-beam, retain native cursor behaviour. Leaving the canvas, hiding the window
or closing the GUI restores the OS cursor. The demo enables this for its custom
theme; selecting OS pointers disables it.

`OSCursor(role)` selects the constants `ArrowCursor`, `ActionCursor`,
`GrabCursor`, `MoveCursor`, `CopyCursor`, `ForbiddenCursor`, `TextCursor`,
`CrosshairCursor`, `HorizontalResizeCursor` or `VerticalResizeCursor`.
`RegionCursor(region, width, height, hotspotX, hotspotY)` and
`AnimatedCursor(clip, width, height, hotspotX, hotspotY)` accept explicit GUI
point dimensions and hotspots. Native frames are cached at creation; active
cursor animation uses AppKit common run-loop modes without Meh callbacks.
Call `Cursor.Close()` to release a cursor early, or let its owner release it.

The demo loads [cursors.json](cursors.json), with unchanged `cursors.png`, at
pixel density 2 for 32-point pointers. Tools → Custom pointers / OS pointers
switches mutually exclusive themes. Loading failures are logged and fall back
to OS pointers. Named crosshair and resize regions are also available for
explicit widget use; neighbouring cursor alternatives are static assets.

Dragging captures the source's last presented pixels once. The local ghost
uses 65% opacity and the original grab offset; the source remains visible until
the application applies the drop. Native dragging uses the same snapshot in a
transient canvas overlay while inside this canvas. Custom pointer artwork uses
the sprite overlay, or the live AppKit drag image when software cursors are disabled.
This keeps the ghost visible during native tracking and suppresses duplicate
previews. Outside the canvas, AppKit displays the snapshot and restores its
normal cursor feedback. Completion, cancellation, hiding and GUI shutdown
restore cursor visibility. Snapshot failures log an error and use a text badge.
Ghost and sprite positions update immediately during tracking. Live AppKit
artwork updates are deferred and coalesced in common run-loop modes, only when
artwork or canvas-boundary state changes; AppKit controls native item movement.
`Canvas.Capture(units, x, y, width, height)` also exposes retained-scene capture
as an owned texture; use floating-point coordinate arguments.

Run `mehc test atlas_test.meh` and `mehc test gui_assets_test.meh` for metadata,
clip independence, GPU crop isolation, nine-slice resizing, visible moving
ghosts, pointer hotspots, theme switching and cursor cleanup. The native drag
regressions also exercise repeated borrowed-receiver callbacks, a bounded real
AppKit session, normal GUI drag startup, repeated native destination callbacks,
release and Escape completion, ARM64 callback register preservation, and cursor
recovery after an AppKit reset. All test
windows use `focus=false`. Real cross-application dragging remains a manual
acceptance check.
