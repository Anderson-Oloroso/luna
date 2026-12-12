# STACK_TECH.md — Stack Tecnológico, Entorno Local y Simulación (`luna`)

## 1. Matriz de tecnologías validadas y versiones fijadas

Todas las versiones están fijadas para evitar derivas entre desarrolladores humanos, agentes de IA y la máquina de evaluación del MVP.

| Capa / Dominio | Tecnología | Versión fijada | Rol concreto en `luna` |
| :--- | :--- | :--- | :--- |
| **Runtime servidor** | Node.js LTS | `22.12.x` | Ejecución unificada de API, scripts de semilla y simulador |
| **Gestor y Monorepo** | pnpm + Turborepo | `pnpm 9.15.x` / `turbo 2.3.x` | Workspaces (`apps/*`, `packages/*`) con caché de build y test |
| **Lenguaje** | TypeScript (`strict: true`) | `5.7.x` | Tipado estricto de BD a UI sin `any` implícito |
| **API HTTP** | Express | `4.21.x` | Endpoints REST `/api/v1/*`, middlewares de seguridad y subida de avatares |
| **Tiempo Real** | Socket.IO + Redis Adapter | `4.8.x` / `8.3.x` | Comunicación bidireccional `< 1s`, salas por conversación y `ack` |
| **Base de datos** | PostgreSQL | `16-alpine` | Almacenamiento relacional y Full-Text Search nativo (`tsvector` + `GIN`) |
| **ORM y Migraciones** | Prisma | `6.2.x` | Esquema declarativo, cliente tipado, migraciones y `seed.ts` |
| **Estado efímero** | Redis | `7.4-alpine` | Presencia multi-sesión, `typing` TTL 4s, rate-limiting y pub/sub WS |
| **Cliente Web** | React + Vite + Tailwind + Zustand + TanStack Query | `React 19`, `Vite 6`, `Tailwind 3.4`, `Zustand 5`, `Query 5` | SPA adaptable en Chrome, Firefox, Edge y Safari |
| **Cliente Escritorio** | Electron + `electron-builder` | `Electron 33.x` / `25.x` | Instaladores nativos `.exe`, `.dmg`, `.AppImage`/`.deb` envolviendo `apps/web` |
| **Cliente Móvil** | React Native + Expo + Expo Router | `Expo SDK 52` / `RN 0.76` | App móvil Android obligatoria y compatible iOS consumiendo `@luna/shared` |
| **Seguridad y Validación** | `argon2`, `jsonwebtoken`, `zod`, `helmet`, `file-type` | Estables últimas | Hash Argon2id, JWT Access/Refresh, validación de entrada y MIME real |
| **Correo MVP local** | Nodemailer + Mailpit | `Nodemailer 6.9` / `axllent/mailpit:v1.21` | Captura local de correos de recuperación e invitaciones en `:8025` |
| **Testing y Cobertura** | Vitest + Supertest + `socket.io-client` + `@vitest/coverage-v8` | `Vitest 2.1.x` | Pruebas unitarias, integración REST y tiempo real con umbral `>= 80%` |
| **Contenedores y Proxy** | Docker Compose v2 + Caddy | `Caddy 2.8-alpine` | Ejecución local en 1 comando y TLS/WSS automático en despliegue público |

---

## 2. Estructura completa del monorepo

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
│   ├── ddl/01_schema.sql              # Enums, 11 tablas, FKs, índices y search_vector GIN
│   ├── dml/02_seed.sql                # Carga semilla idempotente (2 workspaces, 5 usuarios, DMs, hilos)
│   └── dql/03_verify.sql              # Consultas de verificación de conteos, INV-01..INV-08 y FTS
│
│   # Estructura del monorepo (Fase 0 activa + módulos Fases 1–4)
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
│       └── web.Dockerfile             # Build multi-stage Vite + Nginx estático para apps/web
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

## 3. Orquestación local con Docker Compose (`docker-compose.yml`)

El MVP debe ejecutarse íntegro en la máquina del participante sin instalar PostgreSQL, Redis ni servidor SMTP en el host:

| Servicio Docker | Imagen / Build | Puertos expuestos | Persistencia / Healthcheck |
| :--- | :--- | :--- | :--- |
| `postgres` | `postgres:16-alpine` | `5432:5432` | Volumen `luna_pg_data` · `pg_isready -U luna` |
| `redis` | `redis:7.4-alpine` | `6379:6379` | Append-only desactivado (datos efímeros) · `redis-cli ping` |
| `mailpit` | `axllent/mailpit:v1.21` | `1025:1025` (SMTP), `8025:8025` (Web UI) | Memoria local para inspección visual en demo |
| `api` | `infra/docker/api.Dockerfile` | `3000:3000` | Volumen `luna_uploads` en `/app/uploads` · `GET /api/v1/health` |
| `web` | `infra/docker/web.Dockerfile` | `5173:80` | Servido optimizado apuntando a `http://localhost:3000` |

