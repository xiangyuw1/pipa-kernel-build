#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/dist/ksu"
case "${1:-}" in stock|konabess) ;; *) echo 'Usage: bash pack-ksu.sh stock|konabess' >&2; exit 2;; esac
p="$PWD/../$1"
(cd "$p" && sha256sum -c SHA256SUMS)
export PATH="$HOME/magiskboot:$PATH"
./ksud-x86_64-unknown-linux-musl boot-patch -b "$p/boot.img" -m "$p/kernelsu-lkm-pipa-6.18.ko" -i "$PWD/ksuinit-aarch64" -o "$PWD" --out-name "boot-$1-ksu.img"
sha256sum "boot-$1-ksu.img" > "boot-$1-ksu.img.sha256"
