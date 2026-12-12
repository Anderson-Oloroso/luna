# IA_CONTENT.md — Manifiesto Maestro de Ingeniería de Contexto (`luna`)

> **Propósito:** Este documento es la **fuente única de verdad (SSOT)** para humanos y agentes de IA que diseñen, implementen, prueben o auditen **luna**. Ante cualquier conflicto entre código existente y esta especificación, prevalece esta documentación (salvo actualización formal mediante ADR en `DECISIONS.md`).

---

## 1. Identidad del sistema y objetivos

**luna** es una plataforma de mensajería colaborativa en tiempo real orientada a equipos privados, con experiencia equivalente a Slack enfocada en mensajes directos 1-a-1 y grupales organizados dentro de espacios de trabajo.

### Objetivo general
Diseñar, construir y desplegar una plataforma de mensajería en tiempo real con chats privados, disponible en al menos tres plataformas (**Web, Escritorio y Móvil**) y respaldada por un **único servidor central**.

### Objetivos específicos medibles
1. **Comunicación bidireccional en tiempo real:** Implementar WebSockets con Socket.IO garantizando entrega de mensajes desde cualquier cliente a los demás participantes en **menos de 1 segundo (`p95 < 500ms`, `p99 < 1000ms`)** sin recargar la interfaz.
2. **Modelo de datos sólido:** Definir en PostgreSQL 16 + Prisma un esquema normalizado para usuarios, sesiones/tokens, espacios de trabajo, invitaciones, conversaciones, participantes, mensajes, hilos, menciones, reacciones y cursores de lectura.
3. **Autenticación segura y control de permisos:** Aplicar Argon2id, JWT de corta duración + Refresh Tokens rotativos en BD y verificación estricta en el servidor de pertenencia al espacio de trabajo y a la conversación en **toda** operación HTTP y WebSocket.
4. **Máxima reutilización de código:** Consolidar contratos de dominio, esquemas Zod, eventos Socket.IO, parser de formato seguro y cola offline en `packages/shared`, y reutilizar `apps/web` dentro de `apps/desktop` (Electron).
5. **Despliegue reproducible y público:** Permitir ejecución completa en la máquina del participante con Docker Compose (`docker compose up`) y documentar el despliegue público sobre HTTPS/WSS con Caddy.

---

## 2. Alcance estricto y exclusiones (Anti-Scope-Creep)

### Dentro del alcance (Obligatorio en las 3 plataformas)
* **Web:** Navegadores modernos (Chrome, Firefox, Edge, Safari) con diseño adaptable (desktop, tablet y móvil).
* **Escritorio:** Aplicación instalable en Windows (`.exe`), macOS (`.dmg`) y Linux (`.AppImage`/`.deb`).
* **Móvil:** Obligatorio en **Android** (APK / Expo) y compatible/opcional en **iOS**.
* **Requerimientos funcionales:** `RF-01` a `RF-05` completos.
* **Requerimientos no funcionales MVP:**
  * **Calidad:** Cobertura automatizada mínima del **80%** en el servidor (`apps/api`).
  * **Despliegue:** Ejecutable y verificable localmente en la máquina del participante con datos semilla y simulador de envíos.
  * **Resiliencia:** Reconexión automática y reenvío ordenado e idempotente de mensajes pendientes tras corte de red.
  * **Autorización:** El servidor valida en cada operación que el usuario autenticado pertenece a la conversación y al espacio de trabajo.

### Fuera del alcance (PROHIBIDO implementar en el MVP)
* Llamadas de voz o video (WebRTC, salas de audio, compartir pantalla).
* Cifrado de extremo a extremo (E2EE / Signal Protocol).
* Integraciones con servicios externos (Slack/GitHub/Zapier webhooks, OAuth de terceros, proveedores SaaS obligatorios para demo local).
* Canales públicos abiertos (el MVP cubre específicamente **chats privados: DMs 1-a-1 y DMs grupales de hasta 8 personas** según `RF-03`).

---

## 3. Glosario ubicuo (Lenguaje de dominio)

