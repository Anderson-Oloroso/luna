#!/usr/bin/env bash
set -euo pipefail

echo "[luna] 1/3 Verificando tipado y compilación del monorepo..."
pnpm -r typecheck
pnpm -r build

echo "[luna] 2/3 Verificando salud de PostgreSQL y Redis vía API..."
curl -fsS http://localhost:3000/api/v1/health

echo "[luna] 3/3 Ejecutando consultas de verificación SQL (03_verify.sql)..."
docker compose exec -T postgres psql -U "${POSTGRES_USER:-luna}" -d "${POSTGRES_DB:-luna_db}" -f /opt/luna/database/dql/03_verify.sql

echo "[luna] Verificación Fase 0 completada correctamente."
