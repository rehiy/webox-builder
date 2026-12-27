#!/bin/sh
set -eu

# Run inside the Alpine 3.25 builder container as root.
ref=92e20496b4f94c8f52c2e6747e2a93b472acf5d4
component=${1:?Pass a component from components.tsv}
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

expected=$(awk -F '\t' -v c="$component" '$1 == c { print $2 ":" $3 }' "$here/components.tsv")
if [ -z "$expected" ]; then
    echo "Unknown build component: $component" >&2
    exit 1
fi
grep -q '^3\.25\.' /etc/alpine-release
apk add --no-cache alpine-sdk git ca-certificates
adduser -D builder
addgroup builder abuild
su builder -c 'abuild-keygen -a -n'
cp /home/builder/.config/abuild/*.pub /etc/apk/keys/

# Use the exact Alpine-maintained source recipes, including checksums and patches.
su builder -c "git init /home/builder/aports && git -C /home/builder/aports remote add origin https://github.com/alpinelinux/aports.git && git -C /home/builder/aports fetch --depth=1 origin $ref && git -C /home/builder/aports checkout --detach FETCH_HEAD"
recipe="/home/builder/aports/$component"
actual=$(sed -n 's/^pkgver=//p' "$recipe/APKBUILD"):$(sed -n 's/^pkgrel=//p' "$recipe/APKBUILD")
[ "$actual" = "$expected" ] || { echo "Unexpected recipe version: $actual (expected $expected)" >&2; exit 1; }
if [ "$component" = main/mariadb ]; then
    # Avoid the rotating mirror redirect; the official archive has the
    # same SHA-512 checksum as the pinned Alpine recipe.
    grep -q 'https://mirror.mariadb.org/' "$recipe/APKBUILD"
    sed -i 's|https://mirror.mariadb.org/|https://archive.mariadb.org/|g' "$recipe/APKBUILD"
fi
if [ "$component" = community/php85-pecl-imagick ]; then
    # Extend the pinned recipe without changing upstream source checksums.
    cp "$here/patches/imagick-imagemagick-7.1.2-38.patch" "$recipe/"
    cat >> "$recipe/APKBUILD" <<'EOF'
source="$source imagick-imagemagick-7.1.2-38.patch"
sha512sums="$sha512sums
39b713878d4159fc281f3642e991026d578d53dde4229a0b4676d094d06ea52383736d565773e6f910d32d8de3d2c3e31398d0d62a1249b171e82bda2b7e3984  imagick-imagemagick-7.1.2-38.patch
"
EOF
fi
su builder -c "cd '$recipe' && REPODEST=/home/builder/packages abuild -r"
mkdir -p /out
cp -a /home/builder/packages/. /out/
cp /home/builder/.config/abuild/*.pub /out/
apk info -vv > /out/build-environment.txt
printf '%s\t%s\t%s\n' "$ref" "$component" "$actual" > /out/source-version.tsv
chmod -R a+rX /out
