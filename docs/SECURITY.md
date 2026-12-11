# SECURITY.md — Seguridad por Diseño, Autorización y Modelo de Amenazas (`luna`)

## 1. Principios de Seguridad por Diseño

1. **Verificación en el servidor sin excepción (Zero Trust sobre el cliente):** Ningún filtro de UI sustituye la validación de identidad, membresía de workspace o pertenencia a conversación en `apps/api` (HTTP y WebSockets).
2. **Mínimo privilegio:** Un usuario solo accede a recursos de los espacios donde es miembro y únicamente a conversaciones donde existe su registro en `ConversationParticipant`.
3. **Defensa en profundidad:** Validación estricta de esquemas (Zod), consultas parametrizadas (Prisma), sanitización por AST (sin HTML crudo), cabeceras seguras (Helmet) y rate limiting respaldado por Redis.
4. **Cero secretos en repositorio ni logs:** Pino redacta automáticamente `Authorization`, `Cookie`, `password`, `token` y `refreshToken`.

---

## 2. Arquitectura de Autenticación y Gestión de Sesiones (RF-01)

### 2.1 Contraseñas
* **Algoritmo:** `Argon2id` (`memoryCost: 65536` KiB, `timeCost: 3`, `parallelism: 1`).
* **Política mínima:** 10 a 128 caracteres, validación de entropía mínima (al menos una mayúscula, una minúscula y un dígito).
* **Recuperación de contraseña:** Token criptográfico aleatorio de 32 bytes (`crypto.randomBytes(32)`), almacenado en `PasswordResetToken` solo como hash `SHA-256`, expiración estricta de **30 minutos** y uso único. El endpoint `POST /auth/forgot-password` siempre devuelve `200 OK` con mensaje genérico para evitar enumeración de correos.

### 2.2 Tokens de Sesión y Almacenamiento por Plataforma
* **Access Token (JWT HS256):** Duración **15 minutos**. Claims mínimos: `sub` (userId), `jti`, `iat`, `exp`. Nunca contiene contraseñas ni listas gigantes de permisos que queden obsoletas.
* **Refresh Token:** Token opaco de 48 bytes almacenado en PostgreSQL como hash `SHA-256` con `familyId` y expiración de **7 días**.
* **Rotación y detección de robo:** Cada llamada a `/auth/refresh` invalida el refresh token usado y emite uno nuevo dentro del mismo `familyId`. Si un token ya revocado vuelve a presentarse, el servidor **revoca toda la familia de sesiones** y desconecta los sockets del usuario afectado.

| Plataforma | Almacenamiento de Access Token | Almacenamiento de Refresh Token | Protección CSRF |
| :--- | :--- | :--- | :--- |
| **Web** | Memoria JS (Zustand, nunca `localStorage`) | Cookie `HttpOnly`, `Secure` (prod), `SameSite=Lax`, `Path=/api/v1/auth` | Validación estricta de `Origin` + `SameSite=Lax` |
| **Escritorio (Electron)** | Memoria JS del renderer | Cookie `HttpOnly` o almacenamiento seguro vía `safeStorage` | `contextIsolation: true`, `nodeIntegration: false` |
| **Móvil (Expo)** | Memoria JS | `expo-secure-store` (Android Keystore / iOS Keychain) | Autenticación vía header `Authorization: Bearer` (sin cookies) |

---

## 3. Matriz de Autorización RBAC / ABAC (RNF Autorización)

Cada operación ejecuta la cadena de guards: `authMiddleware` -> `workspaceGuard` -> `conversationGuard` (y validación de autoría cuando aplica).

| Operación | Usuario no autenticado | Miembro de otro workspace | Miembro del workspace (NO participante del DM) | Participante del DM (`MEMBER`) | Participante del DM (`ADMIN` del workspace) | Autor del mensaje |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| Crear workspace | ❌ 401 | ✅ | ✅ | ✅ | ✅ | ✅ |
| Invitar miembros / cambiar roles | ❌ 401 | ❌ 403 | ❌ 403 | ❌ 403 | ✅ | ❌ 403 (salvo ADMIN) |
| Crear DM 1:1 o grupal (<= 8) con miembros del workspace | ❌ 401 | ❌ 403 | ✅ | ✅ | ✅ | ✅ |
| Leer mensajes / hilos / reaccionar / escribir (`typing`) | ❌ 401 | ❌ 403 | ❌ 403 | ✅ | ✅ | ✅ |
| Suscribirse a sala WS `conv:<cid>` | ❌ Disconnect | ❌ Error | ❌ Error | ✅ | ✅ | ✅ |
| Buscar mensajes en el workspace (`RF-05`) | ❌ 401 | ❌ 403 | Solo en **sus** DMs | Solo en **sus** DMs | Solo en **sus** DMs | Solo en **sus** DMs |
| Editar o eliminar mensaje (`RF-04`) | ❌ 401 | ❌ 403 | ❌ 403 | ❌ 403 | ❌ 403 | ✅ |

