import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

// In production Vercel forwards /api to the backend (vercel.json); this does the same locally.
export default defineConfig({
  plugins: [react()],
  server: { port: 5173, strictPort: true, proxy: { '/api': process.env.API_ORIGIN ?? 'http://127.0.0.1:5000' } },
});
