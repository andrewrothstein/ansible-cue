#!/usr/bin/env sh
set -e
APP=cue
GHUSER=cue-lang
MIRROR=https://github.com/${GHUSER}/${APP}/releases/download
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT

fetch() {
    curl -fsSL --proto '=https' --tlsv1.2 -o "$2" "$1"
}

# upstream stopped publishing checksums.txt as of v0.15.0;
# when it is absent the archives themselves are downloaded and hashed
dl() {
    local ver="$1"
    local lchecksums="$2"
    local os="$3"
    local arch="$4"
    local archive_type="${5:-tar.gz}"
    local platform="${os}_${arch}"
    local file="${APP}_v${ver}_${platform}.${archive_type}"
    local url="$MIRROR/v$ver/$file"
    local sum

    if [ -n "$lchecksums" ];
    then
        sum=$(awk -v f="$file" '$2 == f || $2 == "*" f {print $1}' "$lchecksums")
    else
        if ! fetch "$url" "$DIR/$file";
        then
            echo "failed to download $url" >&2
            exit 1
        fi
        sum=$(sha256sum "$DIR/$file" | awk '{print $1}')
        rm -f "$DIR/$file"
    fi
    if ! printf '%s' "$sum" | grep -Eq '^[0-9a-f]{64}$';
    then
        echo "missing or bad sha256 for $url: '$sum'" >&2
        exit 1
    fi
    printf "    # %s\n" "$url"
    printf "    %s: sha256:%s\n" "$platform" "$sum"
}

dl_ver() {
    local ver="$1"
    # https://github.com/cue-lang/cue/releases/download/v0.4.0/checksums.txt
    local url="$MIRROR/v$ver/checksums.txt"
    local lchecksums="$DIR/${APP}_${ver}_checksums.txt"
    if fetch "$url" "$lchecksums" 2>/dev/null;
    then
        printf "  # %s\n" "$url"
    else
        echo "no checksums.txt for v$ver; hashing downloaded archives" >&2
        lchecksums=""
    fi
    printf "  '%s':\n" "$ver"

    dl "$ver" "$lchecksums" darwin amd64
    dl "$ver" "$lchecksums" darwin arm64
    dl "$ver" "$lchecksums" linux amd64
    dl "$ver" "$lchecksums" linux arm64
    dl "$ver" "$lchecksums" windows amd64 zip
    dl "$ver" "$lchecksums" windows arm64 zip
}

for v in "${@:-0.18.0}"
do
    dl_ver "$v"
done
