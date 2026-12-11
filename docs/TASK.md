# TASK.md — Backlog Técnico Atómico y Trazabilidad (`luna` MVP)

> Cada tarea es atómica, verificable y está mapeada explícitamente a los objetivos, requerimientos funcionales (`RF-01`..`RF-05`) y no funcionales del MVP. Ninguna tarea se marca como completada sin cumplir su **Criterio de Aceptación (DoD)**.

---

## Fase 0 — Fundamentos del Monorepo e Infraestructura Local

| ID | Tarea | Paquete / Ruta | Dependencias | Criterio de Aceptación (DoD) |
| :--- | :--- | :--- | :--- | :--- |
| **T-001** | Inicializar monorepo `pnpm` + `Turborepo` + `tsconfig.base.json` (`strict: true`) | Raíz | — | `pnpm -r typecheck` corre sin errores en todos los workspaces. |
| **T-002** | Configurar `docker-compose.yml` (`postgres`, `redis`, `mailpit`, `api`, `web`) y `.env.example` | Raíz / `infra/docker/` | T-001 | `docker compose up -d` levanta todos los servicios en estado `healthy`. |
| **T-003** | Crear paquete `@luna/shared` con DTOs, respuestas estándar y catálogo de `ErrorCode` | `packages/shared/src/types/` | T-001 | Compila y se importa correctamente desde `api`, `web` y `mobile`. |
| **T-004** | Implementar parser AST seguro (`bold`, `italic`, `code`, `link`, `@mention`) en `@luna/shared` | `packages/shared/src/markdown/` | T-003 | Tests unitarios cubren 100% del parser y bloquean enlaces `javascript:`. |
| **T-005** | Definir `schema.prisma`, migración inicial + migración SQL `tsvector`/`GIN` y `seed.ts` | `apps/api/prisma/` | T-002 | `prisma migrate deploy && prisma db seed` es idempotente y carga 2 workspaces y 5 usuarios. |

---

## Fase 1 — Backend Núcleo: Autenticación, Perfiles y Espacios de Trabajo (RF-01, RF-02)

| ID | Tarea | Req. | Dependencias | Criterio de Aceptación (DoD) |
| :--- | :--- | :--- | :--- | :--- |
| **T-101** | Bootstrap Express (`app.ts`, `env.ts`, Helmet, CORS, Pino logger, `GET /api/v1/health`) | RNF | T-002, T-005 | `/api/v1/health` retorna `200` validando conexión activa a PostgreSQL y Redis. |
| **T-102** | Módulo Auth: registro, login (Argon2id), JWT Access 15m, Refresh rotativo con detección de reuso y logout | RF-01 | T-101 | Tests Supertest prueban rotación, revocación por reuso de token y rate limit. |
| **T-103** | Recuperación de contraseña (`forgot-password` + `reset-password`) con Nodemailer + Mailpit | RF-01 | T-102 | Correo llega a `localhost:8025`; token expira en 30m, es de uso único y revoca sesiones previas. |
| **T-104** | Módulo Users: perfil editable (`displayName`, `status`) y subida de avatar vía `StorageProvider` (`<= 2MB`, magic bytes) | RF-01 | T-102 | Rechaza archivos no-imagen o `> 2MB`; emite evento `user:profile_updated`. |
| **T-105** | Módulo Workspaces: creación (creador=`ADMIN`), listado multi-workspace, `workspaceGuard` | RF-02 | T-102 | Un usuario puede crear y pertenecer a >= 2 workspaces con aislamiento verificado. |
| **T-106** | Invitaciones por correo (Mailpit) y enlace compartible + gestión de roles (`ADMIN`/`MEMBER`) con protección `INV-08` | RF-02 | T-105 | Solo `ADMIN` invita/cambia roles; bloquea degradar al último `ADMIN`; enlace expirado retorna `410`. |

---

## Fase 2 — Chats Privados, Tiempo Real `< 1s`, Hilos, Resiliencia y Búsqueda (RF-03, RF-04, RF-05)

