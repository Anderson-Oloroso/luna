-- =============================================================================
-- luna — DML Datos Semilla Deterministas e Idempotentes (02_seed.sql)
-- Escenario base: docs/STACK_TECH.md §4 (2 workspaces, 5 usuarios, DMs, hilos)
-- Nota: apps/api/prisma/seed.ts recalcula el hash Argon2id en tiempo de ejecución.
-- =============================================================================

BEGIN;

-- -----------------------------------------------------------------------------
-- 1. Usuarios semilla (5 cuentas)
-- -----------------------------------------------------------------------------
INSERT INTO "User" ("id", "email", "username", "displayName", "passwordHash", "status", "lastSeenAt")
VALUES
  ('10000000-0000-4000-8000-000000000001', 'elena@luna.local',  'elena',  'Elena Morales',  '$argon2id$v=19$m=65536,t=3,p=1$c2VlZF9sdW5hXzIwMjY$J1f1z4nY5yO0v7rR3k8L2pQ9xT6wB4mN8vC2zX7yK1s', 'AVAILABLE', NOW() - INTERVAL '2 minutes'),
  ('10000000-0000-4000-8000-000000000002', 'mateo@luna.local',  'mateo',  'Mateo Silva',    '$argon2id$v=19$m=65536,t=3,p=1$c2VlZF9sdW5hXzIwMjY$J1f1z4nY5yO0v7rR3k8L2pQ9xT6wB4mN8vC2zX7yK1s', 'AVAILABLE', NOW() - INTERVAL '1 minute'),
  ('10000000-0000-4000-8000-000000000003', 'sofia@luna.local',  'sofia',  'Sofía Reyes',    '$argon2id$v=19$m=65536,t=3,p=1$c2VlZF9sdW5hXzIwMjY$J1f1z4nY5yO0v7rR3k8L2pQ9xT6wB4mN8vC2zX7yK1s', 'AWAY',      NOW() - INTERVAL '15 minutes'),
  ('10000000-0000-4000-8000-000000000004', 'diego@luna.local',  'diego',  'Diego Vargas',   '$argon2id$v=19$m=65536,t=3,p=1$c2VlZF9sdW5hXzIwMjY$J1f1z4nY5yO0v7rR3k8L2pQ9xT6wB4mN8vC2zX7yK1s', 'DND',       NOW() - INTERVAL '30 minutes'),
  ('10000000-0000-4000-8000-000000000005', 'camila@luna.local', 'camila', 'Camila Navarro', '$argon2id$v=19$m=65536,t=3,p=1$c2VlZF9sdW5hXzIwMjY$J1f1z4nY5yO0v7rR3k8L2pQ9xT6wB4mN8vC2zX7yK1s', 'AVAILABLE', NOW() - INTERVAL '5 minutes')
ON CONFLICT ("email") DO NOTHING;

-- -----------------------------------------------------------------------------
-- 2. Espacios de trabajo (2 workspaces)
-- -----------------------------------------------------------------------------
INSERT INTO "Workspace" ("id", "name", "slug", "createdBy")
VALUES
  ('20000000-0000-4000-8000-000000000001', 'Luna Core',       'luna-core',       '10000000-0000-4000-8000-000000000001'),
  ('20000000-0000-4000-8000-000000000002', 'Proyecto Aurora', 'proyecto-aurora', '10000000-0000-4000-8000-000000000002')
ON CONFLICT ("slug") DO NOTHING;

-- -----------------------------------------------------------------------------
-- 3. Membresías (Luna Core: 5 miembros; Proyecto Aurora: 4 miembros sin @diego)
-- -----------------------------------------------------------------------------
INSERT INTO "WorkspaceMember" ("id", "workspaceId", "userId", "role")
VALUES
  -- Luna Core
  ('21000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', 'ADMIN'),
  ('21000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002', 'MEMBER'),
  ('21000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000003', 'MEMBER'),
  ('21000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000004', 'MEMBER'),
  ('21000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000005', 'MEMBER'),
  -- Proyecto Aurora (@diego excluido para validar INV-01)
  ('21000000-0000-4000-8000-000000000006', '20000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000002', 'ADMIN'),
  ('21000000-0000-4000-8000-000000000007', '20000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000001', 'MEMBER'),
  ('21000000-0000-4000-8000-000000000008', '20000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000003', 'MEMBER'),
  ('21000000-0000-4000-8000-000000000009', '20000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000005', 'MEMBER')
