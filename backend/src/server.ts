import { env } from './config/env';
import { createApp } from './app';

createApp().listen(env.port, () => {
  console.log(`Attendance API listening on http://localhost:${env.port} (health: /api/health)`);
});
