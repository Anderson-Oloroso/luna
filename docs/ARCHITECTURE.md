# ARCHITECTURE.md — Arquitectura del Sistema (`luna`)

## 1. Vista de Contexto y Contenedores (Modelo C4)

**luna** sigue una arquitectura de **Monolito Modular en Tiempo Real** en el servidor (`apps/api`) respaldado por PostgreSQL 16 y Redis 7, consumido por tres clientes multiplataforma que comparten lógica de dominio, validación, parseo y sincronización mediante `packages/shared`.

```text
+--------------------+    +--------------------+    +--------------------+
|   Cliente Web      |    | Cliente Escritorio |    |   Cliente Móvil    |
| React 19 + Vite    |    | Electron (embeds   |    | React Native Expo  |
| Chrome/FF/Edge/Saf |    | apps/web + bridge) |    | Android / iOS      |
+---------+----------+    +---------+----------+    +---------+----------+
          |                         |                         |
          +------------+------------+------------+------------+
                       |                         |
                       |   Imports locales       |  HTTPS (REST /api/v1/*)
                       v                         |  WSS (Socket.IO /realtime)
          +-------------------------+            |
          |    packages/shared      |            |
          | Types, Zod, AST Parser, |            |
          | Outbox Queue, WS Client |            |
          +-------------------------+            v
                                    +------------------------------+
                                    |  Caddy (Prod TLS/WSS Proxy)  |
                                    |  (Directo :3000 en local)    |
                                    +--------------+---------------+
                                                   |
                                                   v
                                    +------------------------------+
                                    |   apps/api (Node.js 22 LTS)  |
                                    |  Express 4.21 + Socket.IO 4  |
                                    |  Auth | Workspaces | DMs     |
                                    |  Messages | Search | Presence|
                                    +----+----------+---------+----+
                                         |          |         |
                        +----------------+          |         +------------------+
                        v                           v                            v
           +------------------------+   +-----------------------+   +-------------------------+
           |     PostgreSQL 16      |   |        Redis 7        |   |  Mailpit / SMTP & Vol   |
           | Prisma ORM + GIN FTS   |   | Socket.IO Adapter,    |   | Correos (reset/invite)  |
           | Datos persistentes     |   | Presencia, Typing, RL |   | Avatares (StorageProv.) |
           +------------------------+   +-----------------------+   +-------------------------+
```

---

## 2. Arquitectura del Código Compartido (Objetivo 4)

La estrategia de reutilización alcanza **~95% entre Web y Escritorio** y **~45–55% de lógica de negocio entre Web/Escritorio y Móvil**:

1. **`packages/shared` (`@luna/shared`):**
   * `types/domain.ts`: DTOs inmutables compartidos entre servidor y clientes.
   * `types/socket-events.ts`: Interfaces `ClientToServerEvents` y `ServerToClientEvents` para tipado estricto en compilación.
   * `schemas/*.schema.ts`: Esquemas Zod ejecutados tanto en formularios de cliente como en `validate.middleware.ts` del servidor.
   * `markdown/parser.ts`: Lexer/Parser determinista que transforma texto en nodos AST (`bold`, `italic`, `code`, `link`, `mention`, `text`). Web renderiza nodos React DOM y Móvil renderiza nodos React Native `<Text>` compartiendo exactamente las mismas reglas de parseo.
   * `offline/outbox-queue.ts`: Cola FIFO con persistencia inyectable (`localStorage/IndexedDB` en Web/Electron, `AsyncStorage` en Expo), generación de `clientMessageId` y reenvío con *backoff* exponencial al evento `connect`.
   * `realtime/socket-client.ts`: Cliente Socket.IO tipado con reconexión automática, envío de *heartbeat* y sincronización de *acks*.
2. **`apps/desktop` (Electron):** Carga el bundle de `apps/web` sin duplicar componentes UI; añade únicamente `main.ts` (ventana nativa, menú, bandeja del sistema) y `preload.ts` (`contextBridge` con notificaciones nativas del SO y contador en icono).

---

## 3. Modelo de Datos (PostgreSQL 16 + Prisma ORM)

### 3.1 Diagrama Entidad-Relación (ERD)

![Diagrama Entidad-Relación de luna (PostgreSQL 16 + Prisma ORM)](./diagrams/luna-erd.svg)

```text
User 1---* RefreshToken
User 1---* PasswordResetToken
User 1---* WorkspaceMember *---1 Workspace
Workspace 1---* WorkspaceInvitation
Workspace 1---* Conversation
Conversation 1---* ConversationParticipant *---1 User
Conversation 1---* Message *---1 User (author)
Message 1---* Message (parentMessageId -> respuestas de hilo)
Message 1---* MessageReaction *---1 User
Message 1---* MessageMention *---1 User (mentionedUser)
```

