import app from './app';
import { env } from './config/env';

app.listen(env.port, () => {
  console.log(`Server Absensi SMPN 292 berjalan pada http://localhost:${env.port}`);
});
