#!/usr/bin/env bash
# Create a self-contained set of sibling Git repositories and cached inputs.
set -euo pipefail
umask 077
dest=$(realpath -m "${1:?Usage: bash out-pipa/backup.sh NEW_DIRECTORY}")
cd "$(dirname "$0")"
for repo in .. . external-drivers; do
  if [[ -n $(git -C "$repo" status --porcelain) ]]; then
    echo "Commit changes in $repo before taking a snapshot." >&2
    exit 1
  fi
done
sha256sum -c inputs.sha256
mkdir "$dest"
snapshot() {
  git clone --bare --single-branch --no-local --no-tags "$1" "$dest/$2.git"
  git -C "$dest/$2.git" remote remove origin
  git -C "$dest/$2.git" fsck --connectivity-only
}
snapshot external-drivers pipa-external-drivers
snapshot . pipa-kernel-build
snapshot .. pipa-mainline-ack6.18
mkdir -p "$dest/inputs/"{deps,reference}
while read -r digest path; do
  cp -- "$path" "$dest/inputs/$path"
done < inputs.sha256
(cd "$dest/inputs" && sha256sum -c -) < inputs.sha256
cat > "$dest/restore.sh" <<'RESTORE'
#!/usr/bin/env bash
set -euo pipefail
base=$(cd "$(dirname "$0")" && pwd)
target=${1:?Usage: bash restore.sh NEW_CHECKOUT}
git -c protocol.file.allow=always clone --no-hardlinks --recurse-submodules \
  "$base/pipa-mainline-ack6.18.git" "$target"
PIPA_INPUTS="$base/inputs" bash "$target/out-pipa/setup.sh"
RESTORE
chmod +x "$dest/restore.sh"
echo "Restore on a prepared host with bash $dest/restore.sh NEW_CHECKOUT"