### 3.2 Esquema Prisma de Referencia (`apps/api/prisma/schema.prisma`)

```prisma
generator client {
  provider        = "prisma-client-js"
  previewFeatures = ["fullTextSearchPostgres"]
}

datasource db {
  provider = "postgresql"
  url      = env("DATABASE_URL")
}

enum UserStatus {
  AVAILABLE
  AWAY
  DND
}

enum WorkspaceRole {
  ADMIN
  MEMBER
}

enum ConversationType {
  DIRECT
  GROUP_DM
}

enum InvitationType {
  EMAIL
  LINK
}

model User {
  id           String     @id @default(uuid())
  email        String     @unique
  username     String     @unique // handle sin '@', ej. "elena"
  displayName  String
  passwordHash String
  avatarUrl    String?
  status       UserStatus @default(AVAILABLE)
  lastSeenAt   DateTime?
  createdAt    DateTime   @default(now())
  updatedAt    DateTime   @updatedAt

  refreshTokens       RefreshToken[]
  passwordResetTokens PasswordResetToken[]
  memberships         WorkspaceMember[]
  invitationsSent     WorkspaceInvitation[]     @relation("InvitedBy")
  conversations       ConversationParticipant[]
  messages            Message[]
  reactions           MessageReaction[]
  mentions            MessageMention[]

  @@index([displayName])
}

model RefreshToken {
  id          String    @id @default(uuid())
  userId      String
  tokenHash   String    @unique // SHA-256 del token opaco
  familyId    String    // Detección de reutilización tras robo
  deviceLabel String?
  expiresAt   DateTime
  revokedAt   DateTime?
  createdAt   DateTime  @default(now())

  user User @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@index([userId])
  @@index([familyId])
}

model PasswordResetToken {
  id        String    @id @default(uuid())
  userId    String
  tokenHash String    @unique
  expiresAt DateTime
  usedAt    DateTime?
  createdAt DateTime  @default(now())

  user User @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@index([userId])
}

model Workspace {
  id        String   @id @default(uuid())
  name      String
  slug      String   @unique
  createdBy String
  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  members       WorkspaceMember[]
  invitations   WorkspaceInvitation[]
  conversations Conversation[]
}

model WorkspaceMember {
  id          String        @id @default(uuid())
  workspaceId String
  userId      String
  role        WorkspaceRole @default(MEMBER)
  joinedAt    DateTime      @default(now())

  workspace Workspace @relation(fields: [workspaceId], references: [id], onDelete: Cascade)
  user      User      @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@unique([workspaceId, userId])
  @@index([userId])
}

model WorkspaceInvitation {
  id          String         @id @default(uuid())
  workspaceId String
  invitedById String
  type        InvitationType
  email       String?        // Obligatorio si type == EMAIL
  tokenHash   String         @unique
  maxUses     Int?           // 1 para EMAIL; null o N para LINK
  usedCount   Int            @default(0)
  expiresAt   DateTime
  revokedAt   DateTime?
  createdAt   DateTime       @default(now())

  workspace Workspace @relation(fields: [workspaceId], references: [id], onDelete: Cascade)
  invitedBy User      @relation("InvitedBy", fields: [invitedById], references: [id], onDelete: Cascade)

  @@index([workspaceId])
}

model Conversation {
  id            String           @id @default(uuid())
  workspaceId   String
  type          ConversationType
  name          String?          // Opcional en GROUP_DM
  directPairKey String?          // "<minUserId>:<maxUserId>" para idempotencia 1:1
  lastMessageAt DateTime?
  createdAt     DateTime         @default(now())
  updatedAt     DateTime         @updatedAt

  workspace    Workspace                 @relation(fields: [workspaceId], references: [id], onDelete: Cascade)
  participants ConversationParticipant[]
  messages     Message[]

  @@unique([workspaceId, directPairKey])
  @@index([workspaceId, lastMessageAt(sort: Desc)])
}

model ConversationParticipant {
  id             String    @id @default(uuid())
  conversationId String
  userId         String
  lastReadAt     DateTime  @default(now())
  joinedAt       DateTime  @default(now())

  conversation Conversation @relation(fields: [conversationId], references: [id], onDelete: Cascade)
  user         User         @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@unique([conversationId, userId])
  @@index([userId])
}

model Message {
  id              String    @id @default(uuid())
  conversationId  String
  authorId        String
  parentMessageId String?   // null = mensaje principal; UUID = respuesta en hilo
  clientMessageId String    // UUID v4 para idempotencia offline
  content         String
  editedAt        DateTime?
  deletedAt       DateTime?
  createdAt       DateTime  @default(now())

  conversation  Conversation      @relation(fields: [conversationId], references: [id], onDelete: Cascade)
  author        User              @relation(fields: [authorId], references: [id], onDelete: Restrict)
  parentMessage Message?          @relation("MessageThreads", fields: [parentMessageId], references: [id], onDelete: Cascade)
  replies       Message[]         @relation("MessageThreads")
  reactions     MessageReaction[]
  mentions      MessageMention[]

  @@unique([conversationId, authorId, clientMessageId])
  @@index([conversationId, parentMessageId, createdAt(sort: Desc), id(sort: Desc)])
  @@index([parentMessageId, createdAt(sort: Asc)])
  @@index([authorId, createdAt(sort: Desc)])
}

model MessageReaction {
  id        String   @id @default(uuid())
  messageId String
  userId    String
  emoji     String   // Emoji Unicode normalizado (max 16 chars)
  createdAt DateTime @default(now())

  message Message @relation(fields: [messageId], references: [id], onDelete: Cascade)
  user    User    @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@unique([messageId, userId, emoji])
  @@index([messageId])
}

model MessageMention {
  id              String @id @default(uuid())
  messageId       String
  mentionedUserId String

  message       Message @relation(fields: [messageId], references: [id], onDelete: Cascade)
  mentionedUser User    @relation(fields: [mentionedUserId], references: [id], onDelete: Cascade)

  @@unique([messageId, mentionedUserId])
  @@index([mentionedUserId])
}
```

