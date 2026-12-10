require('./config/env');
const fs = require('node:fs');
const connectDB = require('./config/db');
const { UPLOAD_DIR } = require('./config/paths');

if (!process.env.JWT_SECRET || !process.env.MONGO_URI) {
  console.error('Missing JWT_SECRET or MONGO_URI. Run "npm run setup:env" (creates backend/.env), then try again.');
  process.exit(1);
}

fs.mkdirSync(UPLOAD_DIR, { recursive: true });
const app = require('./app');
const port = process.env.PORT || 5000;

connectDB()
  .then(() => {
    require('./services/cron').start();
    app.listen(port, '0.0.0.0', () => console.log(`PillGuard running on http://localhost:${port}  (API: /api)`));
  })
  .catch((e) => {
    console.error('Could not connect to MongoDB:', e.message);
    console.error('Is MongoDB running, and is MONGO_URI in backend/.env correct?');
    process.exit(1);
  });
