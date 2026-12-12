<p align="center">
  <img src="./docs/assets/brand/luna-logo.png" alt="Logo oficial de luna" width="180" />
</p>

<h1 align="center">luna</h1>

<p align="center">
  <strong>Plataforma de mensajería colaborativa en tiempo real para Web, Escritorio y Móvil.</strong><br/>
  Una sola cuenta · Sincronización &lt; 1 segundo · Monorepo TypeScript · Seguridad por diseño.
</p>

---

## 1. Visión del proyecto

**luna** es una aplicación de mensajería colaborativa similar a Slack, orientada a equipos y espacios de trabajo privados, construida sobre un **único servidor central** (`Node.js + Express + Socket.IO + PostgreSQL + Redis`) y un **monorepo 100% TypeScript** que maximiza la reutilización de código entre tres plataformas cliente:

| Plataforma | Tecnología | Soporte objetivo MVP |
| :--- | :--- | :--- |
| **Web** | React 19 + Vite + Tailwind CSS | Obligatorio — Chrome, Firefox, Edge, Safari (diseño adaptable) |
| **Escritorio** | Electron + `electron-builder` (empaqueta `apps/web`) | Obligatorio — Instalable en Windows (`.exe`), macOS (`.dmg`) y Linux (`.AppImage`/`.deb`) |
| **Móvil** | React Native + Expo SDK 52+ + Expo Router | Obligatorio en **Android**, opcional en **iOS** |

### Fuera de alcance explícito del MVP
* Llamadas de voz o video (WebRTC/VoIP).
* Cifrado de extremo a extremo (E2EE).
* Integraciones con servicios externos (webhooks de terceros, OAuth externo, bots, S3/SendGrid productivos en demo local).

---

## 2. Identidad visual y activos de marca

Los activos oficiales de marca viven en `docs/assets/brand/`:

* `docs/assets/brand/luna-logo.svg` — Logotipo vectorial completo (emblema luna creciente + burbuja de chat + punto de sincronización + wordmark `luna`).
* `docs/assets/brand/luna-icon.svg` — Isotipo cuadrado para favicon, icono de Electron y launcher de Android/iOS.
* `docs/assets/brand/luna-logo.png` — Exportación raster `1024×1024` para documentación y vistas previas.

| Token | Hex | Uso principal |
| :--- | :--- | :--- |
| `--luna-bg-deep` | `#0F172A` | Fondo principal oscuro, barra lateral de workspaces y splash screen |
| `--luna-primary` | `#6366F1` | Botones primarios, estados activos, degradado de marca |
| `--luna-accent` | `#38BDF8` | Indicador de sincronización en vivo, menciones `@usuario`, foco |
| `--luna-surface-text` | `#F8FAFC` | Texto principal sobre fondo oscuro y wordmark oficial |

---

## 3. Mapa de documentación fundacional (Fuente Única de Verdad)

Este repositorio cuenta con **10 documentos Markdown interconectados** diseñados para que tanto desarrolladores humanos como agentes de IA implementen el sistema sin ambigüedades:

| Archivo | Propósito |
| :--- | :--- |
| [`README.md`](./README.md) | Punto de entrada, visión, identidad visual, árbol completo y guía rápida |
| [`docs/IA_CONTENT.md`](./docs/IA_CONTENT.md) | Manifiesto maestro de contexto, glosario ubicuo, invariantes y reglas no negociables |
| [`docs/ARCHITECTURE.md`](./docs/ARCHITECTURE.md) | Diagramas C4, esquema relacional Prisma, contratos REST/WebSocket, resiliencia offline y SLA `< 1s` |
| [`docs/STACK_TECH.md`](./docs/STACK_TECH.md) | Stack validado con versiones fijadas, Docker Compose, datos semilla y simulador `sim:chat` |
| [`docs/SECURITY.md`](./docs/SECURITY.md) | Modelo de amenazas STRIDE, Auth (Argon2id + JWT rotativo), matriz RBAC/ABAC y controles OWASP |
| [`docs/DECISIONS.md`](./docs/DECISIONS.md) | Registro completo de **11 Decisiones Arquitectónicas (ADRs)** con alternativas y consecuencias |
| [`docs/TASK.md`](./docs/TASK.md) | Backlog técnico atómico con IDs, dependencias y criterios de aceptación para RF-01..RF-05 y RNFs |
| [`docs/AGENTS.md`](./docs/AGENTS.md) | Protocolo operativo, límites de acción y lista de verificación para agentes IA |
| [`docs/SKILLS.md`](./docs/SKILLS.md) | Patrones de implementación reutilizables (endpoints con guards, eventos WS idempotentes, tests) |
| [`docs/ROADMAP.md`](./docs/ROADMAP.md) | Plan de ejecución por fases: MVP local demostrable, despliegue público y evolución v2 |
| [`docs/diagrams/luna-erd.svg`](./docs/diagrams/luna-erd.svg) | Diagrama Entidad-Relación profesional en SVG (11 tablas PostgreSQL 16 + índices) |
| [`database/README.md`](./database/README.md) | Capa SQL nativa (`ddl/`, `dml/`, `dql/`) conectada al contenedor PostgreSQL 16 |

