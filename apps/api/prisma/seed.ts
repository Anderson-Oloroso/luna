import { PrismaClient } from '@prisma/client';
import argon2 from 'argon2';

const prisma = new PrismaClient();

const SEED_USERS = [
  { id: '10000000-0000-4000-8000-000000000001', email: 'elena@luna.local', username: 'elena', displayName: 'Elena Morales', status: 'AVAILABLE' as const },
  { id: '10000000-0000-4000-8000-000000000002', email: 'mateo@luna.local', username: 'mateo', displayName: 'Mateo Silva', status: 'AVAILABLE' as const },
  { id: '10000000-0000-4000-8000-000000000003', email: 'sofia@luna.local', username: 'sofia', displayName: 'Sofía Reyes', status: 'AWAY' as const },
  { id: '10000000-0000-4000-8000-000000000004', email: 'diego@luna.local', username: 'diego', displayName: 'Diego Vargas', status: 'DND' as const },
  { id: '10000000-0000-4000-8000-000000000005', email: 'camila@luna.local', username: 'camila', displayName: 'Camila Navarro', status: 'AVAILABLE' as const },
];

async function main(): Promise<void> {
  const passwordHash = await argon2.hash('LunaDemo2026!', {
    type: argon2.argon2id,
    memoryCost: 65536,
    timeCost: 3,
    parallelism: 1,
  });

  for (const user of SEED_USERS) {
    await prisma.user.upsert({
      where: { email: user.email },
      update: { passwordHash, displayName: user.displayName, status: user.status },
      create: { ...user, passwordHash },
    });
  }

  await prisma.workspace.upsert({
    where: { slug: 'luna-core' },
    update: {},
    create: {
      id: '20000000-0000-4000-8000-000000000001',
      name: 'Luna Core',
      slug: 'luna-core',
      createdBy: '10000000-0000-4000-8000-000000000001',
    },
  });

  await prisma.workspace.upsert({
    where: { slug: 'proyecto-aurora' },
    update: {},
    create: {
      id: '20000000-0000-4000-8000-000000000002',
      name: 'Proyecto Aurora',
      slug: 'proyecto-aurora',
      createdBy: '10000000-0000-4000-8000-000000000002',
    },
  });
}

main()
  .catch((err: unknown) => {
    console.error('Seed error:', err);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