> **Nota crítica sobre Búsqueda (RF-05):** Aunque un usuario sea `ADMIN` del workspace, la consulta SQL de búsqueda **siempre** aplica `INNER JOIN "ConversationParticipant" cp ON cp."conversationId" = m."conversationId" AND cp."userId" = $currentUserId`. Un administrador **nunca** puede leer ni buscar chats privados donde no participa (`RF-03`: "Solo los participantes pueden leer el contenido").

---

## 4. Seguridad en WebSockets (Socket.IO)

1. **Autenticación obligatoria en Handshake:** Si el JWT caduca, el cliente solicita `/auth/refresh` y reconecta con el nuevo token.
2. **Validación por evento:** Cada listener (`message:send`, `message:edit`, `message:delete`, `reaction:toggle`, `typing:start`, `conversation:read`) valida el payload con Zod y ejecuta `assertConversationParticipant(socket.data.userId, conversationId)`.
3. **Revocación instantánea:** Al revocar sesión o remover un miembro de un workspace, el servidor expulsa sus sockets de las salas afectadas (`socket.leave(...)` / `socket.disconnect(true)`).
4. **Rate limiting en tiempo real:** Máximo **20 mensajes / 10 segundos** por usuario y **1 evento `typing:start` cada 2 segundos** mediante contador deslizante en Redis.

---

## 5. Seguridad de Contenido, Archivos y OWASP Top 10

| Riesgo OWASP / STRIDE | Mitigación concreta en `luna` |
| :--- | :--- |
| **A01 Broken Access Control (IDOR)** | UUID v4 no predecibles + `conversationGuard` obligatorio en toda ruta `:cid` y todo evento WS + `INNER JOIN` en búsqueda. |
| **A02 Cryptographic Failures** | Argon2id para contraseñas, SHA-256 para tokens persistidos, TLS 1.3 / WSS con Caddy en despliegue público. |
| **A03 Injection (SQLi / XSS)** | Prisma parametrizado (y `$queryRaw` con tagged templates seguros para FTS). Formato básico renderizado desde AST seguro (`@luna/shared/markdown`): **cero `dangerouslySetInnerHTML`**. Enlaces validados para aceptar únicamente esquemas `http://` y `https://` (bloqueo de `javascript:` y `data:`). |
| **A04 Insecure Design (Abuso de DMs)** | Límite estricto `2 <= participantes <= 8` en backend + verificación de que todos los `participantIds` pertenecen al mismo `workspaceId`. |
| **A05 Security Misconfiguration** | `helmet()` con CSP estricta, CORS por lista blanca explícita (`CORS_ORIGINS`), Electron con `sandbox: true`, `contextIsolation: true` y `nodeIntegration: false`. |
| **A07 Auth Failures (Fuerza bruta)** | Rate limit estricto en `/auth/login` (10 intentos / 15 min por IP+email), `/auth/register` (5 / hora por IP) y `/auth/forgot-password` (3 / 15 min). |
| **Carga de avatares maliciosos (RF-01)** | Límite de **2 MB**, verificación de *magic bytes* con `file-type` (solo `image/png`, `image/jpeg`, `image/webp`), nombre de archivo regenerado como UUID (sin usar nombre original del usuario), servidos con `Content-Disposition: inline` y `X-Content-Type-Options: nosniff`. |

---

## 6. Nota sobre Cifrado de Extremo a Extremo (E2EE)

Conforme al alcance definido del proyecto, el **E2EE queda explícitamente fuera del alcance del MVP**. Los datos se protegen **en tránsito** mediante HTTPS/WSS (TLS 1.3 en producción) y mediante controles estrictos de autenticación y autorización en servidor y base de datos. Esto permite ofrecer búsqueda Full-Text en servidor (`RF-05`) e historial sincronizado multi-dispositivo inmediato sin complejidad de gestión de claves en dispositivos.
