#!/bin/sh
set -eu

# Compile Oracle MySQL separately; do not replace it with MariaDB.
ref=14f6f5119f993f74a8514352108d9337182d5be5
version=8.4.13.1
out=${1:-/out}
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
jobs=${BUILD_JOBS:-2}
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
    ca-certificates git build-essential cmake ninja-build bison pkg-config \
    libssl-dev libncurses-dev libtirpc-dev libaio-dev libudev-dev libnuma-dev \
    libkrb5-dev libsasl2-dev zlib1g-dev libprotobuf-dev protobuf-compiler perl
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git init "$work/source"
git -C "$work/source" remote add origin https://github.com/mysql/mysql-server.git
git -C "$work/source" fetch --depth=1 origin "$ref"
git -C "$work/source" checkout --detach FETCH_HEAD
[ "$(git -C "$work/source" rev-parse HEAD)" = "$ref" ]
sh "$here/verify-mysql-version.sh" "$version" "$work/source/MYSQL_VERSION"
cmake -S "$work/source" -B "$work/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/opt/webox-mysql \
    -DWITH_SSL=system -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF
cmake --build "$work/build" --parallel "$jobs"
DESTDIR="$work/stage" cmake --install "$work/build"
prefix="$work/stage/opt/webox-mysql"
sh "$here/verify-mysql-version.sh" "$version" "$work/source/MYSQL_VERSION" "$prefix/bin"
mkdir -p "$out"
tar -C "$work/stage/opt" -czf "$out/mysql-$version-linux-$(uname -m).tar.gz" webox-mysql
printf '%s\t%s\n' "$ref" "$version" > "$out/mysql-source-version.tsv"
dpkg-query -W > "$out/mysql-build-environment.txt"