### 3.3 Índice Full-Text Search (Migración SQL dedicada para RF-05)

```sql
ALTER TABLE "Message"
  ADD COLUMN search_vector tsvector
  GENERATED ALWAYS AS (
    to_tsvector('spanish', coalesce(content, ''))
  ) STORED;

CREATE INDEX idx_message_search_vector ON "Message" USING GIN (search_vector);
```

---

## 4. Contratos de API REST (`/api/v1`)

Todas las respuestas siguen el contrato único de `packages/shared/src/types/api-responses.ts`:
* Éxito: `{ "ok": true, "data": <T>, "meta": { "nextCursor"?: string } }`
* Error: `{ "ok": false, "error": { "code": "<ERROR_CODE>", "message": "...", "details"?: [...] } }`

| Módulo | Método y Ruta | Requerimiento | Autorización | Descripción |
| :--- | :--- | :--- | :--- | :--- |
| **Sistema** | `GET /api/v1/health` | RNF-Despliegue | Pública | Verifica conectividad con PostgreSQL y Redis |
| **Auth** | `POST /api/v1/auth/register` | RF-01 | Pública | Registra cuenta, hashea contraseña con Argon2id y emite sesión |
| **Auth** | `POST /api/v1/auth/login` | RF-01 | Pública | Valida credenciales; emite `accessToken` (15m) + `refreshToken` (7d) |
| **Auth** | `POST /api/v1/auth/refresh` | RF-01 | Refresh Token | Rota Refresh Token; revoca familia completa si detecta reuso |
| **Auth** | `POST /api/v1/auth/logout` | RF-01 | Autenticado | Revoca Refresh Token actual y limpia cookie |
| **Auth** | `POST /api/v1/auth/forgot-password` | RF-01 | Pública | Envía enlace con token opaco (30m) vía Mailpit/SMTP (respuesta genérica anti-enumeración) |
| **Auth** | `POST /api/v1/auth/reset-password` | RF-01 | Token Reset | Actualiza contraseña con Argon2id y revoca todos los Refresh Tokens |
| **Users** | `GET /api/v1/users/me` | RF-01 | Autenticado | Retorna perfil del usuario y sus workspaces |
| **Users** | `PATCH /api/v1/users/me` | RF-01 | Autenticado | Edita `displayName` y `status` (`AVAILABLE \| AWAY \| DND`); emite `user:profile_updated` |
| **Users** | `POST /api/v1/users/me/avatar` | RF-01 | Autenticado | Sube imagen (PNG/JPEG/WebP <= 2MB validado por magic bytes) vía `StorageProvider` |
| **Workspaces** | `POST /api/v1/workspaces` | RF-02 | Autenticado | Crea espacio de trabajo y asigna al creador como `ADMIN` |
| **Workspaces** | `GET /api/v1/workspaces` | RF-02 | Autenticado | Lista todos los espacios donde el usuario es miembro |
| **Workspaces** | `GET /api/v1/workspaces/:wid/members` | RF-02 / RF-05 | Miembro `wid` | Lista miembros con estado manual y presencia real (`ONLINE`/`OFFLINE`) |
| **Workspaces** | `POST /api/v1/workspaces/:wid/invitations` | RF-02 | `ADMIN` de `wid` | Crea invitación por `EMAIL` (envía correo) o `LINK` compartible |
| **Workspaces** | `POST /api/v1/invitations/:token/accept` | RF-02 | Autenticado | Valida expiración/usos y añade al usuario como `MEMBER` |
| **Workspaces** | `PATCH /api/v1/workspaces/:wid/members/:uid` | RF-02 | `ADMIN` de `wid` | Cambia rol (`ADMIN`/`MEMBER`) respetando `INV-08` |
| **Conversations** | `GET /api/v1/workspaces/:wid/conversations` | RF-03 / RF-04 | Miembro `wid` | Lista conversaciones del usuario en `wid` con `unreadCount` y último mensaje |
| **Conversations** | `POST /api/v1/workspaces/:wid/conversations/direct` | RF-03 | Miembro `wid` | Crea o recupera (idempotente) DM 1-a-1 con otro miembro de `wid` |
| **Conversations** | `POST /api/v1/workspaces/:wid/conversations/group` | RF-03 | Miembro `wid` | Crea DM grupal de 3 a 8 miembros (todos verificados en `wid`) |
| **Conversations** | `POST /api/v1/conversations/:cid/read` | RF-04 | Participante `cid` | Actualiza `lastReadAt = now()` y sincroniza contador a 0 en todas las sesiones del usuario |
| **Messages** | `GET /api/v1/conversations/:cid/messages` | RF-04 | Participante `cid` | Historial paginado por cursor (`?cursor=<createdAt_id>&limit=30`, max 50) de mensajes raíz + `replyCount` + reacciones |
| **Messages** | `GET /api/v1/conversations/:cid/messages/:mid/thread` | RF-04 | Participante `cid` | Retorna mensaje raíz y respuestas paginadas del hilo |
| **Messages** | `POST /api/v1/conversations/:cid/messages` | RF-04 | Participante `cid` | Fallback HTTP para envío de mensaje (mismo servicio idempotente que WS) |
| **Messages** | `PATCH /api/v1/conversations/:cid/messages/:mid` | RF-04 | Autor + Participante | Edita contenido propio; actualiza `editedAt`; emite `message:updated` |
| **Messages** | `DELETE /api/v1/conversations/:cid/messages/:mid` | RF-04 | Autor + Participante | Eliminación lógica (`deletedAt`); emite `message:deleted` |
| **Messages** | `POST /api/v1/conversations/:cid/messages/:mid/reactions` | RF-04 | Participante `cid` | Toggle de emoji; emite `reaction:updated` |
| **Search** | `GET /api/v1/workspaces/:wid/search/messages` | RF-05 | Miembro `wid` | Busca vía `tsvector` **únicamente** en conversaciones donde el usuario es participante; filtros `q`, `conversationId`, `authorId`, `from`, `to` |
| **Search** | `GET /api/v1/workspaces/:wid/search/users` | RF-05 | Miembro `wid` | Busca miembros del workspace por `displayName` o `username` (`ILIKE` parametrizado) |

