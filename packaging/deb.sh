#!/bin/sh
# Eseguire con "make deb". Nessuna installazione e nessun privilegio richiesto.
set -eu
umask 022
version=0.1.0
root=$(mktemp -d)
chmod 755 "$root"
trap 'rm -rf -- "$root"' EXIT
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-1797638400}"
export LC_ALL=C
install -Dm755 umarell "$root/usr/bin/umarell"
strip --strip-all "$root/usr/bin/umarell"
install -Dm644 packaging/umarell.desktop "$root/usr/share/applications/umarell.desktop"
icons="$root/usr/share/icons/hicolor/256x256/apps"
docs="$root/usr/share/doc/umarell"
mkdir -p "$icons" "$docs" "$root/DEBIAN" packages
./umarell --shot "$icons/umarell.png" -53 0
python3 - "$icons/umarell.png" <<'PY'
import sys
from PIL import Image
path = sys.argv[1]
with Image.open(path) as src:
    image = src.resize((171,256), Image.Resampling.LANCZOS)
icon = Image.new("RGBA", (256,256))
icon.paste(image,(42,0))
icon.save(path)
PY
cat LICENSE MODEL-LICENSE.txt > "$docs/copyright"
install -m644 README.md "$docs/README.md"
cat > "$root/DEBIAN/control" <<CONTROL
Package: umarell
Version: $version
Architecture: amd64
Section: games
Priority: optional
Maintainer: IcelordF <262334379+IcelordF@users.noreply.github.com>
Homepage: https://github.com/IcelordF/umarell
Installed-Size: $(du -sk "$root/usr" | cut -f1)
Depends: libc6 (>= 2.34), libsdl3-0 (>= 3.4.0), libx11-6, libxext6, libxfixes3, libsystemd0 (>= 240), libayatana-appindicator3-1
Recommends: xwayland
Description: Animated low-poly spectator for the Linux desktop
 A click-through 3D companion for X11 and XWayland. Requires SSE4.1.
 Includes the model Umarell lavori in corso by Mastrotrio (CC BY 4.0).
CONTROL
pkg="umarell_${version}_amd64.deb"
dpkg-deb --root-owner-group -Zxz --build "$root" "packages/$pkg"
(cd packages && sha256sum "$pkg" > SHA256SUMS)