---

## 4. Estructura del repositorio y árbol de directorios completo

```text
luna/
├── README.md                          # Único archivo en la raíz: entrada principal, identidad y guía rápida
├── docs/                              # Documentación fundacional y activos oficiales de marca
│   ├── IA_CONTENT.md                  # Manifiesto maestro de contexto, glosario e invariantes de dominio
│   ├── ARCHITECTURE.md                # Arquitectura C4, ERD Prisma, contratos REST/WS y flujo offline <1s
│   ├── STACK_TECH.md                  # Versiones fijadas, monorepo, Docker, datos semilla y simulación
│   ├── SECURITY.md                    # Modelo de amenazas, Auth (Argon2id/JWT), RBAC/ABAC y OWASP
│   ├── DECISIONS.md                   # Registro de 11 Decisiones Arquitectónicas (ADRs)
│   ├── TASK.md                        # Backlog técnico atómico mapeado a RF-01..RF-05 y RNFs
│   ├── AGENTS.md                      # Protocolo operativo y guardrails para agentes de IA
│   ├── SKILLS.md                      # Patrones técnicos y recetas reutilizables del repositorio
│   ├── ROADMAP.md                     # Plan por fases: MVP local demostrable -> despliegue público -> v2
│   ├── diagrams/
│   │   └── luna-erd.svg               # Diagrama Entidad-Relación profesional (11 tablas PostgreSQL 16)
│   └── assets/
│       └── brand/
│           ├── luna-logo.svg          # Logotipo vectorial completo (isotipo + wordmark 'luna')
│           ├── luna-icon.svg          # Isotipo cuadrado (app icon, favicon, Electron/Expo icon)
│           └── luna-logo.png          # Exportación raster 1024x1024 para README y documentación
├── database/                          # Capa SQL nativa PostgreSQL 16 (DDL / DML / DQL) conectada a Docker
│   ├── README.md                      # Guía de esquema, montaje automático y verificación SQL
│   ├── ddl/
│   │   └── 01_schema.sql              # Enums, 11 tablas, FKs, índices y search_vector GIN
│   ├── dml/
│   │   └── 02_seed.sql                # Carga semilla idempotente (2 workspaces, 5 usuarios, DMs, hilos)
│   └── dql/
│       └── 03_verify.sql              # Consultas de verificación de conteos, INV-01..INV-08 y FTS
│
│   # Estructura del monorepo (Fase 0 activa + módulos Fases 1–4)
├── .dockerignore                      # Exclusiones para builds Docker multi-stage
├── .env.example                       # Plantilla de variables de entorno (sin secretos reales)
├── .gitignore                         # Reglas de exclusión Git para monorepo Node/Expo/Electron
├── package.json                       # Scripts raíz del monorepo (dev, test, seed, sim:chat, build)
├── pnpm-workspace.yaml                # Definición de workspaces (apps/*, packages/*)
├── turbo.json                         # Pipeline de tareas cacheadas (build, lint, typecheck, test)
├── tsconfig.base.json                 # Configuración TypeScript 5.x strict compartida
├── docker-compose.yml                 # Orquestación local MVP (postgres, redis, mailpit, api, web)
├── docker-compose.prod.yml            # Orquestación de producción con Caddy (HTTPS/WSS automático)
├── infra/
│   ├── caddy/
│   │   └── Caddyfile                  # Reverse proxy TLS/WSS automático para despliegue público
│   └── docker/
│       ├── api.Dockerfile             # Build multi-stage Node.js 22 para apps/api
│       ├── web.Dockerfile             # Build multi-stage Vite + Nginx estático para apps/web
│       └── nginx.conf                 # Configuración SPA + proxy HTTP/WebSocket para web
├── packages/
│   └── shared/                        # Código 100% compartido entre api, web, desktop y mobile
│       ├── package.json
│       ├── tsconfig.json
│       └── src/
│           ├── index.ts               # Re-exportación pública del paquete @luna/shared
│           ├── types/
│           │   ├── domain.ts          # Entidades DTO: User, Workspace, Conversation, Message, Thread
│           │   ├── socket-events.ts   # Contratos tipados ClientToServerEvents y ServerToClientEvents
│           │   └── api-responses.ts   # Envoltorio estándar ApiResponse<T> y catálogo ErrorCode
│           ├── schemas/
│           │   ├── auth.schema.ts     # Esquemas Zod para RF-01 (registro, login, reset, perfil)
│           │   ├── workspace.schema.ts# Esquemas Zod para RF-02 (crear, invitar, roles)
│           │   ├── conversation.schema.ts # Esquemas Zod para RF-03 (DM 1:1 y grupal max 8)
│           │   ├── message.schema.ts  # Esquemas Zod para RF-04 (envío, edición, hilos, reacciones)
│           │   └── search.schema.ts   # Esquemas Zod para RF-05 (filtros texto/autor/canal/fecha)
│           ├── markdown/
│           │   └── parser.ts          # Parser seguro sin HTML crudo (negrita, cursiva, código, links, @menciones)
│           ├── offline/
│           │   └── outbox-queue.ts    # Cola persistente con clientMessageId (UUID v4) y reintento exponencial
│           └── realtime/
│               └── socket-client.ts   # Fábrica tipada de socket.io-client compartida (web/desktop/mobile)
├── apps/
│   ├── api/                           # Servidor único Express + Socket.IO + Prisma + Redis
│   │   ├── package.json
│   │   ├── tsconfig.json
│   │   ├── vitest.config.ts           # Configuración Vitest + umbral bloqueante >= 80% coverage
│   │   ├── prisma/
│   │   │   ├── schema.prisma          # Fuente única de verdad del modelo de datos PostgreSQL 16
│   │   │   ├── migrations/            # Migraciones SQL versionadas (incluye índice GIN tsvector)
│   │   │   └── seed.ts                # Datos semilla deterministas (2 workspaces, 5 usuarios, DMs, hilos)
│   │   ├── src/
│   │   │   ├── index.ts               # Bootstrap HTTP + Socket.IO + graceful shutdown
│   │   │   ├── app.ts                 # Factory de Express (Helmet, CORS, cookies, rutas, errorHandler)
│   │   │   ├── config/
│   │   │   │   ├── env.ts             # Validación estricta de variables de entorno con Zod
│   │   │   │   ├── prisma.ts          # Cliente singleton PrismaClient
│   │   │   │   └── redis.ts           # Clientes Redis (pub/sub adapter, presencia, typing, rate-limit)
│   │   │   ├── middlewares/
│   │   │   │   ├── auth.middleware.ts # Verificación JWT Access + extracción de req.user
│   │   │   │   ├── workspace.guard.ts # Validación de membresía y rol ADMIN/MEMBER en workspace
│   │   │   │   ├── conversation.guard.ts # Validación de pertenencia a conversación (RNF Autorización)
│   │   │   │   ├── validate.middleware.ts # Validación Zod de body/query/params
│   │   │   │   ├── rate-limit.middleware.ts # Rate limiting distribuido con Redis
│   │   │   │   └── error.middleware.ts # Manejador centralizado de errores sin fuga de stacktraces
│   │   │   ├── modules/
│   │   │   │   ├── auth/              # RF-01: registro, login, refresh rotativo, logout, reset email
│   │   │   │   ├── users/             # RF-01: perfil, estado, subida de avatar (StorageProvider)
│   │   │   │   ├── workspaces/        # RF-02: creación, cambio de workspace, invitaciones, roles
│   │   │   │   ├── conversations/     # RF-03: DM 1:1 idempotente, DM grupal <= 8, contadores no leídos
│   │   │   │   ├── messages/          # RF-04: CRUD mensajes, hilos, reacciones, paginación por cursor
│   │   │   │   └── search/            # RF-05: Full-Text Search PostgreSQL (tsvector) + búsqueda usuarios
│   │   │   ├── realtime/
│   │   │   │   ├── socket.server.ts   # Inicialización Socket.IO + Redis Adapter + JWT handshake
│   │   │   │   ├── presence.service.ts# Presencia online/offline multi-sesión con TTL en Redis
│   │   │   │   ├── typing.handler.ts  # Indicador "...está escribiendo" efímero con TTL 4s
│   │   │   │   └── message.handler.ts # Envío con ack, idempotencia clientMessageId y broadcast <1s
│   │   │   ├── providers/
│   │   │   │   ├── mail.provider.ts   # Nodemailer -> Mailpit (local) / SMTP (producción)
│   │   │   │   └── storage.provider.ts# Interfaz StorageProvider (LocalDockerStorage -> S3 futuro)
│   │   │   └── utils/
│   │   │       ├── crypto.ts          # Argon2id hashing, generación tokens opacos y SHA-256
│   │   │       └── logger.ts          # Logger JSON estructurado (Pino) con redacción de secretos
│   │   └── tests/
│   │       ├── unit/                  # Pruebas unitarias (parser, crypto, guards, servicios)
│   │       ├── integration/           # Pruebas HTTP Supertest (RF-01..RF-05 y matriz de autorización)
│   │       └── realtime/              # Pruebas E2E Socket.IO (latencia <1s, reconexión, idempotencia)
│   ├── web/                           # Cliente Web React 19 + Vite + Tailwind (compartido con Desktop)
│   │   ├── package.json
│   │   ├── index.html
│   │   ├── vite.config.ts
│   │   ├── tailwind.config.ts
│   │   └── src/
│   │       ├── main.tsx
│   │       ├── App.tsx
│   │       ├── routes/                # Auth, WorkspaceLayout, ConversationView, SearchModal
│   │       ├── components/            # ChatTimeline, MessageComposer, ThreadDrawer, PresenceBadge
│   │       ├── stores/                # Zustand: authStore, workspaceStore, realtimeStore, outboxStore
│   │       ├── hooks/                 # TanStack Query (infinite history) + suscripciones Socket.IO
│   │       ├── services/              # Cliente HTTP (fetch con credenciales) y bridge plataforma
│   │       └── styles/                # Tokens de identidad visual luna (#0F172A, #6366F1, #38BDF8)
│   ├── desktop/                       # Cliente Escritorio Electron (Windows, macOS, Linux)
│   │   ├── package.json
│   │   ├── electron-builder.yml       # Empaquetado .exe (NSIS), .dmg, .AppImage/.deb
│   │   └── src/
│   │       ├── main.ts                # Proceso principal Electron (ventana, tray, deep links)
│   │       └── preload.ts             # contextBridge seguro (notificaciones nativas, badges)
│   └── mobile/                        # Cliente Móvil React Native + Expo SDK 52+ (Android / iOS)
│       ├── package.json
│       ├── app.json                   # Configuración Expo (icon, splash, bundleId Android/iOS)
│       ├── metro.config.js            # Resolución de @luna/shared en monorepo pnpm
│       └── app/                       # Expo Router (file-based routing)
│           ├── _layout.tsx            # Providers: QueryClient, SocketProvider, SecureStore Auth
│           ├── (auth)/                # Pantallas login, registro, recuperación de contraseña
│           └── (app)/                 # Selector de workspace, lista DMs, chat, hilo, búsqueda, perfil
└── scripts/
    ├── sim-chat.ts                    # Simulador CLI (pnpm sim:chat): clientes virtuales, typing y reconexión
    └── verify-mvp.sh                  # Validación automatizada (lint, typecheck, coverage >=80%, health)
```