ON CONFLICT ("workspaceId", "userId") DO NOTHING;

-- -----------------------------------------------------------------------------
-- 4. Conversaciones DMs (1:1 y grupal)
-- -----------------------------------------------------------------------------
INSERT INTO "Conversation" ("id", "workspaceId", "type", "name", "directPairKey", "lastMessageAt")
VALUES
  -- DM 1:1 Elena <-> Mateo (Luna Core)
  ('30000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001', 'DIRECT',   NULL,         '10000000-0000-4000-8000-000000000001:10000000-0000-4000-8000-000000000002', NOW() - INTERVAL '5 minutes'),
  -- DM 1:1 Elena <-> Sofia (Luna Core - 3 no leidos para Elena)
  ('30000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000001', 'DIRECT',   NULL,         '10000000-0000-4000-8000-000000000001:10000000-0000-4000-8000-000000000003', NOW() - INTERVAL '3 minutes'),
  -- DM grupal Equipo MVP (4 miembros en Luna Core)
  ('30000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000001', 'GROUP_DM', 'Equipo MVP', NULL, NOW() - INTERVAL '1 minute'),
  -- DM 1:1 Mateo <-> Camila en Proyecto Aurora (aislamiento INV-01)
  ('30000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000002', 'DIRECT',   NULL,         '10000000-0000-4000-8000-000000000002:10000000-0000-4000-8000-000000000005', NOW() - INTERVAL '10 minutes')
ON CONFLICT ("id") DO NOTHING;

