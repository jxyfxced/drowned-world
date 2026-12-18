# Reusable Agent Workflows

> Standardized, low-thinking execution checklists for any AI agent or developer working in this repository—or copied into any other project.

Follow the matching template before diving into edits so you spend fewer tokens rediscovering constraints and ship verified changes on the first pass.

## Workflow Index

| Workflow | Use When... | File |
| :--- | :--- | :--- |
| **Master Pro Multi-Agent Execution** | End-to-end Google Flow, Blender PBR, 10x ecosystem, & multi-agent gate | [`master-pro-execution.md`](master-pro-execution.md) |
| **Universal Execution Template** | Starting any task in any codebase (copy-paste starter) | [`WORKFLOW_TEMPLATE.md`](WORKFLOW_TEMPLATE.md) |
| **Master Pro Multi-Agent Execution** | End-to-end swarm execution, Google Flow, Blender 5.3, World/Combat/Turrets & ship gates | [`master-pro-execution.md`](master-pro-execution.md) |
| **Roblox Feature & Bugfix** | Implementing or fixing Luau gameplay, UI, or services | [`roblox-feature-bugfix.md`](roblox-feature-bugfix.md) |
| **Playtest Video & Screen Audit** | Diagnosing bugs from a gameplay video or screenshot set | [`playtest-video-audit.md`](playtest-video-audit.md) |
| **Strict Pass/Fail Audit Rubric** | Binary Pass/Fail gates, contrastive examples, anti-yes-man review | [`playtest-audit-rubric.md`](playtest-audit-rubric.md) |
| **Blender 3D Asset & Animation** | Building or updating 3D props, characters, or rigs in Blender | [`blender-3d-asset.md`](blender-3d-asset.md) |
| **Roblox Studio 3D Import** | Importing `.fbx` models, repairing parts, wiring `Assets` | [`roblox-studio-import.md`](roblox-studio-import.md) |
| **Playlist `ai` Adaptation Sheet** | Detailed 23-video breakdown & concrete rules adapted to `drowned-world` | [`playlist-ai-adaptation-sheet.md`](playlist-ai-adaptation-sheet.md) ([CSV](playlist-ai-adaptation-sheet.csv)) |

## Core Principles Across All Workflows

0. **Mandatory Resource Pull & Relearn Every Task**: Always pull `CLAUDE.md`, `art/blender/REFERENCE_WORKFLOW.md`, `workflows/*.md`, `workflows/playlist-ai-adaptation-sheet.*` (video/transcript adaptations), active PDFs, `C:\drowned-world\art\blender\pbr_library\`, and image references fresh before starting any task. Never ship flat rectangle plates, floating marine decks without underwater scenery (`Y <= -42`), or AI-only thumbnails/models without **Google Flow (`google.com/flow` / `labs.google/fx/tools/flow`, Nano Banana 3) -> Blender 5.3 PBR/Displace (or Cycles 2K) -> Roblox**. **Big Rules:** (1) Only use the Google Flow website to generate images. (2) Always use direct visual references on every generation.
1. **Locate before reading**: Use search (`Select-String` / `rg`) to find exact symbol lines, then read only the needed ~100-line slice.
2. **Batch independent calls**: Run independent searches, reads, or non-overlapping edits in parallel.
3. **Verify after the final edit**: Run compile/build/runtime checks *after* the last edit and report only directly observed results.
4. **Persist hard-won gotchas**: Record non-obvious failures in `docs/lessons.md` (or your project's `lessons.md`) so no agent hits them twice.
