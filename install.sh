#!/bin/sh
# NOX CLI Standalone Binary Installer
# Works with both `curl -fsSL <url>/install.sh | bash` and POSIX `sh` (Alpine/ash, zsh, dash).
# Override defaults with NOX_VERSION (e.g. v0.3.0), NOX_INSTALL_DIR, or NOX_RELEASE_REPO.

set -eu

NOX_RELEASE_REPO="${NOX_RELEASE_REPO:-benedictchimedza1-design/nox-releases}"
NOX_VERSION="${NOX_VERSION:-latest}"

log() {
  printf '[nox-install] %s\n' "$*"
}

fail() {
  printf '[nox-install] ERROR: %s\n' "$*" >&2
  exit 1
}

download_file() {
  url="$1"
  dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$dest"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$dest" "$url"
  else
    fail "Neither curl nor wget is installed. Install one or use: npm install -g @manyambastudios/nox"
  fi
}

verify_sha256() {
  file="$1"
  expected="$2"
  if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum "$file" | awk '{print $1}')"
  elif command -v shasum >/dev/null 2>&1; then
    actual="$(shasum -a 256 "$file" | awk '{print $1}')"
  elif command -v openssl >/dev/null 2>&1; then
    actual="$(openssl dgst -sha256 "$file" | awk '{print $NF}')"
  else
    log "Warning: sha256sum/shasum not found; skipping checksum verification."
    return 0
  fi

  if [ "$actual" != "$expected" ]; then
    fail "Checksum mismatch for $file (expected $expected, got $actual)"
  fi
}

detect_asset() {
  raw_os="$(uname -s)"
  raw_arch="$(uname -m)"

  case "$raw_os" in
    Linux|linux)
      os="linux"
      ;;
    Darwin|darwin)
      os="darwin"
      ;;
    *)
      fail "Unsupported OS '$raw_os' for install.sh. On Windows, run: npm install -g @manyambastudios/nox"
      ;;
  esac

  case "$raw_arch" in
    x86_64|amd64)
      arch="x64"
      ;;
    arm64|aarch64)
      arch="arm64"
      ;;
    *)
      fail "Unsupported CPU architecture '$raw_arch'. Supported: x86_64/amd64, arm64/aarch64."
      ;;
  esac

  suffix=""
  if [ "$os" = "linux" ]; then
    if [ -f /etc/alpine-release ]; then
      suffix="-musl"
    elif command -v ldd >/dev/null 2>&1; then
      if ldd --version 2>&1 | grep -qi musl; then
        suffix="-musl"
      fi
    fi
  fi

  printf 'nox-%s-%s%s' "$os" "$arch" "$suffix"
}

choose_install_dir() {
  if [ -n "${NOX_INSTALL_DIR:-}" ]; then
    printf '%s' "$NOX_INSTALL_DIR"
    return 0
  fi
  if [ -d /usr/local/bin ] && [ -w /usr/local/bin ]; then
    printf '/usr/local/bin'
    return 0
  fi
  printf '%s/.local/bin' "$HOME"
}

main() {
  asset_name="$(detect_asset)"
  install_dir="$(choose_install_dir)"
  dest_bin="$install_dir/nox"

  if [ "$NOX_VERSION" = "latest" ]; then
    base_url="https://github.com/${NOX_RELEASE_REPO}/releases/latest/download"
    raw_ref="main"
  else
    case "$NOX_VERSION" in
      v*) tag="$NOX_VERSION" ;;
      *) tag="v$NOX_VERSION" ;;
    esac
    base_url="https://github.com/${NOX_RELEASE_REPO}/releases/download/${tag}"
    raw_ref="$tag"
  fi

  tmp_dir="$(mktemp -d)"
  trap 'rm -rf "$tmp_dir"' EXIT INT TERM

  log "Detected target: ${asset_name}"
  log "Downloading ${asset_name} from ${base_url}..."

  installed_mode="binary"
  if download_file "${base_url}/${asset_name}" "${tmp_dir}/${asset_name}" 2>/dev/null; then
    if download_file "${base_url}/checksums.txt" "${tmp_dir}/checksums.txt" 2>/dev/null; then
      expected_sha="$(awk -v target="$asset_name" '$2 == target {print $1}' "${tmp_dir}/checksums.txt" | head -n 1)"
      if [ -n "$expected_sha" ]; then
        verify_sha256 "${tmp_dir}/${asset_name}" "$expected_sha"
        log "SHA-256 checksum verified."
      fi
    fi
  else
    log "No prebuilt GitHub Release asset found at ${base_url}/${asset_name} (HTTP 404)."
    bundle_url="https://raw.githubusercontent.com/${NOX_RELEASE_REPO}/${raw_ref}/dist/nox.mjs"
    if command -v node >/dev/null 2>&1 && download_file "$bundle_url" "${tmp_dir}/${asset_name}" 2>/dev/null; then
      installed_mode="node-bundle"
      log "Node.js detected ($(node -v)); falling back to compiled CLI bundle from ${raw_ref}/dist/nox.mjs."
    else
      fail "Release asset ${asset_name} was not found (404). Publish a release tag (e.g. v0.3.0) with compiled binaries to https://github.com/${NOX_RELEASE_REPO}/releases or install Node.js 18+ and run: npm install -g @manyambastudios/nox"
    fi
  fi

  mkdir -p "$install_dir"
  chmod 755 "${tmp_dir}/${asset_name}"
  mv "${tmp_dir}/${asset_name}" "$dest_bin"

  log "Installed nox (${installed_mode}) to ${dest_bin}"
  log "Running NO_COLOR=1 nox doctor..."
  NO_COLOR=1 "$dest_bin" doctor

  existing_nox="$(command -v nox 2>/dev/null || true)"
  if [ -n "$existing_nox" ] && [ "$existing_nox" != "$dest_bin" ]; then
    printf '\n'
    log "WARNING: Another 'nox' binary exists earlier in PATH at: ${existing_nox}"
    log "Remove it or refresh your shell hash (hash -r) so 'nox' runs ${dest_bin}."
  fi

  case ":$PATH:" in
    *":${install_dir}:"*)
      log "Done! Run 'hash -r && nox help' from anywhere."
      ;;
    *)
      printf '\n'
      log "${install_dir} is not currently in your PATH."
      log "Add it to your shell profile (~/.bashrc, ~/.zshrc, or ~/.profile):"
      printf '  export PATH="%s:$PATH"\n' "$install_dir"
      ;;
  esac
}

main "$@"
