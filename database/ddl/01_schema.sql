-- =============================================================================
-- luna — DDL PostgreSQL 16 (01_schema.sql)
-- Fuente de verdad: docs/ARCHITECTURE.md & apps/api/prisma/schema.prisma
-- 11 tablas relacionales normalizadas + tsvector GENERATED + índice GIN
-- =============================================================================

BEGIN;

-- -----------------------------------------------------------------------------
-- 1. Tipos enumerados (idempotentes)
-- -----------------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE "UserStatus" AS ENUM ('AVAILABLE', 'AWAY', 'DND');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE "WorkspaceRole" AS ENUM ('ADMIN', 'MEMBER');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE "ConversationType" AS ENUM ('DIRECT', 'GROUP_DM');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE "InvitationType" AS ENUM ('EMAIL', 'LINK');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- -----------------------------------------------------------------------------
-- 2. Módulo Auth y Usuarios (RF-01)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS "User" (
  "id"           UUID         NOT NULL DEFAULT gen_random_uuid(),
  "email"        TEXT         NOT NULL,
  "username"     TEXT         NOT NULL,
  "displayName"  TEXT         NOT NULL,
  "passwordHash" TEXT         NOT NULL,
  "avatarUrl"    TEXT,
  "status"       "UserStatus" NOT NULL DEFAULT 'AVAILABLE',
  "lastSeenAt"   TIMESTAMPTZ(3),
  "createdAt"    TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt"    TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "User_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "User_email_key" UNIQUE ("email"),
  CONSTRAINT "User_username_key" UNIQUE ("username")
);

CREATE INDEX IF NOT EXISTS "User_displayName_idx" ON "User" ("displayName");

