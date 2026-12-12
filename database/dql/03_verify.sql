-- =============================================================================
-- luna — DQL Consultas Básicas de Verificación e Invariantes (03_verify.sql)
-- Verifica: conteos por tabla, INV-01, INV-02, INV-03, INV-05, INV-06, INV-08
-- =============================================================================

-- 1. Conteo general de registros por tabla (deben existir las 11 tablas)
SELECT 'User'                    AS tabla, COUNT(*) AS total FROM "User"
UNION ALL SELECT 'RefreshToken',            COUNT(*) FROM "RefreshToken"
UNION ALL SELECT 'PasswordResetToken',      COUNT(*) FROM "PasswordResetToken"
UNION ALL SELECT 'Workspace',               COUNT(*) FROM "Workspace"
UNION ALL SELECT 'WorkspaceMember',         COUNT(*) FROM "WorkspaceMember"
UNION ALL SELECT 'WorkspaceInvitation',     COUNT(*) FROM "WorkspaceInvitation"
UNION ALL SELECT 'Conversation',            COUNT(*) FROM "Conversation"
UNION ALL SELECT 'ConversationParticipant', COUNT(*) FROM "ConversationParticipant"
UNION ALL SELECT 'Message',                 COUNT(*) FROM "Message"
UNION ALL SELECT 'MessageReaction',         COUNT(*) FROM "MessageReaction"
UNION ALL SELECT 'MessageMention',          COUNT(*) FROM "MessageMention"
ORDER BY tabla;

-- 2. INV-01: Aislamiento de Workspace (debe devolver 0 filas)
-- Todo participante de una conversación debe ser miembro activo del mismo workspace.
SELECT
  cp."conversationId",
  c."workspaceId",
  cp."userId"
FROM "ConversationParticipant" cp
INNER JOIN "Conversation" c ON c."id" = cp."conversationId"
LEFT JOIN "WorkspaceMember" wm
  ON wm."workspaceId" = c."workspaceId"
 AND wm."userId" = cp."userId"
WHERE wm."id" IS NULL;

-- 3. INV-02: Cardinalidad válida en DMs (DIRECT = 2; GROUP_DM entre 3 y 8) (debe devolver 0 filas)
SELECT
  c."id",
  c."type",
  COUNT(cp."id") AS participantes
FROM "Conversation" c
LEFT JOIN "ConversationParticipant" cp ON cp."conversationId" = c."id"
GROUP BY c."id", c."type"
HAVING (c."type" = 'DIRECT'   AND COUNT(cp."id") <> 2)
    OR (c."type" = 'GROUP_DM' AND (COUNT(cp."id") < 3 OR COUNT(cp."id") > 8));

-- 4. INV-05: Profundidad máxima de hilos = 1 (debe devolver 0 filas)
SELECT
  reply."id"              AS reply_id,
  reply."parentMessageId" AS parent_id,
  parent."parentMessageId" AS grandparent_id
FROM "Message" reply
INNER JOIN "Message" parent ON parent."id" = reply."parentMessageId"
WHERE parent."parentMessageId" IS NOT NULL
   OR reply."conversationId" <> parent."conversationId";

-- 5. INV-08: Todo workspace conserva al menos 1 ADMIN (debe devolver 0 filas)
SELECT w."id", w."slug"
FROM "Workspace" w
LEFT JOIN "WorkspaceMember" wm
  ON wm."workspaceId" = w."id" AND wm."role" = 'ADMIN'
GROUP BY w."id", w."slug"
HAVING COUNT(wm."id") < 1;

-- 6. RF-04: Contador de mensajes no leídos por usuario y conversación (para @elena)
SELECT
  u."username",
  w."slug" AS workspace,
  COALESCE(c."name", c."type"::text) AS conversacion,
  COUNT(m."id") FILTER (WHERE m."createdAt" > cp."lastReadAt" AND m."deletedAt" IS NULL) AS no_leidos
FROM "ConversationParticipant" cp
INNER JOIN "User" u ON u."id" = cp."userId"
INNER JOIN "Conversation" c ON c."id" = cp."conversationId"
INNER JOIN "Workspace" w ON w."id" = c."workspaceId"
LEFT JOIN "Message" m ON m."conversationId" = c."id" AND m."parentMessageId" IS NULL
WHERE u."username" = 'elena'
GROUP BY u."username", w."slug", c."id", c."name", c."type", cp."lastReadAt"
ORDER BY no_leidos DESC, conversacion;

-- 7. RF-05 + INV-03: Búsqueda Full-Text en español usando índice GIN solo en DMs de @diego
-- (@diego NO participa en Elena<->Sofia ni en Proyecto Aurora, así que solo debe ver el hit de Equipo MVP)
SELECT
  m."id",
  c."id" AS conversation_id,
  u."username" AS autor,
  m."content",
  ts_rank(m."search_vector", plainto_tsquery('spanish', 'PostgreSQL')) AS rank
FROM "Message" m
INNER JOIN "User" u ON u."id" = m."authorId"
INNER JOIN "Conversation" c ON c."id" = m."conversationId"
INNER JOIN "ConversationParticipant" cp
  ON cp."conversationId" = m."conversationId"
 AND cp."userId" = '10000000-0000-4000-8000-000000000004' -- @diego
WHERE c."workspaceId" = '20000000-0000-4000-8000-000000000001' -- Luna Core
  AND m."deletedAt" IS NULL
  AND m."search_vector" @@ plainto_tsquery('spanish', 'PostgreSQL')
ORDER BY m."createdAt" DESC, m."id" DESC
LIMIT 5;

-- 8. Verificación del índice GIN y columna generada search_vector
SELECT
  indexname,
  indexdef
FROM pg_indexes
WHERE tablename = 'Message'
  AND indexname = 'idx_message_search_vector';
