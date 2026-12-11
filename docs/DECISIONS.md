# DECISIONS.md — Registro de Decisiones Arquitectónicas (ADRs) de `luna`

> Este registro documenta las **11 decisiones arquitectónicas y tecnológicas** que fundamentan el MVP de **luna**. Ninguna decisión puede revertirse sin crear un nuevo ADR que reemplace explícitamente al anterior (`Superseded by ADR-XXX`).

---

## Índice de ADRs

| ID | Título | Estado | Impacto principal |
| :--- | :--- | :--- | :--- |
| **ADR-001** | Monorepo TypeScript con `pnpm Workspaces` + `Turborepo` | Aceptada | Objetivo 4 (código compartido) |
| **ADR-002** | Servidor único modular (`Node.js 22 + Express 4.21 + Socket.IO 4.x`) | Aceptada | Objetivo 1 y 5 (latencia `< 1s`) |
| **ADR-003** | PostgreSQL 16 + Prisma ORM + Full-Text Search nativo (`tsvector`/`GIN`) | Aceptada | Objetivo 2 y RF-05 sin servicios externos |
| **ADR-004** | Redis 7 para presencia multi-sesión, `typing`, rate limit y Redis Adapter | Aceptada | RF-01, RF-04 y escalabilidad WS |
| **ADR-005** | React 19 + Vite + Electron para Web y Escritorio (en lugar de Vue/Tauri) | Aceptada | Objetivo 4 (~95% código compartido) y portabilidad |
| **ADR-006** | React Native + Expo SDK 52+ para cliente Móvil Android (y opcional iOS) | Aceptada | Alcance móvil + consumo directo `@luna/shared` |
| **ADR-007** | Seguridad de sesiones: Argon2id + JWT Access (15m) + Refresh rotativo en BD | Aceptada | Objetivo 3 y RF-01 |
| **ADR-008** | Resiliencia offline: Outbox FIFO + `clientMessageId` (UUID v4) idempotente | Aceptada | RNF Resiliencia (cero duplicados) |
| **ADR-009** | Formato de mensajes seguro vía AST compartido (`@luna/shared/markdown`) | Aceptada | RF-04 y prevención XSS en 3 plataformas |
| **ADR-010** | Correo local con Mailpit y avatares en volumen Docker (`StorageProvider`) | Aceptada | RNF Despliegue local y cero integraciones externas |
| **ADR-011** | Vitest + Supertest + `socket.io-client` con umbral bloqueante `>= 80%` | Aceptada | RNF Calidad en `apps/api` |

---

## ADR-001: Monorepo TypeScript con `pnpm Workspaces` y `Turborepo`
* **Estado:** Aceptada
* **Contexto:** `luna` requiere un backend y tres clientes (Web, Escritorio, Móvil) compartiendo la mayor cantidad posible de código (Objetivo 4) y evitando desincronización de contratos entre desarrolladores humanos y agentes de IA.
* **Alternativas evaluadas:**
  1. Repositorios separados por plataforma (descartada: obliga a publicar versiones npm internas o duplicar tipos, esquemas Zod y eventos Socket.IO).
  2. Nx (descartada: mayor complejidad de configuración para un MVP frente a Turborepo).
* **Decisión:** Adoptar un monorepo único 100% TypeScript (`strict: true`) gestionado con `pnpm Workspaces` y `Turborepo`, centralizando contratos, validaciones, parser de texto, cola offline y fábrica de Socket.IO en `packages/shared`.
* **Consecuencias:**
  * (+) Cambios en contratos de API o Socket.IO producen errores de compilación inmediatos en todos los clientes afectados.
  * (-) Requiere configurar `metro.config.js` en `apps/mobile` para resolver symlinks de `pnpm`.

---

## ADR-002: Servidor único Monolito Modular (`Node.js 22 + Express + Socket.IO`)
* **Estado:** Aceptada
* **Contexto:** El proyecto demanda un mismo servidor que respalde las tres plataformas con comunicación bidireccional en tiempo real (`< 1s`) y despliegue sencillo en la máquina del evaluador.
* **Alternativas evaluadas:**
  1. Microservicios independientes (descartada: sobre-ingeniería para el MVP, mayor latencia de red interna y complejidad operativa).
  2. WebSockets nativos `ws` (descartada: requiere implementar manualmente reconexión, salas, *heartbeats*, *acks* y fallback).
  3. Backend en Python/FastAPI (descartada: rompe el lenguaje unificado TypeScript y duplica esquemas con los clientes).
* **Decisión:** Construir un monolito modular en `apps/api` con Express 4.21 (REST `/api/v1/*`) y Socket.IO 4.8 compartiendo el mismo servidor HTTP, servicios de dominio y middlewares de autenticación/autorización.
* **Consecuencias:**
  * (+) Una sola base de código backend, fácil de depurar, probar (`>= 80%`) y empaquetar en un contenedor Docker.
  * (+) Los *acknowledgements* (`ack`) de Socket.IO permiten confirmar entrega exacta para drenar la cola offline.