| ID | Tarea | Req. | Dependencias | Criterio de Aceptación (DoD) |
| :--- | :--- | :--- | :--- | :--- |
| **T-201** | Módulo Conversations: DM 1-a-1 idempotente (`directPairKey`) y DM grupal (`3..8` miembros del mismo workspace) | RF-03 | T-105 | Rechaza grupos `> 8` o usuarios de otro workspace (`400`/`403`); DM 1:1 duplicado devuelve el existente. |
| **T-202** | Implementar `conversationGuard` en HTTP y WS + tests negativos de matriz RBAC/ABAC | RNF-Auth | T-201 | Un no-participante (incluso `ADMIN` del workspace) recibe `403` en lectura, escritura y sala WS. |
| **T-203** | Servidor Socket.IO + `@socket.io/redis-adapter` + Handshake JWT + `PresenceService` (multi-sesión + grace 10s) | RF-01, Obj. 1 | T-102, T-201 | Conectar 2 sockets del mismo usuario y cerrar 1 mantiene `ONLINE`; cerrar ambos pasa a `OFFLINE`. |
| **T-204** | Mensajería CRUD (`send`, `edit`, `delete` lógico) con idempotencia `clientMessageId`, extracción de `@menciones` e hilos (`parentMessageId`, profundidad 1) | RF-04, RNF-Res | T-202, T-203 | Reenviar el mismo `clientMessageId` no duplica filas; solo el autor edita/elimina; entrega `< 1s`. |
| **T-205** | Reacciones emoji (`toggle`), indicador `…está escribiendo` (Redis TTL 4s), historial paginado por cursor y contador de no leídos (`lastReadAt`) | RF-04 | T-204 | Scroll hacia arriba pagina sin duplicados; marcar leído sincroniza contador `0` entre sesiones. |
| **T-206** | Módulo Search: Full-Text Search PostgreSQL (`tsvector`) con filtros `q`, `conversationId`, `authorId`, `from`, `to` + búsqueda de personas | RF-05 | T-204 | Nunca devuelve mensajes de conversaciones privadas donde el solicitante no participa. |
| **T-207** | Suite integral de pruebas (`unit`, `integration`, `realtime`) y verificación estricta `coverage >= 80%` | RNF-Calidad | T-206 | `pnpm --filter @luna/api test:coverage` pasa con `>= 80%` en lines/branches/functions/statements. |
| **T-208** | Script de demostración `scripts/sim-chat.ts` (modos `demo`, `reconnect`, `latency`) | Demo MVP | T-205 | Mide latencia `p99 < 1000ms` y demuestra recuperación offline sin duplicados en terminal. |

---

## Fase 3 — Clientes Multiplataforma (Web, Escritorio Electron y Móvil Expo)

| ID | Tarea | Plataforma | Dependencias | Criterio de Aceptación (DoD) |
| :--- | :--- | :--- | :--- | :--- |
| **T-301** | Implementar `OutboxQueue` y `socket-client.ts` reutilizable en `packages/shared` | Shared | T-204 | Reconexión automática drena mensajes pendientes en orden FIFO tras reconectar. |
| **T-302** | Cliente Web: flujos Auth (`RF-01`), selector de workspace (`RF-02`), invitaciones y gestión de perfil/estado | Web | T-301 | Funciona con diseño adaptable en Chrome, Firefox, Edge y Safari; tokens nunca en `localStorage`. |
| **T-303** | Cliente Web: lista DMs + contador no leídos, timeline paginado, composer con formato/menciones, hilos, reacciones, typing y búsqueda (`RF-03..RF-05`) | Web | T-302 | Un mensaje enviado desde otra ventana aparece `< 1s` sin recargar; estado "Pendiente" al desconectar red. |
| **T-304** | Cliente Escritorio Electron (`main.ts`, `preload.ts`, `electron-builder.yml`) empaquetando `apps/web` | Desktop | T-303 | `sandbox: true`, `contextIsolation: true`; genera artefacto instalable en el SO host (Win/Mac/Linux). |
| **T-305** | Cliente Móvil Expo (`apps/mobile`) con Expo Router, `SecureStore` y `@luna/shared` cubriendo `RF-01..RF-05` | Mobile (Android/iOS) | T-301, T-206 | Corre en emulador/dispositivo Android con la misma cuenta sincronizada `< 1s` contra Web y Desktop. |

---

## Fase 4 — Despliegue Público y Cierre de MVP (Objetivo 5)

| ID | Tarea | Entregable | Dependencias | Criterio de Aceptación (DoD) |
| :--- | :--- | :--- | :--- | :--- |
| **T-401** | `docker-compose.prod.yml` + `infra/caddy/Caddyfile` + Dockerfiles multi-stage | Infra | T-303 | Despliegue accesible públicamente por HTTPS/WSS con certificados TLS válidos. |
| **T-402** | Script `scripts/verify-mvp.sh` + validación E2E cruzada (Web + Desktop + Android + `sim:chat`) | QA Final | T-304, T-305, T-401 | Checklist completa de RF-01..RF-05, RNFs y `< 1s` verificada sin errores. |