---

## 5. Arranque rápido local para evaluación del MVP

Requisitos previos en la máquina del participante: **Docker Desktop / Docker Engine + Compose v2**, **Node.js 22 LTS** y **pnpm 9.x**.

```bash
# 1. Clonar repositorio y preparar variables de entorno locales
cp .env.example .env

# 2. Levantar infraestructura y servicios (PostgreSQL 16, Redis 7, Mailpit, API, Web)
docker compose up -d --build

# 3. Aplicar migraciones y cargar datos semilla deterministas (2 workspaces, 5 usuarios, DMs e hilos)
pnpm --filter @luna/api prisma migrate deploy
pnpm --filter @luna/api prisma db seed

# 4. Ejecutar suite de pruebas automatizadas y verificar cobertura mínima >= 80% en el servidor
pnpm --filter @luna/api test:coverage

# 5. (Opcional demo en vivo) Lanzar simulador de mensajes concurrentes, typing y reconexión
pnpm sim:chat
```

### Puntos de acceso locales tras levantar Docker
* **Cliente Web:** `http://localhost:5173`
* **API REST + WebSockets:** `http://localhost:3000` (Healthcheck: `GET /api/v1/health`)
* **Mailpit (bandeja local de recuperación de contraseña e invitaciones):** `http://localhost:8025`
* **Cliente de Escritorio (Electron dev):** `pnpm --filter @luna/desktop dev`
* **Cliente Móvil (Expo Android/iOS):** `pnpm --filter @luna/mobile start`

