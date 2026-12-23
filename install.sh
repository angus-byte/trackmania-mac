#!/bin/zsh
# Sets up everything Trackmania (2020) needs to run on an Apple Silicon Mac:
# a Wine build, the DXMT Direct3D-to-Metal layer, Ubisoft Connect, and a
# Trackmania app in /Applications. Nothing here is paid software.
# Safe to run again: finished steps are skipped.
set -e
HERE="${0:A:h}"
ROOT="${TM_ROOT:-$HOME/Games/TrackmaniaMac}"
APP="${TM_APP:-/Applications/Trackmania.app}"
ENGINE="WS12WineSikarugir10.0_8"
ENGINE_URL="https://github.com/Sikarugir-App/Engines/releases/download/v1.0/$ENGINE.tar.xz"
ENGINE_SHA="2a6bcf2a3bf13cddf825599b6bc1e3659cbf71e1282c6d77141a92f6ac8d4c68"
TEMPLATE_URL="https://github.com/Sikarugir-App/Template/releases/download/v1.0/Template-1.0.31.tar.xz"
TEMPLATE_SHA="39f8d3ee1bfbb6f106cddef7a6106159b49d4ac5427e7f138f1284e7091a81f5"
UBI_URL="https://static3.cdn.ubi.com/orbit/launcher_installer/UbisoftConnectInstaller.exe"

say() { print -P "%B==> $1%b"; }
die() { print -u2 "error: $1"; exit 1; }

[[ "$(uname -m)" == arm64 ]] || die "this is for Apple Silicon Macs."
if ! /usr/bin/pgrep -q oahd; then
  say "Installing Rosetta (Apple's Intel translator)"
  softwareupdate --install-rosetta --agree-to-license || die "Rosetta is needed. Run: softwareupdate --install-rosetta"
fi

mkdir -p "$ROOT"/{downloads,runtime,bin,logs}
cp "$HERE/bin/tmwine" "$HERE/bin/trackmania" "$ROOT/bin/"
chmod +x "$ROOT/bin/"*

fetch() { # url, file, sha256 (optional)
  if [[ ! -f "$2" ]]; then
    say "Downloading ${2:t}"
    curl -L --fail --progress-bar -o "$2.part" "$1" && mv "$2.part" "$2"
  fi
  if [[ -n "$3" ]]; then
    [[ "$(shasum -a 256 "$2" | cut -d' ' -f1)" == "$3" ]] || die "${2:t} does not match its checksum. Delete it and run again."
  fi
}
fetch "$ENGINE_URL" "$ROOT/downloads/$ENGINE.tar.xz" "$ENGINE_SHA"
fetch "$TEMPLATE_URL" "$ROOT/downloads/Template-1.0.31.tar.xz" "$TEMPLATE_SHA"
fetch "$UBI_URL" "$ROOT/downloads/UbisoftConnectInstaller.exe"

if [[ ! -d "$ROOT/runtime/$ENGINE/wswine.bundle" ]]; then
  say "Unpacking Wine"
  mkdir -p "$ROOT/runtime/$ENGINE"
  tar -xf "$ROOT/downloads/$ENGINE.tar.xz" -C "$ROOT/runtime/$ENGINE"
fi
if [[ ! -d "$ROOT/runtime/template/Template-1.0.31.app" ]]; then
  say "Unpacking support libraries"
  mkdir -p "$ROOT/runtime/template"
  tar -xf "$ROOT/downloads/Template-1.0.31.tar.xz" -C "$ROOT/runtime/template"
fi
# Downloaded with curl, so normally not quarantined; this covers a browser download.
xattr -dr com.apple.quarantine "$ROOT/runtime" 2>/dev/null || true

# DXMT replaces Wine's own Direct3D 11 inside the Wine build itself. Placed
# only in the prefix it is ignored: the game loads Wine's OpenGL-based
# Direct3D and crashes at startup.
WLIB="$ROOT/runtime/$ENGINE/wswine.bundle/lib/wine"
DXMT="$ROOT/runtime/template/Template-1.0.31.app/Contents/SharedSupport/renderer/dxmt/wine"
[[ -d "$DXMT" ]] || die "DXMT was not found inside the template."
if ! cmp -s "$DXMT/x86_64-windows/d3d11.dll" "$WLIB/x86_64-windows/d3d11.dll"; then
  say "Installing DXMT (Direct3D 11 on Metal)"
  for arch in x86_64-windows i386-windows; do
    mkdir -p "$ROOT/runtime/wined3d-backup/$arch"
    for f in d3d11 dxgi d3d10core; do
      cp -n "$WLIB/$arch/$f.dll" "$ROOT/runtime/wined3d-backup/$arch/" 2>/dev/null || true
      cp "$DXMT/$arch/$f.dll" "$WLIB/$arch/$f.dll"
    done
    cp "$DXMT/$arch/winemetal.dll" "$WLIB/$arch/"
  done
  cp "$DXMT/x86_64-windows/nvapi64.dll" "$DXMT/x86_64-windows/nvngx.dll" "$WLIB/x86_64-windows/" 2>/dev/null || true
  cp "$DXMT/x86_64-unix/winemetal.so" "$WLIB/x86_64-unix/"
fi

export TM_ROOT="$ROOT"
W="$ROOT/bin/tmwine"
if [[ ! -f "$ROOT/prefix/system.reg" ]]; then
  say "Creating the Windows environment (a minute or two)"
  "$W" wineboot -u >"$ROOT/logs/wineboot.log" 2>&1 || true
  "$W" server -w
fi
for f in d3d11 dxgi d3d10core winemetal; do
  cp "$DXMT/x86_64-windows/$f.dll" "$ROOT/prefix/drive_c/windows/system32/"
  cp "$DXMT/i386-windows/$f.dll" "$ROOT/prefix/drive_c/windows/syswow64/"
done
for f in d3d11 dxgi d3d10core; do
  "$W" reg add 'HKCU\Software\Wine\DllOverrides' /v $f /d native,builtin /f >/dev/null 2>&1
done
"$W" reg add 'HKCU\Software\Wine\WineDbg' /v ShowCrashDialog /t REG_DWORD /d 0 /f >/dev/null 2>&1

UBI="$ROOT/prefix/drive_c/Program Files (x86)/Ubisoft/Ubisoft Game Launcher"
if [[ ! -f "$UBI/upc.exe" ]]; then
  say "Installing Ubisoft Connect (a few minutes, no window appears)"
  "$W" "$ROOT/downloads/UbisoftConnectInstaller.exe" /S >"$ROOT/logs/ubisoft-install.log" 2>&1 || true
  "$W" server -k 2>/dev/null || true
  [[ -f "$UBI/upc.exe" ]] || die "Ubisoft Connect did not install. See $ROOT/logs/ubisoft-install.log"
fi

say "Creating $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Trackmania</string>
<key>CFBundleIdentifier</key><string>local.trackmania.launcher</string>
<key>CFBundleExecutable</key><string>Trackmania</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
</dict></plist>
PLIST
cat > "$APP/Contents/MacOS/Trackmania" <<LAUNCH
#!/bin/zsh
export TM_ROOT="$ROOT"
mkdir -p "\$TM_ROOT/logs"
exec /bin/zsh "\$TM_ROOT/bin/trackmania" >> "\$TM_ROOT/logs/app.log" 2>&1
LAUNCH
chmod +x "$APP/Contents/MacOS/Trackmania"

say "Done. Open Trackmania from Applications, sign in to Ubisoft Connect, and install the game from your Library."
