#!/usr/bin/env bash
# Prepare a Debian 13 amd64 build tree. Never install packages as root.
set -euo pipefail
cd "$(dirname "$0")"
[[ $(dpkg --print-architecture) == amd64 ]] || { echo "Expected amd64 host" >&2; exit 1; }
for tool in git python3 dpkg-deb make clang-20 ld.lld-20 llvm-nm-20 flex bison bc \
            pahole openssl mkbootimg unpack_bootimg modinfo; do
  command -v "$tool" >/dev/null || { echo "Missing $tool. See out-pipa/README.md" >&2; exit 1; }
done
if [[ ! -f external-drivers/camera/Kbuild ]]; then
  git submodule update --init --recursive
fi

mkdir -p deps reference
work=$(mktemp -d "$PWD/deps/setup.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
base=https://github.com/mengguizzz/xiaomi-pipa-mainline-android_ack6.12.x/releases/download/Developer
while read -r digest path; do
  if [[ ! -f $path ]]; then
    name=${path##*/}
    if [[ -n ${PIPA_INPUTS:-} ]]; then
      cp -- "$PIPA_INPUTS/$path" "$work/$name"
    elif [[ $path == reference/* ]]; then
      curl -fL --retry 3 --output "$work/$name" "$base/$name"
    else
      version=${name#*_}
      version=${version%_*}
      (cd "$work" && apt-get download "${name%%_*}=${version//%3a/:}")
    fi
    echo "$digest  $work/$name" | sha256sum -c -
    mv "$work/$name" "$path"
  fi
done < inputs.sha256
sha256sum -c inputs.sha256

while read -r digest path; do
  if [[ $path == deps/*.deb ]]; then
    dpkg-deb -x "$path" deps/root
  fi
done < inputs.sha256
source ./env.sh
rustc --version
bindgen --version
mkfs.erofs -V
test -f "$LIBCLANG_PATH"
test -d "$RUST_LIB_SRC/core"

# The offsets apply only to the verified Developer boot image.
unpack_bootimg --boot_img reference/boot.img --out "$work/boot" >/dev/null
python3 - "$work/boot/kernel" <<'PY'
from pathlib import Path
import hashlib
import sys
import zlib

image = zlib.decompress(Path(sys.argv[1]).read_bytes(), 31)
for row in Path('firmware.tsv').read_text().splitlines():
    start, size, digest, name = row.split()
    path = Path(name)
    data = image[int(start):int(start) + int(size)]
    if hashlib.sha256(data).hexdigest() != digest:
        sys.exit(f'Firmware checksum mismatch for {name}')
    if path.exists():
        if path.read_bytes() != data:
            sys.exit(f'Local firmware differs, refusing to replace {name}')
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    print(f'{name}: OK')
PY
echo "Ready. Run bash out-pipa/build.sh from the kernel root."
