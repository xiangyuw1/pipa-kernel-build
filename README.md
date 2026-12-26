# Pipa GPU profiles

Run one build at a time from the kernel root. Both profiles share the
kernel build directory and module staging area.

| Command | GPU table | Output directory |
| --- | --- | --- |
| `bash out-pipa/build.sh` | Stock speed bins | `out-pipa/dist/stock/` |
| `GPU_PROFILE=konabess bash out-pipa/build.sh` | 683 / 610 / 510 / 410 / 335 MHz | `out-pipa/dist/konabess/` |

Each build produces two boot images in the selected directory. Use
`boot.img` for the original ramdisk or `boot-ksu.img` for KernelSU LKM.
Both use the same kernel and the same companion vendor images. Packaging
checks the patched kernel and signed module byte-for-byte and includes
both images in `SHA256SUMS`.

Install [KernelSU ksud](https://github.com/tiann/KernelSU/releases/tag/v3.3.2)
(`ksud-x86_64-unknown-linux-musl`, tested with v3.3.2) as
`~/.local/bin/ksud` and place the Linux host build of `magiskboot` in
`~/magiskboot/magiskboot`. Both tools can also be on PATH. Make both
executable. The build uses the ARM64 init bundled with ksud.

Use `GPU_PROFILE=stock` to override an exported profile. Each build replaces
the selected output directory and verifies the packaged images. The GPU
table lives in the DTB inside `vendor_boot.img`. The optional KonaBess
profile changes RPMh votes and DDR settings for bins 0 through 3. Its
stability depends on the individual device.

## Prepare a checkout

The kernel, `pipa-kernel-build.git` and `pipa-external-drivers.git` use
sibling URLs. Clone the kernel with `--recurse-submodules`. The kernel
pins this repository at `out-pipa`, which pins the camera and Codec2 sources at
`external-drivers`. Commit changes from the innermost repository outwards.

HDR KernelSU packages are built separately in the sibling `pipa-hdr`
repository. Keep the standalone decoder and stock Composer inputs in
`out-pipa/codec-build/`; module ZIPs now go to `pipa-hdr/dist/`. See
[HDR integration](external-drivers/docs/HDR.md) for the migration map.

Use a Debian 13 amd64 host with LLVM 20 available from the configured
APT repositories. Install the host tools before working offline.

```bash
sudo apt-get install build-essential git curl python3 bc bison flex libssl-dev \
  libelf-dev libdw-dev libclang1-20 clang-20 lld-20 llvm-20 pahole kmod \
  mkbootimg cpio rsync zstd liblz4-1 liblzma5 libdeflate0 libzstd1
bash out-pipa/setup.sh
```

Setup downloads pinned Debian packages into `deps/` using APT and
[Developer release images](https://github.com/mengguizzz/xiaomi-pipa-mainline-android_ack6.12.x/releases/tag/Developer)
into `reference/`. It verifies SHA256 before extracting the tools and
seven built-in firmware files. The offsets in `firmware.tsv` apply only
to that release's decompressed kernel. If an exact package or release
has disappeared, set `PIPA_INPUTS` to an absolute offline inputs directory
containing the files in `inputs.sha256`. No system packages are installed
by the script.

## Local backup and restore

From a clean, fully initialized checkout, choose a new backup directory
outside the kernel tree. Keep the three bare repositories together.
Use the restore script only with a trusted backup because it enables
local submodule cloning for one command.

```bash
bash out-pipa/backup.sh ~/projects/pipa-offline
bash ~/projects/pipa-offline/restore.sh ~/projects/pipa-restored
```

The snapshot includes committed history reachable from each checked-out
revision, the seven Debian packages and three reference images. Host
tools, generated outputs and signing keys are excluded. Keep existing
signing keys separately if you need modules for an already built kernel.
A fresh build generates a new key. Build the kernel and modules together.

For a DTB-only build in an already configured tree, select either target.

```bash
source out-pipa/env.sh
make O=out-pipa/dev qcom/sm8250-xiaomi-pipa.dtb
make O=out-pipa/dev qcom/sm8250-xiaomi-pipa-konabess.dtb
```

## Optional KernelSU repack with a separate init

The normal build already produces `boot-ksu.img`. To repack an existing build
with a specific ARM64 init, place the host executable
`ksud-x86_64-unknown-linux-musl` and `ksuinit-aarch64` in `out-pipa/dist/ksu/`.
Make magiskboot available on PATH or in `~/magiskboot/`.

From the kernel root, run `bash out-pipa/pack-ksu.sh stock` or
`bash out-pipa/pack-ksu.sh konabess`. The script checks the selected profile's
SHA256SUMS, then writes `boot-<profile>-ksu.img` and its checksum in
`out-pipa/dist/ksu/`. Keep the binaries and images local.
