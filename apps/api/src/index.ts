import express from 'express';
import { PrismaClient } from '@prisma/client';
import { Redis } from 'ioredis';
import type { ApiResponse } from '@luna/shared';

const port = Number(process.env['PORT'] ?? 3000);
const databaseUrl = process.env['DATABASE_URL'] ?? '';
const redisUrl = process.env['REDIS_URL'] ?? 'redis://localhost:6379';

const prisma = new PrismaClient({
  datasources: databaseUrl ? { db: { url: databaseUrl } } : undefined,
});

const redis = new Redis(redisUrl, {
  lazyConnect: true,
  maxRetriesPerRequest: 1,
});

const app = express();
app.use(express.json());

interface HealthPayload {
  status: 'ok' | 'degraded';
  service: string;
  postgres: 'up' | 'down';
  redis: 'up' | 'down';
  timestamp: string;
}

app.get('/api/v1/health', async (_req, res) => {
  let postgresStatus: 'up' | 'down' = 'down';
  let redisStatus: 'up' | 'down' = 'down';

  try {
    await prisma.$queryRaw`SELECT 1`;
    postgresStatus = 'up';
  } catch {
    postgresStatus = 'down';
  }

  try {
    if (redis.status === 'wait') {
      await redis.connect();
    }
    const pong = await redis.ping();
    if (pong === 'PONG') {
      redisStatus = 'up';
    }
  } catch {
    redisStatus = 'down';
  }

  const healthy = postgresStatus === 'up' && redisStatus === 'up';
  if (!healthy) {
    const errorPayload: ApiResponse<HealthPayload> = {
      ok: false,
      error: {
        code: 'INTERNAL_ERROR',
        message: `Service degraded (postgres=${postgresStatus}, redis=${redisStatus})`,
      },
    };
    res.status(503).json(errorPayload);
    return;
  }

  const payload: ApiResponse<HealthPayload> = {
    ok: true,
    data: {
      status: 'ok',
      service: '@luna/api',
      postgres: postgresStatus,
      redis: redisStatus,
      timestamp: new Date().toISOString(),
    },
  };

  res.status(200).json(payload);
});

const server = app.listen(port, () => {
  console.log(`luna api listening on port ${port}`);
});

async function shutdown(): Promise<void> {
  server.close();
  await Promise.allSettled([prisma.$disconnect(), redis.quit()]);
  process.exit(0);
}

process.on('SIGINT', () => void shutdown());
process.on('SIGTERM', () => void shutdown());
