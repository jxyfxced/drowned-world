# Study: "ForgeUI", the free options, and a polished UI recipe of our own (2026-12-09)

The owner asked us to "use ForgeUI but without paying, with popular game referenced, this will basically revamp the game".
This note covers what ForgeUI is, what can legally be used for free, and how to get the same polished "hit game" UI
look with our own Luau code. Rule we follow: no piracy and no getting around a paywall. We only use real free tiers.
Our existing UI method notes are in `study-look-ui-vibes.md` §2. This file adds to them and does not repeat them.

## 1. What "ForgeUI" is

The name points to two similar **web AI image generators**. Neither is a Roblox UI component library, and neither
writes working Luau UI code.

| Name | Site | What it is |
|---|---|---|
| **Forge UI / GFX Forge** | `forgeui.net` (now redirects with a 301 to `gfxforge.io`) | AI "Roblox thumbnail and GUI generator". You type a prompt and can add a reference image. It makes a 16:9 image of a GUI (inventory, settings menu, shop). Follow-up edits and HD download. Extra tools: "ForgeConnect" Studio plugin, MCP and CLI, an API, and "GFX Forge Code". Style presets are generic themes (Horror Escape, Fantasy Adventure, Anime Battle, Pet Rescue, Tycoon Upgrade). The site calls them "platform-inspired presets", not copies of named games. The maker is not named on the site. |
| **ForgeGUI** | `forgegui.com` / `forgegui.net` | A similar AI generator for thumbnails, icons, "GUI sets" and GFX, for Roblox/UEFN and other engines. Backed by Z Fellows. Exports PNG, ZIP or GLB. There is a free **ForgeGUI Studio plugin** (Creator Store): you sign in to Roblox, enable HTTP requests, then "Import to Roblox" cuts the mockup into separate, positioned image elements in StarterGui. |

**How the GUI output works (both):** it is a **picture of a UI** (a mockup), not a working UI. Third-party guides
(Nilo, a competitor, so read them with care) say the ForgeGUI import gives separate image pieces. Image IDs are often
placeholders, so you upload them again by hand and fix the ZIndex by hand. There is **no Luau, no button behaviour, no
states, and no responsive layout**. Every button still has to be scripted. "With popular game referenced" means
uploading a screenshot of a hit game's UI as a style reference, so the AI copies its colours, borders and look.

**Community signal:** in a DevForum launch thread a commenter showed that one ForgeGUI "example" thumbnail was nearly
the same as an existing game's thumbnail, and called the marketing misleading. One site also says the name "ForgeGUI"
is used in Roblox chat as a label for exploit tools. Only use the official domains above and never enter a Roblox
password anywhere except Roblox's own sign-in.

## 2. Price: what is legitimately free

**GFX Forge (forgeui.net):**
- **Free:** 30 welcome credits, no card needed. One GUI image costs 10 credits, so that is 3 images. Free accounts can
  make 1 image per day. Login rewards add up to 210 credits over 7 days (about 21 more images). Credits expire after
  30 days.
- **Paid:** Starter $7.99/mo (1,000 credits), Studio $19.99/mo (3,000), Team $59.99/mo (10,000). Paid plans add 3D and
  music generation. Prices are from the homepage on 2026-12-09.

**ForgeGUI (forgegui.com):**
- **Free:** starter credits (the amount is not stated), daily rewards and referral credits. The Studio plugin is free.
  Free-tier generations **may be added to a public Asset Catalog**; you can turn this off in My Account.
- **Paid:** a guide from August 2026 lists Starter about $9.90, Pro about $19.90 and Studio about $49.90 per month
  (yearly price). Paid tiers add private generations, **no watermark**, high-res downloads and "commercial-use
  workflows". So commercial rights for free-tier images are unclear: read the terms before shipping a free image.

**Bottom line:** the legitimate free use is a handful of mockup images. That is useful as **concept art** to decide a
look, then we build the real UI in Luau ourselves. It is **not** a way to revamp a whole game's UI for free, and
neither tool gives code. Signing up for an account is a **sign-in, so it waits on a brother** (CLAUDE.md). Free images
may be public and watermarked. Don't paste another game's UI screenshot as the reference. Their art is the one thing
we leave alone, and the DevForum thread shows near-copies happen.

## 3. The style these tools (and the hits) aim for

From the GFX Forge examples (blue weapon inventory, blue fantasy settings menu, cartoon farm shop) and the hits we
studied (Grow a Garden, Pet Simulator 99, Adopt Me, Blox Fruits, 99 Nights; see `study-look-ui-vibes.md`):
- Chunky rounded panels (corner about 12–20 px) with a **thick dark outline** (3–5 px) in a darker shade of the fill.
- **Vertical gradient** on every button: lighter top, darker bottom. A white **shine** on the top half and a darker
  **lip** or bottom edge the button presses down into.
- **Colour means action:** green = yes/go, yellow/orange = main action or buy, blue = info/menu, red = close/no,
  purple/gold = rare.
- White or cream text in a **rounded heavy font with a dark outline** (FredokaOne / LuckiestGuy). Numbers in a clean
  heavy font.
