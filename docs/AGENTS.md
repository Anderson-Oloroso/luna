# AGENTS.md — Protocolo Operativo para Agentes de IA (`luna`)

> Este documento define las reglas obligatorias de trabajo para cualquier agente de codificación autónomo o asistido que opere sobre el repositorio de **luna**.

---

## 1. Orden obligatorio de lectura antes de escribir código

Antes de generar o modificar cualquier archivo, el agente DEBE consultar en `docs/`:
1. `docs/IA_CONTENT.md` — Para verificar invariantes (`INV-01`..`INV-09`) y confirmar que el cambio está dentro del alcance del MVP.
2. `docs/ARCHITECTURE.md` — Para respetar el esquema Prisma, los contratos REST y los eventos Socket.IO.
3. `docs/SECURITY.md` — Para aplicar los guards de autorización, validación Zod y políticas de tokens.
4. `docs/DECISIONS.md` — Para no introducir librerías o patrones ya descartados en los ADRs.
5. `docs/TASK.md` — Para trabajar exactamente sobre un ID de tarea (`T-XXX`) y cumplir su DoD.

---

## 2. Mapa canónico de directorios permitidos

El agente debe respetar estrictamente esta estructura y **nunca** crear carpetas arbitrarias fuera de ella:

```text
luna/
├── README.md            (Único archivo Markdown en la raíz)
├── docs/
│   ├── IA_CONTENT.md, ARCHITECTURE.md, STACK_TECH.md, SECURITY.md
│   ├── DECISIONS.md, TASK.md, AGENTS.md, SKILLS.md, ROADMAP.md
│   ├── diagrams/        (luna-erd.svg — diagrama ER PostgreSQL 16)
│   └── assets/brand/    (luna-logo.svg, luna-icon.svg, luna-logo.png)
├── database/            (README.md, ddl/01_schema.sql, dml/02_seed.sql, dql/03_verify.sql)
├── .env.example, .gitignore, .dockerignore, package.json, pnpm-workspace.yaml, turbo.json, tsconfig.base.json
├── docker-compose.yml, docker-compose.prod.yml
├── infra/               (caddy/Caddyfile, docker/api.Dockerfile, docker/web.Dockerfile, docker/nginx.conf)
├── packages/shared/     (types, schemas, markdown/parser, offline/outbox-queue, realtime/socket-client)
├── apps/api/            (prisma/, src/config|middlewares|modules|realtime|providers|utils, tests/)
├── apps/web/            (React 19 + Vite + Tailwind + Zustand + TanStack Query)
├── apps/desktop/        (Electron main.ts, preload.ts, electron-builder.yml -> envuelve apps/web)
├── apps/mobile/         (Expo SDK 52 + Expo Router + SecureStore -> consume @luna/shared)
└── scripts/             (sim-chat.ts, verify-mvp.sh)
```

---

## 3. Reglas de oro y prohibiciones absolutas (Guardrails)

### Qué DEBE hacer siempre el agente
* **Contratos primero:** Si una tarea añade o cambia un payload REST o evento Socket.IO, editar primero `packages/shared/src/schemas/` y `packages/shared/src/types/`.
* **Autorización explícita:** Toda ruta bajo `/workspaces/:wid/*` lleva `workspaceGuard`; toda ruta bajo `/conversations/:cid/*` y todo handler Socket.IO de conversación ejecuta `conversationGuard` / `assertConversationParticipant`.
* **Pruebas en el mismo PR/commit:** Ninguna funcionalidad en `apps/api` se considera terminada sin sus pruebas en `apps/api/tests/` (incluyendo al menos un caso negativo `401`/`403` por endpoint protegido).
* **TypeScript estricto:** Cero `any`, cero `@ts-ignore`, cero `eslint-disable` sin justificación escrita.

### Qué tiene PROHIBIDO hacer el agente
* **NO** implementar funcionalidades fuera de alcance (llamadas voz/video, E2EE, integraciones OAuth/S3/SendGrid externas obligatorias para local).
* **NO** introducir librerías fuera de `STACK_TECH.md` (por ejemplo: cambiar Prisma por TypeORM, Vitest por Jest, React por Vue o Electron por Tauri) sin un nuevo ADR aprobado.
* **NO** usar `dangerouslySetInnerHTML`, `innerHTML` ni interpolación de strings en SQL crudo (`$queryRawUnsafe`).
* **NO** guardar `accessToken` o `refreshToken` en `localStorage` en Web/Electron.
* **NO** reducir los umbrales de cobertura del 80% en `vitest.config.ts` ni borrar tests existentes para "hacer pasar" el pipeline.
* **NO** hardcodear secretos, contraseñas reales ni direcciones IP externas en el código fuente.

---

## 4. Flujo de trabajo estándar por tarea (`T-XXX`)

1. **Seleccionar tarea:** Identificar el ID en `TASK.md` y verificar que sus dependencias están completas.
2. **Diseñar cambio mínimo:** Listar archivos exactos a crear/editar (siguiendo el patrón de `SKILLS.md`).
3. **Implementar:** `packages/shared` -> `apps/api` -> tests -> clientes (`web`/`desktop`/`mobile`).
4. **Verificar localmente con comandos obligatorios:**
   ```bash
   pnpm -r typecheck
   pnpm -r lint
   pnpm --filter @luna/api test:coverage
   ```
5. **Confirmar invariantes:** Revisar que no se rompió `INV-01..INV-09` ni el rendimiento `< 1s`.
6. **Reportar resultado concreto:** Indicar ID de tarea, archivos modificados y salida real de los comandos ejecutados (nunca inventar resultados de pruebas que no se corrieron).

---

## 5. Convenciones de código, GitFlow y commits

* **Flujo de ramas (GitFlow):**
  * `main`: rama estable de producción (solo recibe merges validados desde `release/*` o `develop`; **prohibido** hacer commits directos).
  * `develop`: rama de integración continua de fases y tareas.
  * `feature/<id-o-alcance>`, `fix/<alcance>`, `docs/<alcance>`, `release/<version>`: ramas derivadas de `develop` con commits atómicos.
* **Nombres de archivos:** `kebab-case.ts` para lógica/servicios (`presence.service.ts`), `PascalCase.tsx` para componentes React (`MessageComposer.tsx`).
* **Variables y JSON:** `camelCase` en TypeScript y payloads JSON; `UPPER_SNAKE_CASE` para enums y `ErrorCode`.
* **Commits (Conventional Commits):**
  * `feat(api): implement group dm creation with max 8 participants [T-201]`
  * `fix(shared): handle escaped backticks in markdown ast parser [T-004]`
  * `test(realtime): verify idempotent outbox flush after reconnect [T-207]`
  * `docs(adr): add architecture decision for redis presence grace window`
