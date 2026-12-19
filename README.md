# Delta Map 0.2.9

A live delta heatmap for the original **Assetto Corsa** on PC. See where you gained or lost time against your personal best for the same car and track layout.

Hover over the HUD and click **Hide** for the delta bar alone. **Show** restores the map and lap list. **Local** rotates the map with your heading. **Full** restores the entire circuit. Lap review always uses the full map. Recording continues while folded.

**Author:** iemnm5  
**Target configuration:** Custom Shaders Patch (CSP) 0.2.11. The HUD supports Simplified Chinese and English.

## OpenShelf 安装与升级

下载 Releases 中的 `deltamap-v0.2.9.zip`，拖进 Content Manager 安装，或直接解压到游戏根目录。不要使用 GitHub 自动生成的 Source code 压缩包。支持 CSP 0.2.11，保留后台计时和中文、英文界面。

从旧版升级时先退出游戏，备份文档目录下的 `Assetto Corsa/cfg/extension/state/lua/app/DeltaMap.ini`。Windows 默认不区分路径大小写，请勿同时安装独立版与 Pro 内置版。窗口 ID 已更新，首次使用时可能需要从右侧应用栏重新打开 Delta Map。

## Install and run

**Option 1 — Content Manager (recommended)**

With Assetto Corsa closed, drag the downloaded **deltamap-v0.2.9.zip** directly onto the Content Manager window. Open the top-right installation menu and click **Install** for Delta Map. Leave the ZIP intact for this method.

**Option 2 — Manual installation**

Close Assetto Corsa. Extract the ZIP into the game folder, usually `Steam/steamapps/common/assettocorsa`. After extraction you should see `assettocorsa/apps/lua/deltamap/deltamap.lua`.
**After either installation method**

For split starts and finishes, open the app before starting. The layout must provide continuous spline progress, a lap timer and a finish result through AC. Server-only timing is not supported. The first valid timed run sets the reference.

1. Start a practice session on a circuit or stage with a working track spline. Open **Delta Map** from the in-game app sidebar.
2. Cross the timing line and complete a full valid flying lap. This establishes the first reference. On the next lap, each completed segment can be compared with it.

## Read the HUD

