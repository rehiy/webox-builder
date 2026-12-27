#!/bin/sh
set -eu

expected=${1:?Expected four-part release version}
metadata=${2:?MYSQL_VERSION source metadata}
bindir=${3:-}

# The fourth component identifies the source/package update. Runtime
# binaries may report the three-part server version.
actual=$(awk -F= '
    /^MYSQL_VERSION_MAJOR=/ { major=$2 }
    /^MYSQL_VERSION_MINOR=/ { minor=$2 }
    /^MYSQL_VERSION_PATCH=/ { patch=$2 }
    /^MYSQL_VERSION_UPDATE=/ { update=$2 }
    END {
        if (major !~ /^[0-9]+$/ || minor !~ /^[0-9]+$/ ||
            patch !~ /^[0-9]+$/ || update !~ /^[0-9]+$/) exit 1
        printf "%s.%s.%s.%s", major, minor, patch, update
    }
' "$metadata")
[ "$actual" = "$expected" ] || {
    echo "MySQL source version mismatch: expected $expected, got $actual" >&2
    exit 1
}
[ -n "$bindir" ] || exit 0
runtime=${expected%.*}
for binary in mysqld mysql; do
    output=$("$bindir/$binary" --version)
    printf '%s\n' "$output"
    # Match complete version tokens, allowing only the verified three- or four-part release.
    printf '%s\n' "$output" | awk -v base="$runtime" -v full="$expected" '
        {
            for (i=1; i<=NF; i++) {
                token=$i
                sub(/-.*/, "", token)
                if (token == base || token == full) found=1
            }
        }
        END { exit !found }
    ' || {
        echo "$binary version mismatch: expected $runtime or $expected" >&2
        exit 1
    }
done