---

## 5. Contratos en Tiempo Real (Socket.IO)

### 5.1 Autenticación del Handshake y Salas (Rooms)
* **Handshake:** El cliente envía `auth: { token: accessToken }` (o cookie HttpOnly en web). El middleware `socketAuthMiddleware` valida el JWT antes de aceptar la conexión. Si es inválido o expirado, rechaza con `UNAUTHORIZED`.
* **Salas gestionadas exclusivamente por el servidor:**
  * `user:<userId>`: eventos privados multi-dispositivo del propio usuario (ej. `unread:updated`, `conversation:created`, `session:revoked`).
  * `ws:<workspaceId>`: eventos de presencia (`presence:changed`) y perfil (`user:profile_updated`).
  * `conv:<conversationId>`: mensajes, ediciones, eliminaciones, reacciones e indicador de escritura. El servidor **verifica membresía en BD** antes de unir un socket a cualquier sala `conv:*`.

### 5.2 Catálogo de Eventos Tipados

| Dirección | Evento | Payload clave | Comportamiento / SLA |
| :--- | :--- | :--- | :--- |
| `C -> S` | `workspace:subscribe` | `{ workspaceId }` | Valida membresía, une a `ws:<wid>` y a todas las `conv:<cid>` del usuario en ese espacio |
| `C -> S` | `message:send` | `{ conversationId, clientMessageId, content, parentMessageId? }` + `ack` | Valida pertenencia, guarda idempotente en PostgreSQL, extrae `@menciones`, responde `ack({ ok, message })` y emite `message:created` a `conv:<cid>` (`< 1s`) |
| `C -> S` | `message:edit` | `{ conversationId, messageId, content }` + `ack` | Valida autoría y pertenencia; emite `message:updated` |
| `C -> S` | `message:delete` | `{ conversationId, messageId }` + `ack` | Valida autoría y pertenencia; soft-delete; emite `message:deleted` |
| `C -> S` | `reaction:toggle` | `{ conversationId, messageId, emoji }` + `ack` | Valida pertenencia; inserta/elimina reacción; emite `reaction:updated` |
| `C -> S` | `typing:start` / `typing:stop` | `{ conversationId }` | Valida pertenencia; registra clave TTL 4s en Redis; emite `typing:updated` a los demás participantes |
| `C -> S` | `conversation:read` | `{ conversationId }` | Actualiza `lastReadAt`; emite `unread:updated` a `user:<uid>` (sincroniza Web, Desktop y Mobile) |
| `S -> C` | `message:created` | `{ message, threadParentId? }` | Insertado en tiempo real en la conversación o en el drawer del hilo |
| `S -> C` | `message:updated` | `{ message }` | Actualiza texto y marca `editado` al instante |
| `S -> C` | `message:deleted` | `{ conversationId, messageId, parentMessageId? }` | Reemplaza vista por marcador de mensaje eliminado |
| `S -> C` | `reaction:updated` | `{ conversationId, messageId, reactions }` | Actualiza contadores de emoji en el mensaje |
| `S -> C` | `typing:updated` | `{ conversationId, typingUsers[] }` | Muestra `…está escribiendo` (auto-expira en cliente a los 4.5s como salvaguarda) |
| `S -> C` | `presence:changed` | `{ workspaceId, userId, presence, lastSeenAt }` | Actualiza punto verde/gris en todas las vistas |
| `S -> C` | `unread:updated` | `{ conversationId, unreadCount }` | Mantiene contadores exactos en los 3 clientes |