- **Speed bar:** compares your current speed with the reference lap at the same track position. Faster fills green to the right, slower fills red to the left. Bar length increases linearly up to a 20 km/h difference. In lap review it shows the finish-line comparison. A best saved by an older build still works for timing, but the bar stays neutral until you set a new valid best with speed data.
- **Number below the bar:** cumulative time difference at the last completed segment, in seconds. Negative is green (ahead), positive is red (behind), and zero is white.
- **Map:** the timed route is divided into 120–1,000 segments, targeting about 40 m each. If track length is unavailable, the app uses 120 segments. Older references are interpolated until you set a new personal best. Green means you gained time in that particular segment; red means you lost time. Small gains and losses appear pale, with smoothly blended shades along the circuit. Colour reaches full intensity at 0.200 s per segment. Unmeasured segments and differences of 0.005 s or less stay light grey (#AFAFAF). You can be ahead overall while losing time through one corner. The outlined dot marks your live position. After a completed lap, its heatmap stays on screen for the first five seconds of the next lap, including after a CUT. The new lap records immediately, and the speed bar and time delta stay live.
- **CUT:** recording continues after an invalidation. Once CUT appears on the live HUD, it stays with that lap in history. A completed invalid lap can be reviewed, but only a valid lap can replace your saved best. An estimated invalid lap time is marked with ≈. A reset, teleport or incomplete recording can prevent a lap from being archived.
- **Reference:** each lap keeps the reference it started with. A new personal best becomes available to subsequent laps. The best time and its segment trace persist through CSP storage for that car and layout. The ordinary lap list lasts for the current app run.

## Language / 语言

Auto checks the Steam language setting for Assetto Corsa when readable, then any available process locale. Chinese variants use Simplified Chinese; other or unknown languages use English. This does not read the spoken commentary or guarantee detection of the Windows display language. Hover and click the language button to cycle **Auto → 中文 → EN → Auto**. Your choice is saved. Restart the app after changing the Steam or system language.

自动模式优先尝试 Steam 中本游戏的语言，再尝试进程区域设置。识别不到时回退英文。悬停点击语言按钮可在自动、简体中文和英文之间切换，选择会保存。

## Controls

| On screen | Action |
|---|---|
| 圈速记录 — Lap history | Click to expand. Up to five laps appear at once. Hover over the list and scroll, or drag its scrollbar. Click a row to review that lap. |
| 返回实时 — Return to live | Leave the selected lap and resume the live map. If you are still reviewing a lap after leaving the pits, the HUD switches to the live map as soon as you cross the timing line to start your first flying lap. |
| 延时刷新 / 逐段覆盖 — 5s hold / Overlay | Progressive overlay keeps the previous lap on the map. Each completed segment replaces its previous colour and gains a white outline. Segments awaiting an update retain their black outline. Hover over the HUD to switch back to the default five-second hold. The selection is saved. Historical laps always show their original heatmap. |
| − / + | Hover over the HUD to reveal the controls. Each click changes the whole HUD by 10 percentage points, from 40% to 200%. |
| 车手 — Drivers | Hover over the HUD to cycle **Off → Auto → On**. On shows all connected, active drivers on the live online map. Dots show CSP's reported position, or a dash if unavailable. Your larger dot has a double outline and is drawn last. The setting is saved. Previous Off and On choices are carried over. |
| 彩色 / 单色 — Colour / Mono | Toggle the marker palette. In colour, your outline is cyan. A four-wheel excursion flashes yellow for up to three seconds, excluding the pits. Next in priority are the purple race leader, your cyan fill, and blue opponents a full lap or more ahead of you in a race. Other drivers ahead in the standings are orange, those behind are green, and unclassified drivers are grey. Lap gaps use completed laps plus fractional track progress. In mono, your dot is white with a black number and opponents are dark with white numbers. Connected cars in pit boxes and the pit lane use the same rank markers. The palette selection is saved. |
| 锁定 / 解锁 — Lock / Unlock | Fix or release the HUD position and zoom. History remains accessible when locked. |

### Automatic traffic

- **Practice:** A car within 100 m ahead or behind along the circuit reveals the full field. Traffic hides after five continuous seconds with nobody within 150 m. The distance wraps across the timing line and ignores lap count. Cars in the pits and pit lane do not trigger the overlay.
- **Qualifying:** Traffic stays on from pit exit. Reviewing a lap still works throughout the out lap. Crossing the timing line to begin the first flying lap returns the HUD to live.
- **Race:** Traffic appears on the grid. Taking the grid before the start returns the HUD to live once. Selecting history again is allowed.
- Nearby cars never interrupt lap review. Live traffic is hidden in historical laps, offline sessions and replays.

## Help and credits

If the first lap has no colours, check that you have finished a complete valid lap since crossing the timing line, or have a saved best for this exact car and layout. If the map itself is missing, try a stock circuit to check the track spline. To report a problem, leave a comment under the Bilibili or Douyin video, reply to the Delta Map thread on OverTake, or comment on the Patreon release post. Please include the app version, CSP build, car, track layout and a screenshot.

Barlow Condensed ExtraBold Italic is by The Barlow Project Authors. Its SIL Open Font License is included in `OFL.txt`. Delta Map is an independent community app by iemnm5.

## Building a release

This repository follows the [OpenShelf template](https://github.com/AssettoCN/openshelf-app-template). Keep the entry point, window ID and installation directory aligned with `deltamap`. Push a tag matching the manifest version (for example `v0.2.9`) to build the install ZIP and SHA256SUMS.txt. The template workflow is distributed under MIT. Barlow Condensed remains under the SIL Open Font License in OFL.txt.
