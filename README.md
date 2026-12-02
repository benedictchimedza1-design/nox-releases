# @manyambastudios/nox

Cross-platform CLI (`nox`) for diagnostics, tenant inspection, and remote NOX OmniRoute execution across macOS, Linux, Alpine Linux (musl), and Windows.

## Install

### npm
```bash
npm install -g @manyambastudios/nox
```

### Bun
```bash
bun install -g @manyambastudios/nox
```

### Standalone Binary (No Node.js, Bun, or Git required)
```bash
curl -fsSL https://raw.githubusercontent.com/benedictchimedza1-design/nox-releases/main/install.sh | bash
```

On Alpine Linux (`sh` / `ash`):
```sh
curl -fsSL https://raw.githubusercontent.com/benedictchimedza1-design/nox-releases/main/install.sh | sh
```

## Quick Start

```bash
NO_COLOR=1 nox doctor
nox doctor --url=https://your-nox-server.com --json
nox run workspace "Summarize repository status" --url=https://your-nox-server.com
```
