FROM node:22-alpine AS base
RUN apk add --no-cache openssl
WORKDIR /app

FROM base AS builder
ENV NODE_OPTIONS="--no-network-family-autoselection --dns-result-order=ipv4first"
RUN apk add --no-cache python3 make g++ && npm install -g pnpm@10.12.1
COPY pnpm-workspace.yaml package.json tsconfig.base.json ./
COPY packages/shared/package.json packages/shared/
COPY apps/api/package.json apps/api/
RUN pnpm install --filter @luna/shared --filter @luna/api --no-frozen-lockfile --network-concurrency=4

COPY packages/shared packages/shared
COPY apps/api apps/api
RUN pnpm --filter @luna/shared build \
 && pnpm --filter @luna/api exec prisma generate \
 && pnpm --filter @luna/api build

FROM base AS runner
ENV NODE_ENV=production
WORKDIR /app
RUN addgroup -S luna && adduser -S luna -G luna \
 && mkdir -p /app/uploads && chown -R luna:luna /app/uploads

COPY --from=builder /app/package.json /app/pnpm-workspace.yaml ./
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/packages/shared/package.json ./packages/shared/
COPY --from=builder /app/packages/shared/dist ./packages/shared/dist
COPY --from=builder /app/apps/api/package.json ./apps/api/
COPY --from=builder /app/apps/api/dist ./apps/api/dist
COPY --from=builder /app/apps/api/prisma ./apps/api/prisma
COPY --from=builder /app/apps/api/node_modules ./apps/api/node_modules

USER luna
EXPOSE 3000
CMD ["node", "apps/api/dist/index.js"]
