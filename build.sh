#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Otoshi Mono — Full Local Build Script
# Mirrors the CI pipeline in .github/workflows/build.yml
# =============================================================================

FAMILIES=("OtoshiMono" "OtoshiTerm")

# -----------------------------------------------------------------------------
# Stage 0: Install dependencies
# -----------------------------------------------------------------------------
echo "=== Stage 0: Installing dependencies ==="

# System dependencies (ttfautohint for hinting, jq for JSON, Docker for NerdFont)
if command -v brew &>/dev/null; then
  brew install ttfautohint jq
elif command -v apt &>/dev/null; then
  sudo apt update
  sudo apt install -y --no-install-recommends ttfautohint jq
else
  echo "WARNING: Could not detect package manager. Ensure ttfautohint and jq are installed."
fi

# Node.js dependencies
npm ci

# -----------------------------------------------------------------------------
# Stage 1: Build hinted TTF fonts
# -----------------------------------------------------------------------------
echo ""
echo "=== Stage 1: Building TTF fonts ==="
for family in "${FAMILIES[@]}"; do
  echo "  -> Building TTF for ${family}..."
  npm run build -- "ttf::${family}"
done

# -----------------------------------------------------------------------------
# Stage 2: Build WOFF2 fonts
# -----------------------------------------------------------------------------
echo ""
echo "=== Stage 2: Building WOFF2 fonts ==="
for family in "${FAMILIES[@]}"; do
  echo "  -> Building WOFF2 for ${family}..."
  npm run build -- "woff2::${family}"
done

# -----------------------------------------------------------------------------
# Stage 3: Build webfonts (WOFF2 + CSS)
# -----------------------------------------------------------------------------
echo ""
echo "=== Stage 3: Building webfonts ==="
for family in "${FAMILIES[@]}"; do
  echo "  -> Building webfonts for ${family}..."
  npm run build -- "webfont::${family}"
done

# -----------------------------------------------------------------------------
# Stage 4: Patch fonts with NerdFonts
# -----------------------------------------------------------------------------
echo ""
echo "=== Stage 4: Patching fonts with NerdFonts ==="

if ! command -v docker &>/dev/null; then
  echo "ERROR: Docker is required for NerdFont patching but was not found."
  echo "Skipping NerdFont patching."
else
  for family in "${FAMILIES[@]}"; do
    echo "  -> Patching hinted TTF for ${family}..."

    nf_input="nf-input/${family}"
    nf_output="dist-nerdfont/${family}"
    mkdir -p "${nf_input}" "${nf_output}"

    # Copy hinted TTF files into a flat input directory for the patcher
    find "dist/${family}/TTF/" -name '*.ttf' -type f -exec cp {} "${nf_input}/" \;

    if [ "$(ls -A "${nf_input}/")" ]; then
      docker run --rm \
        -v "${PWD}/${nf_input}:/in:Z" \
        -v "${PWD}/${nf_output}:/out:Z" \
        nerdfonts/patcher \
        --complete --careful
    else
      echo "  No hinted TTF files found for ${family}, skipping."
    fi
  done
fi

# -----------------------------------------------------------------------------
# Done
# -----------------------------------------------------------------------------
echo ""
echo "=== Build complete ==="
echo "Outputs:"
for family in "${FAMILIES[@]}"; do
  echo "  dist/${family}/TTF-Unhinted/  — Unhinted TTF"
  echo "  dist/${family}/TTF/           — Hinted TTF"
  echo "  dist/${family}/WOFF2/         — WOFF2"
  echo "  dist/${family}/               — Webfonts (WOFF2 + CSS)"
done
if command -v docker &>/dev/null; then
  for family in "${FAMILIES[@]}"; do
    echo "  dist-nerdfont/${family}/      — NerdFont patched"
  done
fi
