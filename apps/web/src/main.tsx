import React from 'react';
import { createRoot } from 'react-dom/client';
import type { ApiResponse } from '@luna/shared';

function App(): React.JSX.Element {
  const apiUrl = import.meta.env.VITE_API_URL ?? 'http://localhost:3000';
  const [health, setHealth] = React.useState<string>('Verificando API...');

  React.useEffect(() => {
    fetch(`${apiUrl}/api/v1/health`)
      .then((res) => res.json() as Promise<ApiResponse<{ status: string }>>)
      .then((payload) => {
        setHealth(payload.ok ? `API conectada (${payload.data.status})` : 'API degradada');
      })
      .catch(() => setHealth('API no disponible en este momento'));
  }, [apiUrl]);

  return (
    <main style={{ minHeight: '100vh', display: 'grid', placeItems: 'center', padding: '2rem' }}>
      <section style={{ maxWidth: 560, border: '1px solid #334155', borderRadius: 12, padding: '2rem', background: '#1E293B' }}>
        <h1 style={{ margin: '0 0 0.5rem', color: '#F8FAFC' }}>luna</h1>
        <p style={{ margin: '0 0 1rem', color: '#94A3B8' }}>
          Fase 0 — Cimientos del Monorepo, Base de Datos PostgreSQL 16 e Infraestructura Docker (<code style={{ color: '#38BDF8' }}>luna_net</code>).
        </p>
        <div style={{ padding: '0.75rem 1rem', borderRadius: 8, background: '#0F172A', border: '1px solid #6366F1', color: '#38BDF8' }}>
          {health}
        </div>
      </section>
    </main>
  );
}

const rootElement = document.getElementById('root');
if (rootElement) {
  createRoot(rootElement).render(
    <React.StrictMode>
      <App />
    </React.StrictMode>
  );
}
