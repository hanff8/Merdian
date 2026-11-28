#!/usr/bin/env bash
set -euo pipefail

# gomobile v0.1.12 starts gobind with a stripped environment (only GOOS and
# CGO_ENABLED), which drops GOPATH/GOMODCACHE and fails with
# "unable to import bind". Patch a writable copy and reinstall the tools.
GOMOBILE_VERSION="${GOMOBILE_VERSION:-v0.1.12}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GOPATH="$(go env GOPATH)"
MOD_DIR="${GOPATH}/pkg/mod/github.com/sagernet/gomobile@${GOMOBILE_VERSION}"
PATCH_DIR="${RUNNER_TEMP:-/tmp}/gomobile-patched"

if [[ ! -d "${MOD_DIR}" ]]; then
  echo "==> Downloading gomobile ${GOMOBILE_VERSION}..."
  (cd "${ROOT_DIR}/core" && go mod download "github.com/sagernet/gomobile@${GOMOBILE_VERSION}")
fi

echo "==> Patching gomobile ${GOMOBILE_VERSION} in ${PATCH_DIR}..."
rm -rf "${PATCH_DIR}"
mkdir -p "$(dirname "${PATCH_DIR}")"
cp -R "${MOD_DIR}" "${PATCH_DIR}"
chmod -R u+w "${PATCH_DIR}"

python3 - "${PATCH_DIR}" <<'PY'
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
files = [
    root / "cmd/gomobile/bind_androidapp.go",
    root / "cmd/gomobile/bind_iosapp.go",
]
for path in files:
    text = path.read_text(encoding="utf-8")
    old = 'cmd.Env = append(cmd.Env, "GOOS='
    new = 'cmd.Env = append(os.Environ(), "GOOS='
    if old not in text:
        raise SystemExit(f"expected gomobile env pattern not found in {path}")
    path.write_text(text.replace(old, new), encoding="utf-8")
    print(f"patched {path}")
PY

(
  cd "${PATCH_DIR}"
  go install ./cmd/gomobile ./cmd/gobind
)

export PATH="${GOPATH}/bin:${PATH}"
echo "==> Installed patched gomobile at $(command -v gomobile)"