---

## ADR-003: PostgreSQL 16 + Prisma ORM + Full-Text Search nativo (`tsvector`/`GIN`)
* **Estado:** Aceptada
* **Contexto:** Se requiere integridad relacional estricta (usuarios, workspaces, conversaciones, mensajes, hilos, reacciones) y búsqueda de mensajes por texto con filtros combinados de conversación, autor y fecha (`RF-05`), sin depender de servicios externos.
* **Alternativas evaluadas:**
  1. MySQL 8 (descartada: menor flexibilidad de búsqueda de texto completo en español combinada con filtros complejos).
  2. Elasticsearch / Meilisearch (descartada: añade un contenedor pesado extra y sincronización eventual innecesaria para el volumen del MVP).
  3. Drizzle / SQL crudo (descartada: `schema.prisma` ofrece migraciones declarativas y excelente legibilidad para agentes IA).
* **Decisión:** Utilizar PostgreSQL 16 con Prisma ORM y una columna generada `search_vector tsvector` indexada con `GIN` para `RF-05`.
* **Consecuencias:**
  * (+) Búsqueda transaccionalmente consistente (un mensaje recién enviado es buscable al instante) con `INNER JOIN` a `ConversationParticipant` para garantizar privacidad.
  * (-) La consulta de búsqueda usa `$queryRaw` parametrizado en Prisma para aprovechar `plainto_tsquery('spanish', ...)`.

---

## ADR-004: Redis 7 para Presencia, `typing`, Rate Limiting y `@socket.io/redis-adapter`
* **Estado:** Aceptada
* **Contexto:** Los indicadores de presencia (`RF-01`) y «…está escribiendo» (`RF-04`) generan escrituras efímeras frecuentes que no deben saturar PostgreSQL, y el servidor debe poder reiniciarse o escalar horizontalmente sin perder eventos en tiempo real.
* **Alternativas evaluadas:**
  1. Mapas en memoria de Node.js (descartada: se pierden al reiniciar e impiden correr más de una instancia de `apps/api`).
  2. Persistir cada evento `typing` en PostgreSQL (descartada: alto costo I/O innecesario).
* **Decisión:** Incluir `redis:7.4-alpine` en Docker Compose para manejar `presence:sockets:<userId>`, claves `typing:<cid>:<uid>` con TTL de 4 segundos, *rate limiting* y el adaptador pub/sub de Socket.IO.
* **Consecuencias:**
  * (+) Respuesta sub-milisegundo para presencia y escritura efímera; arquitectura lista para escalar a N réplicas de `apps/api`.
  * (-) Añade un servicio ligero (~25 MB RAM) al stack Docker Compose.

---

## ADR-005: React 19 + Vite para Web y Electron para Escritorio (vs. Vue / Tauri)
* **Estado:** Aceptada
* **Contexto:** El cliente Web debe funcionar en navegadores modernos con diseño adaptable, y el cliente de Escritorio debe ser instalable en Windows, macOS y Linux maximizando el código compartido (Objetivo 4).
* **Alternativas evaluadas:**
  1. Vue para Web (descartada: dificulta compartir patrones, hooks y mentalidad con React Native en móvil).
  2. Tauri para Escritorio (descartada para el MVP: exige instalar toolchain completa de Rust, Cargo y compiladores nativos C++ en la máquina del evaluador para compilar/probar localmente).
* **Decisión:** Construir la UI Web con React 19 + Vite + Tailwind + Zustand + TanStack Query y empaquetarla en `apps/desktop` con Electron + `electron-builder` (con `contextIsolation: true`, `nodeIntegration: false` y `sandbox: true`).
* **Consecuencias:**
  * (+) ~95% del código de Escritorio es exactamente `apps/web`; un solo ecosistema Node.js compila las tres plataformas.
  * (-) Tamaño del instalador Electron (~80–110 MB) superior al de Tauri; aceptable para los objetivos del MVP.

---

## ADR-006: React Native + Expo SDK 52+ + Expo Router para Móvil
* **Estado:** Aceptada
* **Contexto:** El alcance exige soporte obligatorio en Android y opcional en iOS compartiendo lógica con el resto del proyecto.
* **Alternativas evaluadas:**
  1. Flutter (descartada: usa Dart e impide importar `@luna/shared`).
  2. PWA solamente (descartada: no cumple adecuadamente con aplicación móvil nativa dedicada en Android ni almacenamiento en Keystore/Keychain).
* **Decisión:** Usar React Native con Expo SDK 52+, Expo Router y `expo-secure-store` consumiendo directamente `@luna/shared` (esquemas Zod, tipos, parser AST, cliente Socket.IO y cola offline).
* **Consecuencias:**
  * (+) Pruebas inmediatas en emulador Android o dispositivo físico vía Expo Go / Dev Build y compilación de APK reproducible.

---

