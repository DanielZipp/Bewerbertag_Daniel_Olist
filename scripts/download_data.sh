#!/usr/bin/env bash
# Downloads the Olist Brazilian E-Commerce dataset from Kaggle into ./data_raw
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATA_DIR="${PROJECT_ROOT}/data_raw"
DATASET="olistbr/brazilian-ecommerce"

# Load secrets from .env
if [[ -f "${PROJECT_ROOT}/.env" ]]; then
  set -a
  source "${PROJECT_ROOT}/.env"
  set +a
else
  echo "Error: .env not found in ${PROJECT_ROOT}" >&2
  exit 1
fi

if [[ -z "${KAGGLE_API_TOKEN:-}" ]]; then
  echo "Error: KAGGLE_API_TOKEN must be set in .env" >&2
  exit 1
fi

if ! command -v uv >/dev/null 2>&1; then
  echo "Error: uv not found. Install: curl -LsSf https://astral.sh/uv/install.sh | sh" >&2
  exit 1
fi

mkdir -p "${DATA_DIR}"
echo "Downloading ${DATASET} into ${DATA_DIR} ..."
uv run --project "${PROJECT_ROOT}" kaggle datasets download "${DATASET}" -p "${DATA_DIR}" --unzip

echo "Done. Files:"
ls -lh "${DATA_DIR}"