-- -----------------------------------------------------------------------------
-- 5. Participantes de conversaciones y cursores lastReadAt
-- -----------------------------------------------------------------------------
INSERT INTO "ConversationParticipant" ("id", "conversationId", "userId", "lastReadAt")
VALUES
  -- DM Elena <-> Mateo
  ('31000000-0000-4000-8000-000000000001', '30000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', NOW()),
  ('31000000-0000-4000-8000-000000000002', '30000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002', NOW()),
  -- DM Elena <-> Sofia (Elena con 3 mensajes sin leer posteriores a hace 20 minutos)
  ('31000000-0000-4000-8000-000000000003', '30000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000001', NOW() - INTERVAL '20 minutes'),
  ('31000000-0000-4000-8000-000000000004', '30000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000003', NOW()),
  -- DM Grupal Equipo MVP
  ('31000000-0000-4000-8000-000000000005', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000001', NOW()),
  ('31000000-0000-4000-8000-000000000006', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000002', NOW()),
  ('31000000-0000-4000-8000-000000000007', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000003', NOW()),
  ('31000000-0000-4000-8000-000000000008', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000004', NOW()),
  -- DM Proyecto Aurora (Mateo <-> Camila)
  ('31000000-0000-4000-8000-000000000009', '30000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000002', NOW()),
  ('31000000-0000-4000-8000-000000000010', '30000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000005', NOW())
ON CONFLICT ("conversationId", "userId") DO NOTHING;

-- -----------------------------------------------------------------------------
-- 6. Mensajes históricos (45 mensajes en DM Elena <-> Mateo para paginación)
-- -----------------------------------------------------------------------------
INSERT INTO "Message" ("id", "conversationId", "authorId", "parentMessageId", "clientMessageId", "content", "createdAt")
SELECT
  ('40000000-0000-4000-8000-' || lpad(g::text, 12, '0'))::uuid,
  '30000000-0000-4000-8000-000000000001',
  CASE WHEN g % 2 = 1
    THEN '10000000-0000-4000-8000-000000000001'::uuid
    ELSE '10000000-0000-4000-8000-000000000002'::uuid
  END,
  NULL,
  'seed-elena-mateo-' || lpad(g::text, 3, '0'),
  format('Mensaje histórico #%s sobre la arquitectura en tiempo real de **luna** (`< 1s`).', g),
  NOW() - ((60 - g) * INTERVAL '1 minute')
FROM generate_series(1, 45) AS g
ON CONFLICT ("conversationId", "authorId", "clientMessageId") DO NOTHING;

-- -----------------------------------------------------------------------------
-- 7. Mensajes no leídos (3 mensajes en DM Elena <-> Sofia)
-- -----------------------------------------------------------------------------
INSERT INTO "Message" ("id", "conversationId", "authorId", "parentMessageId", "clientMessageId", "content", "createdAt")
VALUES
  ('41000000-0000-4000-8000-000000000001', '30000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000003', NULL, 'seed-sofia-unread-1', 'Hola Elena, revisé el diagrama entidad-relación de PostgreSQL 16.', NOW() - INTERVAL '9 minutes'),
  ('41000000-0000-4000-8000-000000000002', '30000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000003', NULL, 'seed-sofia-unread-2', '¿Confirmamos el índice **GIN** para búsqueda en español?', NOW() - INTERVAL '6 minutes'),
  ('41000000-0000-4000-8000-000000000003', '30000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000003', NULL, 'seed-sofia-unread-3', 'Quedo atenta para probar el flujo offline con `OutboxQueue`.', NOW() - INTERVAL '3 minutes')
ON CONFLICT ("conversationId", "authorId", "clientMessageId") DO NOTHING;

-- -----------------------------------------------------------------------------
-- 8. DM grupal Equipo MVP: mensaje raíz + mención + reacciones + hilo (6 respuestas)
-- -----------------------------------------------------------------------------
INSERT INTO "Message" ("id", "conversationId", "authorId", "parentMessageId", "clientMessageId", "content", "createdAt")
VALUES
  ('42000000-0000-4000-8000-000000000001', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000001', NULL, 'seed-group-root-1', '**Sprint Fase 0 abierto**: @mateo revisa `docker compose up -d` y https://github.com/Anderson-Oloroso/luna', NOW() - INTERVAL '15 minutes'),
  ('42000000-0000-4000-8000-000000000002', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000002', '42000000-0000-4000-8000-000000000001', 'seed-group-reply-1', 'Contenedores PostgreSQL 16, Redis 7 y Mailpit sanos en `luna_net`.', NOW() - INTERVAL '12 minutes'),
  ('42000000-0000-4000-8000-000000000003', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000003', '42000000-0000-4000-8000-000000000001', 'seed-group-reply-2', 'Consultas de verificación `03_verify.sql` validadas sin duplicados.', NOW() - INTERVAL '10 minutes'),
  ('42000000-0000-4000-8000-000000000004', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000004', '42000000-0000-4000-8000-000000000001', 'seed-group-reply-3', 'Esquema Prisma sincronizado con las *11 tablas* del ERD.', NOW() - INTERVAL '8 minutes'),
  ('42000000-0000-4000-8000-000000000005', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000001', '42000000-0000-4000-8000-000000000001', 'seed-group-reply-4', 'Excelente, mantenemos latencia objetivo `< 1s` desde el primer día.', NOW() - INTERVAL '6 minutes'),
  ('42000000-0000-4000-8000-000000000006', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000002', '42000000-0000-4000-8000-000000000001', 'seed-group-reply-5', 'Listo para pruebas de reconexión idempotente con `clientMessageId`.', NOW() - INTERVAL '4 minutes'),
  ('42000000-0000-4000-8000-000000000007', '30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000003', '42000000-0000-4000-8000-000000000001', 'seed-group-reply-6', 'Cerrando hilo de verificación inicial.', NOW() - INTERVAL '1 minute')
ON CONFLICT ("conversationId", "authorId", "clientMessageId") DO NOTHING;

-- DM aislado en Proyecto Aurora
INSERT INTO "Message" ("id", "conversationId", "authorId", "parentMessageId", "clientMessageId", "content", "createdAt")
VALUES
  ('43000000-0000-4000-8000-000000000001', '30000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000002', NULL, 'seed-aurora-dm-1', 'Mensaje aislado dentro de **Proyecto Aurora** para comprobar `INV-01`.', NOW() - INTERVAL '10 minutes')
ON CONFLICT ("conversationId", "authorId", "clientMessageId") DO NOTHING;

-- Mención @mateo y reacciones
INSERT INTO "MessageMention" ("id", "messageId", "mentionedUserId")
VALUES
  ('50000000-0000-4000-8000-000000000001', '42000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002')
ON CONFLICT ("messageId", "mentionedUserId") DO NOTHING;

INSERT INTO "MessageReaction" ("id", "messageId", "userId", "emoji")
VALUES
  ('60000000-0000-4000-8000-000000000001', '42000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002', '🚀'),
  ('60000000-0000-4000-8000-000000000002', '42000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000003', '👀'),
  ('60000000-0000-4000-8000-000000000003', '42000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000004', '✅')
ON CONFLICT ("messageId", "userId", "emoji") DO NOTHING;

COMMIT;