## ADR-007: Autenticación Segura con Argon2id + JWT Access (15m) + Refresh Rotativo
* **Estado:** Aceptada
* **Contexto:** Se requiere una sola cuenta sincronizada en 3 plataformas con cierre de sesión efectivo, revocación de credenciales comprometidas y protección frente a XSS/CSRF.
* **Alternativas evaluadas:**
  1. JWT de larga duración en `localStorage` (descartada: no es revocable de inmediato y vulnerable a robo vía XSS).
  2. Solo sesiones por cookie (descartada: fricción innecesaria en cliente móvil nativo React Native).
* **Decisión:** Hashear contraseñas con Argon2id, emitir Access Token JWT de 15 minutos mantenido únicamente en memoria JS, y Refresh Token opaco (hash SHA-256 en BD) rotativo con detección de reuso (`familyId`), entregado por Cookie `HttpOnly` en Web/Electron y `expo-secure-store` en Móvil.
* **Consecuencias:**
  * (+) Cierre de sesión y revocación inmediata en cualquier dispositivo; superficie mínima ante XSS.

---

## ADR-008: Resiliencia Offline mediante Outbox FIFO e Idempotencia por `clientMessageId`
* **Estado:** Aceptada
* **Contexto:** El RNF de Resiliencia exige reconexión automática y reenvío de mensajes pendientes tras perder la conexión sin duplicarlos ni perder el orden.
* **Alternativas evaluadas:**
  1. Reenvío en memoria sin identificador cliente (descartada: si el paquete llega al servidor pero el `ack` se pierde al cortarse la red, el reintento duplica el mensaje).
* **Decisión:** Implementar `OutboxQueue` en `packages/shared/src/offline/outbox-queue.ts`. Cada mensaje generado localmente recibe un `clientMessageId` (UUID v4) que se valida con un índice único `(conversationId, authorId, clientMessageId)` en PostgreSQL.
* **Consecuencias:**
  * (+) Garantía matemática de entrega **exactamente una vez (effectively-once)** incluso ante múltiples cortes de red consecutivos.

---

## ADR-009: Formato Básico Seguro Basado en AST Compartido (Cero HTML Crudo)
* **Estado:** Aceptada
* **Contexto:** `RF-04` requiere soporte en las 3 plataformas para negrita, cursiva, código, enlaces y `@menciones` sin abrir brechas XSS ni mostrar resultados distintos entre Web y Móvil.
* **Alternativas evaluadas:**
  1. `marked` + `DOMPurify` + `dangerouslySetInnerHTML` (descartada: no funciona en React Native sin WebView y añade riesgo XSS).
* **Decisión:** Implementar un parser léxico liviano y determinista en `packages/shared/src/markdown/parser.ts` que produce un arreglo plano de nodos tipados (`text | bold | italic | code | link | mention`), validando que toda URL use `http://` o `https://`.
* **Consecuencias:**
  * (+) 100% seguro contra XSS y comportamiento visual idéntico en Web, Escritorio y Móvil con pruebas unitarias compartidas.

---

## ADR-010: Desacoplamiento de Correo (Mailpit) y Almacenamiento Local (`StorageProvider`)
* **Estado:** Aceptada
* **Contexto:** El alcance prohíbe integraciones con servicios externos en el MVP y exige ejecución autónoma en la máquina del participante, mientras que `RF-01` y `RF-02` requieren correos (recuperación/invitaciones) y fotos de perfil.
* **Alternativas evaluadas:**
  1. SendGrid + AWS S3 desde el día 1 (descartada: viola "fuera de alcance: integraciones externas" y rompe la demo si faltan credenciales).
* **Decisión:** Usar Nodemailer apuntando a un contenedor **Mailpit** local (`:1025` SMTP / `:8025` UI) y abstraer los avatares tras la interfaz `StorageProvider` implementada inicialmente sobre un volumen Docker local (`LocalDockerStorage`).
* **Consecuencias:**
  * (+) Demo 100% offline/local verificable visualmente en `http://localhost:8025`; migración futura a SMTP/S3 sin modificar lógica de dominio.

---

## ADR-011: Estrategia de Pruebas con Vitest + Supertest + `socket.io-client` (`>= 80%`)
* **Estado:** Aceptada
* **Contexto:** El RNF de Calidad impone cobertura automatizada mínima del 80% en el servidor, cubriendo tanto lógica HTTP como eventos WebSocket en tiempo real.
* **Alternativas evaluadas:**
  1. Jest + `ts-jest` (descartada: configuración más frágil con ESM + TypeScript en monorepos `pnpm`).
* **Decisión:** Estandarizar Vitest 2.1 con `@vitest/coverage-v8`, Supertest para pruebas de integración REST y `socket.io-client` para pruebas reales de latencia `< 1s`, autorización en salas y reconexión idempotente, con umbrales bloqueantes al 80%.
* **Consecuencias:**
  * (+) Ejecución rápida en local y CI; el comando `pnpm --filter @luna/api test:coverage` falla automáticamente si cualquier métrica cae debajo de 80%.