### Variables de entorno requeridas (`.env.example`)

```dotenv
# General
NODE_ENV=development
PORT=3000
APP_WEB_URL=http://localhost:5173
CORS_ORIGINS=http://localhost:5173,app://luna

# Base de datos y Redis
DATABASE_URL=postgresql://luna:luna_dev_pass@localhost:5432/luna_db?schema=public
REDIS_URL=redis://localhost:6379

# Autenticación JWT (mínimo 32 caracteres aleatorios en producción)
JWT_ACCESS_SECRET=dev_access_secret_change_me_min_32_chars_001
JWT_REFRESH_SECRET=dev_refresh_secret_change_me_min_32_chars_002
JWT_ACCESS_EXPIRES_IN=15m
JWT_REFRESH_EXPIRES_DAYS=7

# Correo (Mailpit en local, SMTP real en producción)
SMTP_HOST=localhost
SMTP_PORT=1025
SMTP_SECURE=false
SMTP_FROM="luna <no-reply@luna.local>"

# Almacenamiento de avatares (StorageProvider)
STORAGE_DRIVER=local
STORAGE_LOCAL_DIR=./uploads
MAX_AVATAR_BYTES=2097152
```

---

## 4. Estrategia de Datos Semilla (`apps/api/prisma/seed.ts`)

El script de semilla es **100% idempotente** (usa `upsert` por claves naturales) y construye un escenario realista listo para la presentación inicial en computador:

* **2 Espacios de trabajo:**
  1. `Luna Core` (`slug: luna-core`) — 5 miembros (`@elena` ADMIN; `@mateo`, `@sofia`, `@diego`, `@camila` MEMBER).
  2. `Proyecto Aurora` (`slug: proyecto-aurora`) — 3 miembros (`@mateo` ADMIN; `@elena`, `@sofia`, `@camila` MEMBER) para demostrar cambio de workspace (`RF-02`).
* **Conversaciones precargadas:**
  * DM 1-a-1 entre `@elena` y `@mateo` (45 mensajes históricos para probar paginación por cursor al hacer scroll hacia arriba).
  * DM 1-a-1 entre `@elena` y `@sofia` con 3 mensajes sin leer (demuestra contador de no leídos).
  * DM grupal `Equipo MVP` con 4 participantes (`@elena`, `@mateo`, `@sofia`, `@diego`), incluyendo mensajes con **negrita**, *cursiva*, `` `código` ``, enlaces, menciones `@mateo`, reacciones con emoji (`🚀`, `👀`, `✅`) y un **hilo** con 6 respuestas.
  * DM 1-a-1 en `Proyecto Aurora` para verificar aislamiento estricto entre espacios de trabajo (`INV-01`).

---

## 5. Simulador de Tráfico y Demostración en Vivo (`scripts/sim-chat.ts`)

Para evaluar el MVP desde una sola computadora sin requerir múltiples personas conectadas simultáneamente, el repositorio incluye el comando `pnpm sim:chat`:

```bash
# Simulación estándar: 3 usuarios virtuales intercambiando mensajes, typing y reacciones
pnpm sim:chat --scenario=demo

# Simulación de resiliencia: corta la conexión de un cliente virtual, encola 3 mensajes y reconecta
pnpm sim:chat --scenario=reconnect

# Benchmark de latencia: mide p50, p95 y p99 de entrega extremo a extremo (valida < 1000ms)
pnpm sim:chat --scenario=latency --messages=50
```

---

## 6. Configuración de Calidad y Cobertura (`apps/api/vitest.config.ts`)

El servidor impone un umbral bloqueante del **80%** (RNF Calidad) en líneas, funciones, sentencias y ramas:

```ts
export default defineConfig({
  test: {
    environment: 'node',
    globals: true,
    coverage: {
      provider: 'v8',
      reporter: ['text', 'html', 'lcov'],
      include: ['src/**/*.ts'],
      exclude: ['src/index.ts', 'src/**/*.d.ts'],
      thresholds: {
        lines: 80,
        functions: 80,
        branches: 80,
        statements: 80,
      },
    },
  },
});
```

---

## 7. Despliegue Público Documentado (Objetivo 5)

Para exponer **luna** públicamente (VPS Linux con Docker o PaaS equivalente):
1. Configurar DNS `A` apuntando `app.tu-dominio.com` y `api.tu-dominio.com` al servidor.
2. Copiar `.env.example` a `.env.prod` con secretos generados por `openssl rand -hex 32`.
3. Ejecutar `docker compose -f docker-compose.prod.yml up -d --build`.
4. **Caddy** aprovisiona automáticamente certificados Let's Encrypt TLS 1.3 y enruta HTTPS + upgrades `WSS` hacia `api:3000` y assets estáticos hacia `web:80`.