- **Picture icons** (rendered 3D items, bold cartoon symbols), never emoji or thin line icons. A soft drop shadow
  under panels.
- Juice: buttons squash on press, panels pop in with an overshoot, numbers count up.

## 4. Free and open-source alternatives (with licence)

| What | Where | Licence | Use for us |
|---|---|---|---|
| **Kenney UI Pack 2.0** (buttons, panels, sliders; 9-slice friendly) | kenney.nl/assets/ui-pack | **CC0** (no credit needed) | 9-slice panel and button art, if we want images instead of pure UIStroke |
| **Kenney Game Icons** (+ expansion) | kenney.nl / opengameart.org/content/game-icons | **CC0** | White silhouette HUD symbols (settings, close, map) |
| **OnyxUI** (Fusion component library: buttons, cards, inputs, themes) | github.com/ImAvafe/OnyxUI (docs avafe.me/OnyxUI) | MIT (per index; check LICENSE) | Only if we adopt Fusion. The default theme is clean/modern, not cartoony. Probably **not worth a framework switch** 5 days before the deadline |
| **lucide-roblox** (about 1,500 icons as Roblox images) | github.com/latte-soft/lucide-roblox | MIT + ISC | Thin line style, so only for settings/menus. Too thin for our kid HUD |
| Free Creator Store icons already picked | `study-look-ui-vibes.md` icon table | Creator Store (free) | Item and tool icons, already vetted |
| Free itch.io cartoony packs ("Cartoony GUI Pack V.1", "Simulator Buttons and Frames UI" by ivan1911, KW Studio free store UI) | itch.io | Varies: free/donate, commercial OK on some | A download from outside the Store, so a **brother okays it first** (rule from the earlier study) |
| **Studio AI** (`generate_texture` / `upload_image` / Assistant) | Studio MCP | Ours | Make our own icon pictures and panel textures in our own style: free, and no copying |

**Best free path:** our own Luau style kit (section 5) + CC0 Kenney art where an image helps + Studio AI for item
icons. That is the "ForgeUI look" with code we own, which works on phones and runs through Rojo.

## 5. Recipe: the polished look in our own Luau

Put the numbers in `Config.luau` (for example a `UI` table) so they can be tuned. Build a small client
`UIStyle` module with `Button(kind, text)`, `Panel(title)`, `Pop(guiObject)` and use it everywhere, so the whole game
changes from one place.

**Palette (fits art-style.md: ocean, sun, buoys):**

| Kind | Gradient top → bottom | Stroke | Use |
|---|---|---|---|
| Go (green) | `#7BE35A` → `#2FA53B` | `#145A1E` | confirm, craft, build |
| Main (yellow) | `#FFE15A` → `#FFA51F` | `#7A4300` | the one big action button, buy |
| Info (blue) | `#6FD2FF` → `#2A86E8` | `#0E3A78` | menus, map, crew |
| Close (red) | `#FF7A66` → `#E0362B` | `#6E1410` | X, cancel |
| Rare (purple) | `#C68BFF` → `#7B3FE0` | `#3A1470` | rare rewards (rarity colours from art-style rule 7) |
| Panel | `#21344F` → `#132238` (or cream `#FFF4DC` → `#F2DDB0` for "paper/logbook" story panels) | `#08101C` / `#7A5A2E` | windows |

**Building blocks (exact settings):**
- `UICorner.CornerRadius`: buttons `UDim.new(0.25, 0)` (pill-ish, scales with size). Panels `UDim.new(0, 18)`. Slots
  `UDim.new(0, 12)`.
- `UIGradient`: the fill colour must be **white** (`BackgroundColor3 = Color3.new(1,1,1)`) so the gradient shows its
  real colours. `Rotation = 90` (first key at the top).
- `UIStroke` on the frame: `ApplyStrokeMode = Border`, `LineJoinMode = Round`, `Thickness` 3 (small buttons) to 5
  (panels), colour = the dark shade above. Thickness is in pixels and does **not** scale with the screen, so set it
  from the same scale factor as `UIScale` (section 5, phones). On newer Studio builds, check whether UIStroke has a
  sizing-mode property that scales the stroke; if so, prefer it.
- Text: `FontFace = Font.fromEnum(Enum.Font.FredokaOne)` for labels, `Enum.Font.LuckiestGuy` for big titles and
  banners. Numbers: `Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)`. White text
  plus a `UIStroke` child on the TextLabel (`ApplyStrokeMode = Contextual`, Thickness 2–3, dark shade). `TextScaled`
  plus `UITextSizeConstraint` (Min 14, Max 40) so it stays readable on phones.
- **Shine:** a child Frame covering the top 45 %, white, `UICorner` the same, `UIGradient` with
  `Transparency = NumberSequence.new(0.55, 1)`, `Rotation = 90`. `ZIndex` above the fill, below the text.
- **Lip (3D edge):** a Frame behind the button, 6 px lower, in the stroke colour with the same UICorner. The button sits
  on it and pushes down into it.