---

## 6. Cuentas semilla para demostración

Todas las cuentas de demostración comparten la contraseña local `LunaDemo2026!` (hasheada con Argon2id en `prisma/seed.ts`):

| Usuario | Correo | Rol en `Luna Core` | Rol en `Proyecto Aurora` |
| :--- | :--- | :--- | :--- |
| **Elena Morales** (`@elena`) | `elena@luna.local` | `ADMIN` | `MEMBER` |
| **Mateo Silva** (`@mateo`) | `mateo@luna.local` | `MEMBER` | `ADMIN` |
| **Sofía Reyes** (`@sofia`) | `sofia@luna.local` | `MEMBER` | `MEMBER` |
| **Diego Vargas** (`@diego`) | `diego@luna.local` | `MEMBER` | — |
| **Camila Navarro** (`@camila`) | `camila@luna.local` | `MEMBER` | `MEMBER` |

---

## 7. Cumplimiento de Requerimientos (Resumen)

* **RF-01 Usuarios y autenticación:** Registro, login/logout, reset por correo (Mailpit/SMTP), perfil editable (nombre, foto, estado `AVAILABLE | AWAY | DND`) y presencia en línea/desconectado en vivo.
* **RF-02 Espacios de trabajo:** Creación con rol `ADMIN`, invitación por correo y por enlace firmado, roles `ADMIN` y `MEMBER`, pertenencia múltiple y cambio fluido sin recargar.
* **RF-03 Chats privados (DMs):** Conversaciones 1-a-1 idempotentes y DMs grupales de **3 a 8 participantes** dentro del mismo espacio; acceso estrictamente limitado a participantes.
* **RF-04 Mensajería en tiempo real:** Envío, edición y eliminación sincronizados `< 1s`, formato básico seguro (`**negrita**`, `*cursiva*`, `` `código` ``, enlaces), menciones `@usuario`, reacciones emoji, hilos, indicador `…está escribiendo`, historial paginado por cursor y contador de no leídos.
* **RF-05 Búsqueda:** Búsqueda Full-Text en PostgreSQL (`tsvector`) con filtros por conversación, autor y rango de fechas, más búsqueda de personas por nombre/handle.
* **RNFs MVP:** Cobertura automatizada `>= 80%` en `apps/api`, despliegue local reproducible en Docker, reconexión automática con cola offline idempotente (`clientMessageId`), y validación de membresía en servidor en cada operación HTTP y WebSocket.

---

## 8. Flujo de Ramas Git (GitFlow)

* **`main`:** Rama estable de producción. **Prohibido realizar commits directos**; solo recibe merges validados desde `release/*` o `develop` al cerrar hitos.
* **`develop`:** Rama de integración continua donde convergen los entregables verificados de cada fase.
* **`feature/<alcance>`** *(y `fix/*`, `docs/*`, `release/*`)*: Ramas derivadas de `develop` con **Conventional Commits atómicos** (`feat`, `fix`, `docs`, `refactor`, `test`, `chore`).