| Término | Definición exacta en `luna` | Nombre técnico en código / BD |
| :--- | :--- | :--- |
| **Usuario** | Cuenta única global que puede pertenecer a uno o más espacios de trabajo. | `User` |
| **Estado de usuario** | Preferencia manual editable por el usuario: disponible, ausente o no molestar. | `UserStatus`: `AVAILABLE \| AWAY \| DND` |
| **Presencia** | Conectividad real calculada en Redis según sesiones WebSocket activas del usuario. | `PresenceState`: `ONLINE \| OFFLINE` |
| **Espacio de trabajo** | Entorno aislado de colaboración con su propio conjunto de miembros y conversaciones. | `Workspace` |
| **Membresía** | Relación entre un `User` y un `Workspace` con un rol asignado (`ADMIN` o `MEMBER`). | `WorkspaceMember` |
| **Invitación** | Token firmado de uso único (correo) o enlace multi-uso con expiración para unirse a un espacio. | `WorkspaceInvitation` |
| **Conversación** | Chat privado perteneciente a un único `Workspace`. Puede ser `DIRECT` (2 personas) o `GROUP_DM` (3 a 8 personas). | `Conversation` |
| **Participante** | Membresía explícita de un usuario en una conversación; almacena su cursor `lastReadAt` para conteo de no leídos. | `ConversationParticipant` |
| **Mensaje** | Unidad de contenido texto/formato enviada en una conversación. Puede iniciar o responder un hilo. | `Message` |
| **Hilo (Thread)** | Sub-conversación anclada a un mensaje raíz (`parentMessageId != null`, profundidad máxima = 1). | `Message.parentMessageId` |
| **Cola de salida (Outbox)** | Persistencia local en el cliente para mensajes creados sin conexión, identificados por `clientMessageId` (UUID v4). | `OutboxMessage` (`packages/shared`) |

---

## 4. Matriz de invariantes de negocio (Reglas inquebrantables)

Ningún endpoint REST, evento Socket.IO ni migración puede violar estas invariantes:

1. **INV-01 (Aislamiento de Workspace):** Todos los participantes de una `Conversation` DEBEN ser miembros activos del mismo `Workspace`. Nunca puede existir un DM que cruce dos espacios de trabajo distintos.
2. **INV-02 (Límite estricto de DM grupal):** Una conversación `DIRECT` tiene exactamente **2** participantes (con clave determinista `directPairKey` para evitar duplicados). Una conversación `GROUP_DM` tiene mínimo **3** y máximo **8** participantes (validado en Zod y en transacción de servicio).
3. **INV-03 (Privacidad de lectura y escritura):** Solo los usuarios presentes en `ConversationParticipant` pueden leer historial, buscar mensajes dentro de ella, enviar mensajes, emitir `typing`, reaccionar o suscribirse a la sala Socket.IO `conv:<conversationId>`.
4. **INV-04 (Propiedad de mutaciones de mensaje):** Solo el `authorId` puede editar (`PATCH`) o eliminar (`DELETE` lógico `deletedAt`) su propio mensaje. Un `ADMIN` de workspace **NO** puede editar contenido de mensajes ajenos.
5. **INV-05 (Profundidad máxima de hilos = 1):** Un mensaje respuesta (`parentMessageId != null`) debe apuntar a un mensaje raíz (`parent.parentMessageId === null`) perteneciente a la **misma** `conversationId`. No existen hilos anidados dentro de hilos.
6. **INV-06 (Idempotencia ante reconexión):** Todo envío de mensaje exige un `clientMessageId` (UUID v4) generado en cliente. La restricción única `(conversationId, authorId, clientMessageId)` en PostgreSQL garantiza que el reenvío tras una caída de red jamás duplique el mensaje.
7. **INV-07 (Cero HTML crudo):** El servidor almacena texto plano con sintaxis ligera (`**negrita**`, `*cursiva*`, `` `código` ``, enlaces `http(s)://`, `@usuario`) y los clientes renderizan mediante el AST seguro de `packages/shared/src/markdown/parser.ts` (prohibido `dangerouslySetInnerHTML`).
8. **INV-08 (Último administrador protegido):** Un `Workspace` debe conservar al menos un miembro con rol `ADMIN`; el sistema impide degradar o eliminar al último `ADMIN`.
9. **INV-09 (Presencia vs. Estado manual):** Si un usuario tiene 0 sockets conectados en Redis, su presencia es `OFFLINE` aunque su estado de perfil sea `AVAILABLE`. Si tiene >= 1 socket conectado (Web + Móvil simultáneos), su presencia es `ONLINE` y solo pasa a `OFFLINE` cuando cierra su última sesión activa (tras ventana de gracia de 10s).

---

## 5. Estructura canónica del repositorio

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

## 6. Reglas de veracidad y cero alucinaciones

* **Datos concretos:** Las métricas, versiones, puertos, scripts y datos semilla declarados en `STACK_TECH.md` son los únicos valores válidos.
* **Sin servicios fantasma:** La demo local corre 100% contenida en Docker (`postgres`, `redis`, `mailpit`, `api`, `web`). No se asume acceso a claves API externas.
* **Contratos compartidos primero:** Antes de modificar un payload HTTP o evento WebSocket en `apps/api` o en cualquier cliente, se debe actualizar primero su contrato en `packages/shared`.
