FROM node:22-alpine AS base
WORKDIR /app

FROM base AS builder
ENV NODE_OPTIONS="--no-network-family-autoselection --dns-result-order=ipv4first"
RUN npm install -g pnpm@10.12.1
ARG VITE_API_URL=http://localhost:3000
ENV VITE_API_URL=$VITE_API_URL

COPY pnpm-workspace.yaml package.json tsconfig.base.json ./
COPY packages/shared/package.json packages/shared/
COPY apps/web/package.json apps/web/
RUN pnpm install --filter @luna/shared --filter @luna/web --no-frozen-lockfile --network-concurrency=4

COPY packages/shared packages/shared
COPY apps/web apps/web
RUN pnpm --filter @luna/shared build && pnpm --filter @luna/web build

FROM nginx:1.27-alpine AS runner
COPY infra/docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /app/apps/web/dist /usr/share/nginx/html
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
