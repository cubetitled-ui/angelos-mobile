# angelOS Mobile — Architecture & Visual Design Spec (480×854)

## 1. Scope & Goals
Adapt **angelOS ♡** (`angelniri-mobile` + `angelos-mobile`) into an authentic, responsive, touch-first mobile interface running in an isolated **480×854** nested virtual phone screen (ready for real phone hardware later), preserving the pixel/Win98/NGO identity (`angel` / `overdose` / `dayLooks` / `hell` themes, `PxBox` bevels, Bayer transitions, corner angel, sounds) while eliminating desktop idle overhead and fixing #183.

## 2. Compositor (`angelniri-mobile` + `angel-smithay`)
1. **Winit Touch Fixes (`angel-smithay`):**
   - Fix `y` normalization (`position.y / size.height as f64`).
   - Emit `TouchFrame` after `TouchDown` / `TouchMotion` / `TouchUp` / `TouchCancel` so QtQuick `TapHandler` / `DragHandler` / `MultiPointTouchArea` receive complete frames.
2. **Multitouch & Edge Gestures (`angelniri-mobile`):**
   - Track active touch slots (`BTreeMap<TouchSlot, TouchSlotState>`).
   - Forward full `wl_touch` multitouch slots to clients when not claimed by compositor gestures.
   - **2-finger pinch**: pinch-in opens Overview, pinch-out closes Overview.
   - **3-finger swipe**: horizontal switches column/app, vertical switches workspace / toggles Overview.
   - **1-finger edge swipes** (when output width `<= 600` or `mobile-edge-gestures`):
     - Bottom edge swipe up -> `MobileNav("home")` (+ `mobile_home`).
     - Left/Right edge swipe inward -> `MobileNav("back")`.
     - Top edge swipe down -> `MobileNav("shade")` (pulls down Quick Settings / Notification shade).
3. **IPC Actions & Events (`niri-ipc`, `niri-config`, `src/ipc/server.rs`, `src/input/mod.rs`):**
   - `Action::MobileHome`, `Action::MobileBack`, `Action::MobileBackWindow`, `Action::MobileOverview`
   - `Action::SendKey { keysym, pressed }`, `Action::TypeText { text }` (for QML Virtual Keyboard)
   - `Action::InjectTouch { action, slot, x, y }` (for multitouch testing)
   - `Event::MobileNav { action }` (transient IPC event consumed by Quickshell)
   - Nested window size `480×854`, title `"angelOS Mobile · 480×854"`.

## 3. Mobile Shell (`angelos-mobile`)
1. **`Shell.mobile` detection:** `ANGELOS_MOBILE === "1"` or primary screen `width <= 600`.
2. **Top Status Bar (`MobileStatusBar.qml`, ~30px):**
   - Left: Clock (`HH:mm`) + compact workspace heart indicator.
   - Center: Ellipsized active Lyrics / media pill.
   - Right: Signal/SIM badge, Wi-Fi, Bluetooth, Battery %, Notification bell dot.
   - Tap/drag down -> opens `MobileShade`.
3. **Pull-Down Quick Settings & Notification Shade (`MobileShade.qml`):**
   - `PxBox` slide-down panel (`468px` wide), quick tiles (Wi-Fi, SIM/Data, Bluetooth, Theme Dark/Light, Night Light, Stay Awake, Mute, Virtual Keyboard), thick touch sliders (Brightness, Volume), Now Playing card, scrollable Notification history.
4. **Bottom Navigation Bar (`MobileNavBar.qml`, ~48px):**
   - 5 touch buttons (`>= 42px` hit target, pixel `PxBox` + tactile press + click sound):
     - **Apps / Start** (opens `StartFullscreen`)
     - **Back (`◀`)** (closes OSK → Shade/Launcher/Start/Popups → Overview → `MobileBackWindow`)
     - **Home (`●` / ♡)** (closes overlays, minimizes active window / returns to Home; long-press -> Launcher)
     - **Overview (`■`)** (toggles Overview / mobile task switcher)
     - **Keyboard (`⌨`)** (toggles `MobileKeyboard`)
5. **Virtual Keyboard (`MobileKeyboard.qml`, `WlrKeyboardFocus.None`):**
   - Authentic `PxBox` keys, EN + RU (ЙЦУКЕН) + `123/#+=`, Shift, Backspace repeat, Space, Enter, Hide.
   - Sends keys via `Niri.sendKey` / `Niri.typeText` IPC (plus direct text helper when typing inside shell inputs).
6. **Responsive 480×854 Adaptation + Style Preservation:**
   - `StartFullscreen.qml`: 4-column touch-friendly grid, swipeable pages, mobile search bar.
   - `Launcher.qml`: single-column portrait card (`464px` wide), touch rows.
   - `SettingsWindow.qml` / `SettingsView.qml`: `minimumSize` 360×480, single-column stack navigation (`◀ Back` button) when narrow.
   - `NotificationPopups.qml` & `Osd.qml`: clamped width `<= 464px`, anchored cleanly between top bar (34px) and bottom nav bar (56px).
   - `Lock.qml`: touch PIN/passcode keypad + unlock button for phone use.
   - **Perf / #183 Fix (`WallpaperView.qml`):** When `progress >= 1 && !(live.visible || sceneWall.covers)`, show `toImg` directly and disable `toSrc.live` + `ShaderEffect` so static wallpapers spend 0 shader wakeups in idle.
