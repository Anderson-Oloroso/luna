# `database/` — Capa de Base de Datos PostgreSQL 16 (`luna`)

Scripts SQL nativos de PostgreSQL 16 separados por responsabilidad (**DDL / DML / DQL**), alineados 1:1 con el modelo de datos definido en [`docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md) y [`apps/api/prisma/schema.prisma`](../apps/api/prisma/schema.prisma).

---

## Estructura de carpetas

```text
database/
├── README.md              # Guía de arquitectura SQL, ejecución y verificación
├── ddl/
│   └── 01_schema.sql      # Enums, 11 tablas normalizadas, FKs, constraints, índices y GIN tsvector
├── dml/
│   └── 02_seed.sql        # Datos semilla idempotentes (2 workspaces, 5 usuarios, DMs, hilos, reacciones)
└── dql/
    └── 03_verify.sql      # Consultas de verificación de conteos, invariantes (INV-01..INV-08) y FTS
```

---

## Integración automática con Docker Compose

El servicio `postgres` (`postgres:16-alpine`) declarado en [`docker-compose.yml`](../docker-compose.yml) conecta esta carpeta directamente mediante volúmenes de solo lectura:

1. `/docker-entrypoint-initdb.d/01_schema.sql` ← `./database/ddl/01_schema.sql`
2. `/docker-entrypoint-initdb.d/02_seed.sql` ← `./database/dml/02_seed.sql`
3. `/opt/luna/database/dql/03_verify.sql` ← `./database/dql/03_verify.sql`

> **Nota sobre idempotencia e inicialización:** En PostgreSQL oficial, `/docker-entrypoint-initdb.d/` solo se ejecuta cuando el volumen `luna_pg_data` se crea por primera vez. Tanto `01_schema.sql` como `02_seed.sql` están escritos de forma idempotente (`IF NOT EXISTS`, `ON CONFLICT DO NOTHING`) para poder re-ejecutarse manualmente en cualquier momento sin duplicar registros.

---

## Diagrama Entidad-Relación

El modelo completo de 11 tablas está documentado visualmente en [`docs/diagrams/luna-erd.svg`](../docs/diagrams/luna-erd.svg).

---

## Comandos rápidos de verificación

```bash
# 1. Levantar infraestructura Docker (PostgreSQL 16 + Redis 7 + Mailpit) en la red luna_net
docker compose up -d postgres redis mailpit

# 2. Ejecutar manualmente DDL y DML (si el volumen ya existía)
docker compose exec -T postgres psql -U luna -d luna_db -f /docker-entrypoint-initdb.d/01_schema.sql
docker compose exec -T postgres psql -U luna -d luna_db -f /docker-entrypoint-initdb.d/02_seed.sql

# 3. Ejecutar batería de consultas de verificación (conteos, invariantes y Full-Text Search)
docker compose exec -T postgres psql -U luna -d luna_db -f /opt/luna/database/dql/03_verify.sql
```