CREATE TABLE IF NOT EXISTS "RefreshToken" (
  "id"          UUID           NOT NULL DEFAULT gen_random_uuid(),
  "userId"      UUID           NOT NULL,
  "tokenHash"   TEXT           NOT NULL,
  "familyId"    TEXT           NOT NULL,
  "deviceLabel" TEXT,
  "expiresAt"   TIMESTAMPTZ(3) NOT NULL,
  "revokedAt"   TIMESTAMPTZ(3),
  "createdAt"   TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "RefreshToken_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "RefreshToken_tokenHash_key" UNIQUE ("tokenHash"),
  CONSTRAINT "RefreshToken_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "RefreshToken_userId_idx" ON "RefreshToken" ("userId");
CREATE INDEX IF NOT EXISTS "RefreshToken_familyId_idx" ON "RefreshToken" ("familyId");

CREATE TABLE IF NOT EXISTS "PasswordResetToken" (
  "id"        UUID           NOT NULL DEFAULT gen_random_uuid(),
  "userId"    UUID           NOT NULL,
  "tokenHash" TEXT           NOT NULL,
  "expiresAt" TIMESTAMPTZ(3) NOT NULL,
  "usedAt"    TIMESTAMPTZ(3),
  "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "PasswordResetToken_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "PasswordResetToken_tokenHash_key" UNIQUE ("tokenHash"),
  CONSTRAINT "PasswordResetToken_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "PasswordResetToken_userId_idx" ON "PasswordResetToken" ("userId");

-- -----------------------------------------------------------------------------
-- 3. Módulo Espacios de Trabajo e Invitaciones (RF-02)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS "Workspace" (
  "id"        UUID           NOT NULL DEFAULT gen_random_uuid(),
  "name"      TEXT           NOT NULL,
  "slug"      TEXT           NOT NULL,
  "createdBy" TEXT           NOT NULL,
  "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "Workspace_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "Workspace_slug_key" UNIQUE ("slug")
);

CREATE TABLE IF NOT EXISTS "WorkspaceMember" (
  "id"          UUID            NOT NULL DEFAULT gen_random_uuid(),
  "workspaceId" UUID            NOT NULL,
  "userId"      UUID            NOT NULL,
  "role"        "WorkspaceRole" NOT NULL DEFAULT 'MEMBER',
  "joinedAt"    TIMESTAMPTZ(3)  NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "WorkspaceMember_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "WorkspaceMember_workspaceId_userId_key" UNIQUE ("workspaceId", "userId"),
  CONSTRAINT "WorkspaceMember_workspaceId_fkey"
    FOREIGN KEY ("workspaceId") REFERENCES "Workspace"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "WorkspaceMember_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "WorkspaceMember_userId_idx" ON "WorkspaceMember" ("userId");

CREATE TABLE IF NOT EXISTS "WorkspaceInvitation" (
  "id"          UUID             NOT NULL DEFAULT gen_random_uuid(),
  "workspaceId" UUID             NOT NULL,
  "invitedById" UUID             NOT NULL,
  "type"        "InvitationType" NOT NULL,
  "email"       TEXT,
  "tokenHash"   TEXT             NOT NULL,
  "maxUses"     INTEGER,
  "usedCount"   INTEGER          NOT NULL DEFAULT 0,
  "expiresAt"   TIMESTAMPTZ(3)   NOT NULL,
  "revokedAt"   TIMESTAMPTZ(3),
  "createdAt"   TIMESTAMPTZ(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "WorkspaceInvitation_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "WorkspaceInvitation_tokenHash_key" UNIQUE ("tokenHash"),
  CONSTRAINT "WorkspaceInvitation_email_required_chk"
    CHECK ("type" <> 'EMAIL' OR "email" IS NOT NULL),
  CONSTRAINT "WorkspaceInvitation_workspaceId_fkey"
    FOREIGN KEY ("workspaceId") REFERENCES "Workspace"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "WorkspaceInvitation_invitedById_fkey"
    FOREIGN KEY ("invitedById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "WorkspaceInvitation_workspaceId_idx" ON "WorkspaceInvitation" ("workspaceId");

-- -----------------------------------------------------------------------------
-- 4. Módulo Chats Privados DMs (RF-03)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS "Conversation" (
  "id"            UUID               NOT NULL DEFAULT gen_random_uuid(),
  "workspaceId"   UUID               NOT NULL,
  "type"          "ConversationType" NOT NULL,
  "name"          TEXT,
  "directPairKey" TEXT,
  "lastMessageAt" TIMESTAMPTZ(3),
  "createdAt"     TIMESTAMPTZ(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt"     TIMESTAMPTZ(3)     NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "Conversation_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "Conversation_workspaceId_directPairKey_key" UNIQUE ("workspaceId", "directPairKey"),
  CONSTRAINT "Conversation_direct_pair_key_chk"
    CHECK (
      ("type" = 'DIRECT' AND "directPairKey" IS NOT NULL) OR
      ("type" = 'GROUP_DM' AND "directPairKey" IS NULL)
    ),
  CONSTRAINT "Conversation_workspaceId_fkey"
    FOREIGN KEY ("workspaceId") REFERENCES "Workspace"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "Conversation_workspaceId_lastMessageAt_idx"
  ON "Conversation" ("workspaceId", "lastMessageAt" DESC);

CREATE TABLE IF NOT EXISTS "ConversationParticipant" (
  "id"             UUID           NOT NULL DEFAULT gen_random_uuid(),
  "conversationId" UUID           NOT NULL,
  "userId"         UUID           NOT NULL,
  "lastReadAt"     TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "joinedAt"       TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "ConversationParticipant_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "ConversationParticipant_conversationId_userId_key" UNIQUE ("conversationId", "userId"),
  CONSTRAINT "ConversationParticipant_conversationId_fkey"
    FOREIGN KEY ("conversationId") REFERENCES "Conversation"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "ConversationParticipant_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "ConversationParticipant_userId_idx"
  ON "ConversationParticipant" ("userId");

-- -----------------------------------------------------------------------------
-- 5. Módulo Mensajería, Hilos, Reacciones, Menciones y FTS (RF-04 / RF-05)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS "Message" (
  "id"              UUID           NOT NULL DEFAULT gen_random_uuid(),
  "conversationId"  UUID           NOT NULL,
  "authorId"        UUID           NOT NULL,
  "parentMessageId" UUID,
  "clientMessageId" TEXT           NOT NULL,
  "content"         TEXT           NOT NULL,
  "search_vector"   TSVECTOR       GENERATED ALWAYS AS (to_tsvector('spanish', coalesce("content", ''))) STORED,
  "editedAt"        TIMESTAMPTZ(3),
  "deletedAt"       TIMESTAMPTZ(3),
  "createdAt"       TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "Message_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "Message_conversationId_authorId_clientMessageId_key"
    UNIQUE ("conversationId", "authorId", "clientMessageId"),
  CONSTRAINT "Message_conversationId_fkey"
    FOREIGN KEY ("conversationId") REFERENCES "Conversation"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "Message_authorId_fkey"
    FOREIGN KEY ("authorId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT "Message_parentMessageId_fkey"
    FOREIGN KEY ("parentMessageId") REFERENCES "Message"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "Message_conversationId_parentMessageId_createdAt_id_idx"
  ON "Message" ("conversationId", "parentMessageId", "createdAt" DESC, "id" DESC);

CREATE INDEX IF NOT EXISTS "Message_parentMessageId_createdAt_idx"
  ON "Message" ("parentMessageId", "createdAt" ASC);

CREATE INDEX IF NOT EXISTS "Message_authorId_createdAt_idx"
  ON "Message" ("authorId", "createdAt" DESC);

CREATE INDEX IF NOT EXISTS "idx_message_search_vector"
  ON "Message" USING GIN ("search_vector");

CREATE TABLE IF NOT EXISTS "MessageReaction" (
  "id"        UUID           NOT NULL DEFAULT gen_random_uuid(),
  "messageId" UUID           NOT NULL,
  "userId"    UUID           NOT NULL,
  "emoji"     VARCHAR(16)    NOT NULL,
  "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "MessageReaction_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "MessageReaction_messageId_userId_emoji_key" UNIQUE ("messageId", "userId", "emoji"),
  CONSTRAINT "MessageReaction_messageId_fkey"
    FOREIGN KEY ("messageId") REFERENCES "Message"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "MessageReaction_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "MessageReaction_messageId_idx" ON "MessageReaction" ("messageId");

CREATE TABLE IF NOT EXISTS "MessageMention" (
  "id"              UUID NOT NULL DEFAULT gen_random_uuid(),
  "messageId"       UUID NOT NULL,
  "mentionedUserId" UUID NOT NULL,

  CONSTRAINT "MessageMention_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "MessageMention_messageId_mentionedUserId_key" UNIQUE ("messageId", "mentionedUserId"),
  CONSTRAINT "MessageMention_messageId_fkey"
    FOREIGN KEY ("messageId") REFERENCES "Message"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "MessageMention_mentionedUserId_fkey"
    FOREIGN KEY ("mentionedUserId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "MessageMention_mentionedUserId_idx"
  ON "MessageMention" ("mentionedUserId");

COMMIT;