- **Drop shadow:** either (a) a black Frame at `BackgroundTransparency 0.6`, offset +0,+8 px, same corner (cheapest),
  or (b) a 9-slice soft shadow image: `ImageLabel`, `ScaleType = Slice`, `SliceCenter = Rect.new(c, c, w-c, h-c)`,
  `ImageColor3` black, `ImageTransparency 0.5`, sized 20–30 px larger than the panel, `ZIndex` below it. Make the
  shadow image ourselves (a blurred rounded square, uploaded with `upload_image`) or use the Kenney CC0 pack, and log it
  in `assets.md`.
- **Icons:** picture icons with `ScaleType = Fit` and `UIAspectRatioConstraint 1`. HUD symbols are white silhouettes
  with a 2 px dark stroke baked into the image.

**Juice (TweenService):**
- Press: on `MouseButton1Down` / touch start, tween the button's `UIScale.Scale` to 0.9 and move it down 4 px onto the
  lip, using `TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)`. On release, tween back with
  `TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)`, play a click sound, then fire the action.
- Hover (PC only): `UIScale` 1.06 over 0.1 s.
- Panel open: `UIScale` 0 → 1 with `Back Out` over 0.25 s. Close: 1 → 0 over 0.12 s, then `Visible = false`.
- Reward: the icon pops 1.3 → 1 and the number counts up over 0.4 s.

**Phones:**
- Design at a 1280x720 reference. Put one `UIScale` on each ScreenGui root:
  `scale = math.clamp(camera.ViewportSize.Y / 720, 0.6, 1.3)`, updated on the camera's `ViewportSize` change. Use the
  same factor for UIStroke thickness.
- Touch targets ≥ 48 px *after* scaling. The main action button is 100–120 px at the reference size, bottom-right, and
  only one of them on screen. Menu buttons are 64–72 px square, icon-only, in a column at the left middle.
- `ScreenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets`. Nothing in the top-left Roblox button area.
  `IgnoreGuiInset` only on full-screen cutscene bars.
- Test in the Device Emulator (phone landscape, tablet, 1080p) as the `rbx-device-simulator-lua` skill describes.

**Small example (button factory):**
```lua
local function Button(kind: {top: Color3, bottom: Color3, stroke: Color3}, text: string): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.Text = ""
	Instance.new("UICorner", b).CornerRadius = UDim.new(0.25, 0)
	local g = Instance.new("UIGradient", b)
	g.Rotation = 90
	g.Color = ColorSequence.new(kind.top, kind.bottom)
	local s = Instance.new("UIStroke", b)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Thickness = 3
	s.Color = kind.stroke
	local label = Instance.new("TextLabel", b)
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.86, 0.7)
	label.Position = UDim2.fromScale(0.07, 0.15)
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Text = text
	local ts = Instance.new("UIStroke", label)
	ts.Thickness = 2.5
	ts.Color = kind.stroke
	Instance.new("UIScale", b)
	return b
end
```
(The shine, lip, shadow and press tween get added in the real module; `Instance.new(class, parent)` is fine here
because nothing is replicated yet. Set `Parent` last in hot paths.)

## 6. Recommendation

1. Don't buy or sign up to make the revamp. If a brother wants to try it, GFX Forge's free credits give about 3
   concept images (more with login rewards). Use them as a mood board only, made from our own prompt (raft, sea,
   driftwood, buoys), not from another game's screenshot.
2. Build a `UIStyle` client module with the recipe above and move every existing screen onto it (HUD, hotbar, shop,
   crafting, intro). That is the real "revamp" and it costs nothing.
3. Item icons: rendered pictures (Studio AI or ViewportFrame snapshots), plus CC0 Kenney symbols for HUD buttons.
4. Log any outside image in `assets.md`. Log the design call ("ForgeUI → own UIStyle kit, why: no code output,
   paywall") in `decisions.md`.

## Sources
- GFX Forge (forgeui.net redirect): https://gfxforge.io/ (pricing: https://gfxforge.io/pricing)
- ForgeGUI: https://www.forgegui.com/
- ForgeGUI launch thread and criticism: https://devforum.roblox.com/t/forgegui-high-ctr-roblox-game-icon-gfxs-thumbnails-more-using-ai/4599957
- Nilo guides (competitor): https://www.nilo.io/articles/forgegui-tutorial-roblox-ui-import, https://www.nilo.io/articles/forgegui-roblox-ui-studio-import
- Seeles note on the "ForgeGUI" exploit label: https://www.seeles.ai/resources/blogs/what-is-forgegui-roblox
- Kenney UI Pack (CC0): https://www.kenney.nl/assets/ui-pack · Game Icons (CC0): https://opengameart.org/content/game-icons
- OnyxUI: https://github.com/ImAvafe/OnyxUI · DevForum: https://devforum.roblox.com/t/3145229
- lucide-roblox: https://github.com/latte-soft/lucide-roblox
- itch.io Roblox UI tag: https://itch.io/game-assets/tag-roblox/tag-user-interface
- UI style guides: https://robloxguidesigntutorial.pages.dev, https://devforum.roblox.com/t/how-to-make-semi-skeumorphic-ui/1943325,
  https://devforum.roblox.com/t/how-do-i-design-this-ui-to-look-better/3327460
- Our earlier study: `docs/research/study-look-ui-vibes.md` §2
