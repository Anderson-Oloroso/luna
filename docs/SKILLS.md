# SKILLS.md — Habilidades Técnicas y Recetas Reutilizables (`luna`)

> Catálogo de patrones de código concretos que humanos y agentes de IA deben replicar en todo el repositorio para mantener uniformidad arquitectónica, seguridad y cobertura `>= 80%`.

---

## Skill 1: Crear un Endpoint REST Seguro con Validación Zod y Guards

**Cuándo usar:** Al agregar cualquier ruta en `apps/api/src/modules/*`.

**Receta estándar:**
1. Definir el esquema Zod en `packages/shared/src/schemas/<modulo>.schema.ts`.
2. Registrar la ruta encadenando los middlewares en orden estricto:
   ```ts
   router.post(
     '/conversations/:cid/messages',
     authMiddleware,                 // 1. Verifica JWT Access -> req.user.id
     rateLimitMiddleware('msg'),     // 2. Protege abuso vía Redis
     conversationGuard,              // 3. Verifica ConversationParticipant en BD (403 si no pertenece)
     validateBody(sendMessageSchema),// 4. Valida payload con Zod compartido (400 si inválido)
     asyncHandler(messagesController.create)
   );
   ```
3. Toda lógica de negocio vive en `*.service.ts` (nunca directamente en el controller Express) para facilitar pruebas unitarias e invocación compartida desde Socket.IO.

---

## Skill 2: Implementar un Handler Socket.IO Idempotente con `ack` (`< 1s`)

**Cuándo usar:** En `apps/api/src/realtime/*.handler.ts` para eventos con mutación de estado.

**Receta estándar:**
```ts
socket.on('message:send', async (rawPayload, ack) => {
  const parsed = sendMessageSchema.safeParse(rawPayload);
  if (!parsed.success) {
    return ack({ ok: false, error: { code: 'VALIDATION_ERROR', details: parsed.error.issues } });
  }

  const userId = socket.data.userId;
  const { conversationId, clientMessageId, content, parentMessageId } = parsed.data;

  try {
    // Validación obligatoria en cada evento (RNF Autorización)
    await assertConversationParticipant(userId, conversationId);

    // Inserción idempotente por (conversationId, authorId, clientMessageId)
    const { message, created } = await messageService.sendIdempotent({
      conversationId,
      authorId: userId,
      clientMessageId,
      content,
      parentMessageId,
    });

    // Confirmar inmediatamente al emisor para limpiar OutboxQueue
    ack({ ok: true, data: message });

    // Emitir solo si fue creación nueva (evita broadcasts duplicados en reintentos)
    if (created) {
      io.to(`conv:${conversationId}`).emit('message:created', {
        message,
        threadParentId: message.parentMessageId ?? undefined,
      });
    }
  } catch (err) {
    return ack(toSocketError(err));
  }
});
```

---

## Skill 3: Búsqueda Full-Text Segura por Conversación en PostgreSQL (`RF-05`)

**Cuándo usar:** En `apps/api/src/modules/search/search.service.ts`.

**Receta estándar:**
* Usar siempre `$queryRaw` con tagged template (nunca concatenación de strings).
* Aplicar siempre `INNER JOIN "ConversationParticipant"` filtrado por `currentUserId` para garantizar `INV-03`.
```ts
const rows = await prisma.$queryRaw`
  SELECT m.id, m."conversationId", m."authorId", m.content, m."createdAt",
         ts_rank(m.search_vector, plainto_tsquery('spanish', ${q})) AS rank
  FROM "Message" m
  INNER JOIN "Conversation" c ON c.id = m."conversationId"
  INNER JOIN "ConversationParticipant" cp
    ON cp."conversationId" = m."conversationId"
   AND cp."userId" = ${currentUserId}
  WHERE c."workspaceId" = ${workspaceId}
    AND m."deletedAt" IS NULL
    AND m.search_vector @@ plainto_tsquery('spanish', ${q})
    AND (${conversationId}::text IS NULL OR m."conversationId" = ${conversationId})
    AND (${authorId}::text IS NULL OR m."authorId" = ${authorId})
    AND (${fromDate}::timestamptz IS NULL OR m."createdAt" >= ${fromDate})
    AND (${toDate}::timestamptz IS NULL OR m."createdAt" <= ${toDate})
  ORDER BY m."createdAt" DESC, m.id DESC
  LIMIT ${limit}
`;
```

---

## Skill 4: Paginación por Cursor sin Duplicados (`RF-04`)

**Cuándo usar:** Al cargar historial de mensajes al desplazarse hacia arriba (`scroll top`).

**Receta estándar:**
* Cursor compuesto base64 de `{ createdAt, id }` (evita saltos si dos mensajes comparten el mismo milisegundo).
* Pedir `limit + 1` registros ordenados por `(createdAt DESC, id DESC)`; si vuelven `limit + 1`, devolver los primeros `limit` y construir `nextCursor` con el último elemento devuelto.
* En el cliente, combinar con `useInfiniteQuery` de TanStack Query preservando la posición del scroll al anteponer mensajes antiguos.

---

## Skill 5: Renderizado Seguro de Formato Básico en Web y Móvil

**Cuándo usar:** Al renderizar `Message.content` en `apps/web` y `apps/mobile`.

**Receta estándar:**
1. Llamar a `parseMessageContent(content)` de `@luna/shared/markdown`.
2. Iterar los tokens tipados:
   * `text` -> texto plano escapado automáticamente por React / `<Text>`.
   * `bold` -> `<strong>` (Web) / `<Text style={styles.bold}>` (Móvil).
   * `italic` -> `<em>` (Web) / `<Text style={styles.italic}>` (Móvil).
   * `code` -> `<code>` (Web) / `<Text style={styles.code}>` (Móvil).
   * `link` -> `<a href={url} target="_blank" rel="noopener noreferrer">` (Web) / `Linking.openURL(url)` (Móvil), garantizando protocolo `http:`/`https:`.
   * `mention` -> `<span className="mention">@{username}</span>` resaltado con `--luna-accent` (`#38BDF8`).

---

## Skill 6: Pruebas de Integración REST + Socket.IO para Mantener `>= 80%`

**Cuándo usar:** Al finalizar cada módulo en `apps/api/tests/`.

**Lista mínima de pruebas por módulo:**
1. **Caso feliz:** Valida estado HTTP `200`/`201`, contrato `{ ok: true, data }` y persistencia en BD.
2. **Validación Zod:** Payload malformado retorna `400` con `VALIDATION_ERROR`.
3. **Autorización negativa:** Usuario no autenticado (`401`) y usuario autenticado ajeno a la conversación/workspace (`403`).
4. **Invariantes de borde:** Ej. DM grupal con 9 miembros (`400`), editar mensaje ajeno (`403`), degradar último `ADMIN` (`409`), reenvío duplicado con igual `clientMessageId` (1 sola fila en BD).
5. **Latencia tiempo real:** Test con dos instancias `socket.io-client` midiendo `Date.now() - sentAt < 1000` en recepción de `message:created`.
