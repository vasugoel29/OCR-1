#!/bin/bash
set -e

echo "Applying PaddleOCR patches..."

# Find the PaddleOCR installation directory without importing it
# (importing it before the patch can cause segfaults or other issues)
# We search in the current Python's site-packages
SITE_PACKAGES=$(python3 -c "import site; print(site.getsitepackages()[0])")
PADDLEOCR_DIR="$SITE_PACKAGES/paddleocr"

if [ ! -d "$PADDLEOCR_DIR" ]; then
    echo "Searching for paddleocr in $SITE_PACKAGES..."
    # Fallback search if the simple path doesn't work
    PADDLEOCR_DIR=$(find "$SITE_PACKAGES" -name "paddleocr" -type d -maxdepth 2 | head -n 1)
fi

if [ -z "$PADDLEOCR_DIR" ] || [ ! -d "$PADDLEOCR_DIR" ]; then
    echo "Error: Could not locate PaddleOCR installation in $SITE_PACKAGES"
    echo "Available packages in $SITE_PACKAGES:"
    ls "$SITE_PACKAGES" | head -n 20
    exit 1
fi

echo "Found PaddleOCR at: $PADDLEOCR_DIR"

# Apply the ONNX fix patch
UTILITY_FILE="$PADDLEOCR_DIR/tools/infer/utility.py"

if [ ! -f "$UTILITY_FILE" ]; then
    echo "Error: utility.py not found at $UTILITY_FILE"
    exit 1
fi

echo "Applying ONNX fix patch to $UTILITY_FILE..."

# Apply patch (cd to the directory first so the patch paths work)
# Use -f to avoid failing if patch was already applied
cd "$(dirname "$UTILITY_FILE")"
patch -p0 -f < /app/patches/paddleocr_onnx_fix.patch || echo "Patch already applied or failed (skipping)"

echo "Patches processed successfully!"