---

## 6. Arquitectura de Resiliencia, Reconexión y Sincronización `< 1s`

### 6.1 Presupuesto de latencia `< 1000 ms`
1. Validación Zod + verificación de pertenencia (índice único `ConversationParticipant`): `~5–15 ms`
2. Inserción transaccional en PostgreSQL (`Message` + `MessageMention` + update `Conversation.lastMessageAt`): `~15–40 ms`
3. Broadcast vía Redis Adapter -> Socket.IO hacia clientes conectados: `~10–30 ms`
4. Render optimista + reconciliación en cliente: `~15–30 ms`
* **Total esperado en red local/VPS:** `50–150 ms` (margen > 6x por debajo del requisito de `1000 ms`).

### 6.2 Flujo Offline y Reenvío Idempotente (RNF Resiliencia)

```text
Usuario envía mensaje sin red
  -> Cliente crea item en OutboxQueue { clientMessageId: uuid(), status: 'PENDING' }
  -> UI muestra mensaje en estado "Pendiente de envío" (optimistic UI)
  -> Socket.IO detecta retorno de red (backoff: 500ms -> 1s -> 2s -> 5s max)
  -> Evento 'connect':
       1. Re-ejecuta workspace:subscribe
       2. Solicita delta de mensajes perdidos: GET /conversations/:cid/messages?after=<lastSeenTs>
       3. Drena OutboxQueue en orden FIFO emitiendo 'message:send' con el mismo clientMessageId
       4. Si el servidor ya procesó ese clientMessageId, retorna el mensaje existente sin duplicar (INV-06)
       5. Al recibir ack(ok: true), marca item 'DELIVERED' y lo elimina del Outbox
```

### 6.3 Presencia Multi-Dispositivo en Redis
* Clave `presence:sockets:<userId>` (Redis `SET` de `socketId`s activos, TTL renovado por heartbeat cada 25s).
* Al conectar el primer socket (`SCARD == 1`), se emite `presence:changed (ONLINE)` a todos los `ws:<workspaceId>` del usuario.
* Al desconectar un socket, se remueve su `socketId`. Solo si `SCARD == 0`, se agenda un *grace period* de 10 segundos (para absorber recargas F5 o micro-cortes Wi-Fi/4G); si sigue en 0, se persiste `lastSeenAt` en PostgreSQL y se emite `presence:changed (OFFLINE)`.

---

## 7. Estructura del repositorio reflejando la arquitectura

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
