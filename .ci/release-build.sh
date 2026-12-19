#!/usr/bin/env bash
# The files of a cmxr release, made by the release run (`ccid release build`; the tests ran on the commit): the three programs as
# static x86_64 Linux binaries (musl, linked by the toolchain's own rust-lld), named <program>-v<version>-x86_64-unknown-linux-musl:
#   cmxrd       the D-Bus daemon over pw-dump, pw-link and wpctl
#   cmxrctl     the operator command line
#   cmxr-tray   the StatusNotifier tray
# The crate has no C dependency: PipeWire is reached by starting the host's own tools by name (pw-dump, pw-link, wpctl, pactl), so a
# consumer puts those on the daemon's PATH. The version and the output directory come from the release run; promotion adds SHA256SUMS.
set -euo pipefail
: "${CCID_RELEASE_DIR:?run by ccid release build}"
: "${CCID_RELEASE_VERSION:?run by ccid release build}"
target=x86_64-unknown-linux-musl
programs=(cmxrd cmxrctl cmxr-tray)
root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$root" archive HEAD | tar -x -C "$work"
cd "$work"
export CARGO_TARGET_DIR="$work/target"

sysroot=$(rustc --print sysroot)
host=$(rustc -vV | sed -n 's/^host: //p')
cargo_home=${CARGO_HOME:-$HOME/.cargo}
# Build paths end up in panic messages: map every local prefix to a neutral one, so the binaries name no machine.
remap=(--remap-path-prefix="$work=/src" --remap-path-prefix="$sysroot=/rustc")
for src in "$cargo_home"/registry/src/*/ "$cargo_home"/git/checkouts/; do
  [ -d "$src" ] && remap+=(--remap-path-prefix="${src%/}=/cargo")
done
export CARGO_TARGET_X86_64_UNKNOWN_LINUX_MUSL_LINKER="$sysroot/lib/rustlib/$host/bin/rust-lld"
export CARGO_TARGET_X86_64_UNKNOWN_LINUX_MUSL_RUSTFLAGS="-C linker-flavor=ld.lld -C target-feature=+crt-static -C strip=symbols ${remap[*]}"
cargo build --locked --release --target "$target" --bins

for program in "${programs[@]}"; do
  out="$CCID_RELEASE_DIR/$program-v${CCID_RELEASE_VERSION}-$target"
  install -m 0755 "$CARGO_TARGET_DIR/$target/release/$program" "$out"
  # Each release file must be a static binary that runs anywhere and names no build path.
  kind=$(file -b "$out")
  grep -q 'static' <<< "$kind" || { echo "$program is not statically linked: $kind" >&2; exit 1; }
  if grep -a -q -E "$work|$cargo_home|$sysroot" "$out"; then echo "a build path is left in $program" >&2; exit 1; fi
done
# The version the crate declares must be the one released: cmxrctl answers it without a session bus.
[ "$(env -i "$CCID_RELEASE_DIR/cmxrctl-v${CCID_RELEASE_VERSION}-$target" --version)" = "cmxrctl $CCID_RELEASE_VERSION" ] || { echo "cmxrctl --version does not name $CCID_RELEASE_VERSION" >&2; exit 1; }
