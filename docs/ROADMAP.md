# ROADMAP.md — Plan de Ejecución por Fases y Evolución (`luna`)

> Planificación incremental orientada a entregar primero un **MVP local 100% demostrable en computador** (con datos semilla, simulador `sim:chat` y cobertura `>= 80%`), seguido del empaquetado instalable en las tres plataformas y el despliegue público documentado.

---

## Resumen de Hitos del MVP (6 Semanas / 5 Fases)

| Fase | Nombre | Duración estimada | Entregable demostrable clave |
| :--- | :--- | :--- | :--- |
| **Fase 0** | Cimientos, Monorepo y Docker | Semana 1 (Días 1–3) | `docker compose up` sano + `schema.prisma` + `seed.ts` + `@luna/shared` compilando |
| **Fase 1** | Identidad, Workspaces y DMs Privados | Semana 1–2 | RF-01, RF-02, RF-03 completos vía API REST + Mailpit + matriz RBAC/ABAC probada |
| **Fase 2** | Motor Tiempo Real `< 1s`, Búsqueda y QA `>= 80%` | Semana 2–3 | RF-04 y RF-05 completos + `sim:chat` (`p99 < 1s`, reconexión offline) + cobertura `>= 80%` |
| **Fase 3** | Clientes Web, Escritorio (Electron) y Móvil (Expo) | Semana 4–5 | 3 plataformas conectadas con 1 sola cuenta, sincronizadas `< 1s` y cola offline activa |
| **Fase 4** | Despliegue Público y Validación Final MVP | Semana 6 | Entorno público HTTPS/WSS (Caddy) + instaladores Desktop + build Android + `verify-mvp.sh` |

---

## Detalle por Fase y Criterios de Salida (Exit Gates)

### Fase 0 — Cimientos del Repositorio e Infraestructura
* **Alcance:** Tareas `T-001` a `T-005`.
* **Exit Gate:** Un desarrollador nuevo clona el repositorio, ejecuta `docker compose up -d` y `prisma db seed`, y obtiene en menos de 3 minutos la base de datos poblada con `Luna Core` y `Proyecto Aurora`.

### Fase 1 — Identidad, Perfiles, Workspaces y Chats Privados
* **Alcance:** Tareas `T-101` a `T-106`, `T-201` y `T-202`.
* **Exit Gate:** Flujo completo de registro, login, reset de contraseña inspeccionable en Mailpit (`:8025`), subida de avatar validado, creación de workspaces, invitaciones por email/enlace, DM 1-a-1 y DM grupal (`<= 8`), con pruebas negativas que bloquean acceso cruzado (`403`).

### Fase 2 — Tiempo Real `< 1s`, Hilos, Búsqueda y Cobertura `>= 80%`
* **Alcance:** Tareas `T-203` a `T-208`.
* **Exit Gate:**
  * `pnpm --filter @luna/api test:coverage` reporta `>= 80%` en todas las métricas.
  * `pnpm sim:chat --scenario=latency` certifica `p99 < 1000ms`.
  * `pnpm sim:chat --scenario=reconnect` demuestra desconexión, encolado local y entrega sin duplicados al reconectar.

### Fase 3 — Experiencias Cliente: Web, Escritorio y Móvil
* **Alcance:** Tareas `T-301` a `T-305`.
* **Exit Gate:**
  * **Web:** Adaptable y validado en Chrome, Firefox, Edge y Safari.
  * **Escritorio:** Empaquetado instalable generado con `electron-builder` (`.exe` / `.dmg` / `.AppImage`/`.deb`) con notificaciones nativas.
  * **Móvil:** Ejecución en Android (y prueba opcional en iOS) iniciando sesión con `@elena` mientras Web y Escritorio están abiertos con `@mateo`, confirmando sincronización bidireccional `< 1s`.

### Fase 4 — Despliegue Público y Presentación del MVP
* **Alcance:** Tareas `T-401` y `T-402`.
* **Guion sugerido para la demostración en vivo (10 minutos):**
  1. Arranque limpio en Docker + verificación de `/api/v1/health` y cobertura `>= 80%`.
  2. Inicio de sesión simultáneo en Web (`@elena`), Escritorio (`@mateo`) y Móvil Android (`@sofia`).
  3. Envío de mensajes con formato (`**negrita**`, `` `código` ``, `@mateo`), reacciones, hilos e indicador `…está escribiendo` verificando sincronización `< 1s`.
  4. Corte de red en un cliente -> envío de 2 mensajes (estado *Pendiente*) -> reconexión -> entrega ordenada sin duplicados.
  5. Recuperación de contraseña e invitación de nuevo miembro visibles en Mailpit (`:8025`).
  6. Búsqueda por texto + autor + fecha (`RF-05`) y prueba de privacidad verificando que un usuario externo al DM no encuentra ni accede a los mensajes.
  7. Demostración del entorno público HTTPS/WSS desplegado con Caddy.

---

## Evolución Post-MVP (Explícitamente fuera del alcance inicial)

Solo se consideran una vez cerrada y evaluada la Fase 4:
* **v1.1 — Adjuntos y almacenamiento cloud:** Migración del `StorageProvider` local a S3/R2 con URLs prefirmadas y previsualización de archivos/imágenes en chat.
* **v1.2 — Notificaciones push móviles:** Integración de Expo Push Notifications (FCM/APNs) para mensajes y menciones con la app cerrada.
* **v1.3 — Canales públicos y privados por tema:** Extensión del enum `ConversationType` a `PUBLIC_CHANNEL` y `PRIVATE_CHANNEL` reutilizando el mismo motor de mensajes e hilos.
* **v2.0 — Comunicación multimedia (opcional futuro):** Evaluar llamadas de voz/video (WebRTC) y cifrado E2EE bajo nuevos ADRs dedicados.
