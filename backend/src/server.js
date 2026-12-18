import app from './app.js';
import { connectDB } from './config/db.js';

for (const key of ['MONGODB_URI', 'JWT_SECRET']) {
  if (!process.env[key]) {
    console.error(`Missing required environment variable ${key}. Copy .env.example to .env and fill it in.`);
    process.exit(1);
  }
}

const port = Number(process.env.PORT) || 4000;

try {
  const conn = await connectDB(process.env.MONGODB_URI);
  console.log(`MongoDB connected: ${conn.host}/${conn.name}`);
} catch (err) {
  console.error(`MongoDB connection failed: ${err.message}`);
  process.exit(1);
}

app.listen(port, () => console.log(`Paceify API listening on http://localhost:${port}`));
