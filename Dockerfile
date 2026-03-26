# Multi-stage Dockerfile for OCR Pipeline Service
# Optimized with uv for fast, reliable builds

# ============================================================================
# Stage 1: Builder
# ============================================================================
FROM python:3.11-slim AS builder

# Install system dependencies required for build
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

# Install uv (fast Python package manager)
COPY --from=ghcr.io/astral-sh/uv:0.10.2 /uv /uv/bin/uv
ENV PATH="/uv/bin:${PATH}"

WORKDIR /app

# Enable bytecode compilation
ENV UV_COMPILE_BYTECODE=1

# Copy only dependency files first for caching
COPY pyproject.toml uv.lock ./

# Install dependencies (without the project itself)
RUN uv sync --frozen --no-install-project --no-dev

# Copy the rest of the application
COPY ocr_pipeline/ ./ocr_pipeline/
COPY README.md config.yaml ./

# Install the project
RUN uv sync --frozen --no-dev

# Copy patches and scripts to apply them in the builder stage
COPY patches/ ./patches/
COPY scripts/ ./scripts/

# Apply PaddleOCR patches using uv run to ensure the virtual environment is used
RUN chmod +x ./scripts/apply-patches.sh && \
    uv run ./scripts/apply-patches.sh

# ============================================================================
# Stage 2: Runtime
# ============================================================================
FROM python:3.11-slim

# Install runtime system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    libgl1 \
    libglib2.0-0 \
    libgomp1 \
    patch \
    poppler-utils \
    && rm -rf /var/lib/apt/lists/*

# Create non-root user
RUN useradd -m -u 1000 ocruser

WORKDIR /app

# Copy the virtual environment from builder (now patched)
COPY --from=builder /app/.venv /app/.venv
ENV PATH="/app/.venv/bin:$PATH"

# Copy application files needed for runtime
COPY ocr_pipeline/ ./ocr_pipeline/
COPY config.yaml ./
COPY scripts/ ./scripts/

# Change ownership
RUN chown -R ocruser:ocruser /app

USER ocruser

EXPOSE 8000

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
    CMD python3 -c "import requests; requests.get('http://localhost:8000/docs', timeout=5)" || exit 1

ENV PYTHONUNBUFFERED=1
ENV PYTHONDONTWRITEBYTECODE=1

# Run the FastAPI server using the script defined in pyproject.toml
CMD ["ocr-pipeline-api"]
