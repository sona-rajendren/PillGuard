require('express-async-errors');
const fs = require('node:fs');
const path = require('node:path');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { UPLOAD_DIR, FRONTEND_DIST } = require('./config/paths');
const { protect } = require('./middleware/auth');
const { accessibleIds } = require('./middleware/access');
const DoseLog = require('./models/DoseLog');

const app = express();

app.use(helmet({
  crossOriginResourcePolicy: { policy: 'cross-origin' },
  contentSecurityPolicy: { directives: { 'upgrade-insecure-requests': null, 'img-src': ["'self'", 'data:', 'blob:'] } },
  hsts: false,
}));
app.use(cors({ origin: process.env.CLIENT_URL ? process.env.CLIENT_URL.split(',') : true }));
app.use(express.json({ limit: '1mb' }));
app.use(rateLimit({ windowMs: 60000, limit: 300 }));

// Dose photos are private: only people with access to that patient can read them.
app.get('/uploads/:name', protect, async (req, res) => {
  const ids = await accessibleIds(req.user);
  const canRead = await DoseLog.exists({ patientId: { $in: ids }, photoUrl: '/uploads/' + req.params.name });
  if (!canRead) return res.status(404).json({ message: 'Photo not found' });
  res.set('Cache-Control', 'private, no-store');
  res.sendFile(req.params.name, { root: UPLOAD_DIR, dotfiles: 'deny' });
});

app.get('/api/health', (_, res) => res.json({ ok: true }));
app.use('/api/auth', rateLimit({ windowMs: 60000, limit: 20 }), require('./routes/auth'));
app.use('/api/patients', require('./routes/patients'));
app.use('/api/prescriptions', require('./routes/prescriptions'));
app.use('/api/doses', require('./routes/doses'));
app.use('/api/vitals', require('./routes/vitals'));
app.use('/api/alerts', require('./routes/alerts'));
app.use('/api/ai', require('./routes/ai'));

// If the React app has been built (frontend/dist), serve it from this same server.
if (fs.existsSync(FRONTEND_DIST)) {
  app.use(express.static(FRONTEND_DIST));
  app.get(/^\/(?!api\/|uploads\/).*/, (req, res) => res.sendFile(path.join(FRONTEND_DIST, 'index.html')));
}

app.use((req, res) => res.status(404).json({ message: 'Route not found' }));
app.use((err, req, res, next) => {
  console.error(err);
  if (err.name === 'MulterError') return res.status(400).json({ message: err.message });
  res.status(err.status || 500).json({ message: err.status ? err.message : 'Internal server error' });
});

module.exports = app;
