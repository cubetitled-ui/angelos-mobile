#!/usr/bin/env bash
set -euo pipefail

# Isolated 480x854 virtual phone screen launcher for angelOS Mobile.
# Never modifies your desktop ~/.config/angelos or ~/.config/niri session.

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
SIM="${ANGELOS_MOBILE_SIM_DIR:-$ROOT/.mobile-sim}"

find_niri() {
  for cand in \
    "${ANGELNIRI_BIN:-}" \
    "$ROOT/../target/release/niri" \
    "$ROOT/../target/debug/niri" \
    "$ROOT/../angelniri-mobile/target/release/niri" \
    "$ROOT/../angelniri-mobile/target/debug/niri" \
    "$(command -v niri 2>/dev/null || true)"; do
    if [[ -n "$cand" && -x "$cand" ]]; then
      echo "$cand"
      return 0
    fi
  done
  return 1
}

NIRI_BIN="$(find_niri)" || {
  echo "error: angelniri-mobile binary not found (set ANGELNIRI_BIN=/path/to/niri)" >&2
  exit 1
}

mkdir -p "$SIM/config/niri" "$SIM/config/quickshell" "$SIM/config/angelos" "$SIM/state" "$SIM/cache" "$SIM/logs"
ln -sfn "$ROOT/.config/quickshell/angelos" "$SIM/config/quickshell/angelos"
cp -f "$ROOT/.config/niri/mobile.kdl" "$SIM/config/niri/config.kdl"

if [[ ! -f "$SIM/config/angelos/settings.json" ]]; then
  WALL_DIR="$HOME/Pictures/AngelOS"
  FALLBACK=""
  if [[ -d "$WALL_DIR" ]]; then
    FALLBACK="$(find "$WALL_DIR" -maxdepth 2 -type f \( -name '*.png' -o -name '*.jpg' -o -name '*.webp' \) | head -n 1 || true)"
  fi
  cat >"$SIM/config/angelos/settings.json" <<JSON
{
  "appearance": {
    "language": "ru",
    "mode": "dark",
    "flavor": "overdose",
    "px": 2,
    "blur": false,
    "shadows": true,
    "themeApps": false
  },
  "bar": {
    "startStyle": "fullscreen",
    "startLabel": "angelOS"
  },
  "wallpaper": {
    "dir": "$WALL_DIR",
    "fallback": "$FALLBACK",
    "variants": true,
    "transition": "mosaic-dither"
  },
  "setup": {
    "done": true,
    "introSeen": true
  },
  "y2k": {
    "bootScreen": false,
    "helper": true
  },
  "updates": {
    "autoCheck": false
  }
}
JSON
fi

SHELL_QML="$SIM/config/quickshell/angelos/shell.qml"
export XDG_CONFIG_HOME="$SIM/config"
export XDG_STATE_HOME="$SIM/state"
export XDG_CACHE_HOME="$SIM/cache"
export ANGELOS_MOBILE=1
export ANGELOS_SETTINGS_WARM=0
export QSG_RENDER_LOOP=basic
export MALLOC_CONF="narenas:2,dirty_decay_ms:1000,background_thread:true"
export QT_WAYLAND_DISABLE_WINDOWDECORATION=1
export QT_QPA_PLATFORMTHEME=gtk3
export QT_AUDIO_BACKEND=pulseaudio

exec "$NIRI_BIN" -c "$SIM/config/niri/config.kdl" -- bash -c "
  cat > '$SIM/env.sh' <<EOF
export WAYLAND_DISPLAY=\$WAYLAND_DISPLAY
export NIRI_SOCKET=\$NIRI_SOCKET
EOF
  export ANGELOS_MOBILE=1
  export ANGELOS_SETTINGS_WARM=0
  export QSG_RENDER_LOOP=basic
  export XDG_CONFIG_HOME='$SIM/config'
  export XDG_STATE_HOME='$SIM/state'
  export XDG_CACHE_HOME='$SIM/cache'
  export QT_WAYLAND_DISABLE_WINDOWDECORATION=1
  export QT_QPA_PLATFORMTHEME=gtk3
  export QT_AUDIO_BACKEND=pulseaudio
  exec quickshell -p '$SHELL_QML' >'$SIM/logs/quickshell.log' 2>&1
" >"$SIM/logs/niri.log" 2>&1
