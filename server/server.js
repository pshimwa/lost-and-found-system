require('dotenv').config({ quiet: true });

const path = require('path');
const fs = require('fs');
const http = require('http');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');

const db = require('./config/database');
const { attachAuditHelpers } = require('./middleware/auditLogger');

const authRoutes = require('./routes/auth.routes');
const casesRoutes = require('./routes/cases.routes');
const registryRoutes = require('./routes/registry.routes');
const claimsRoutes = require('./routes/claims.routes');
const publicRoutes = require('./routes/public.routes');
const reportsRoutes = require('./routes/reports.routes');
const adminRoutes = require('./routes/admin.routes');
const webhooksRoutes = require('./routes/webhooks.routes');
const lostCasesRoutes = require('./routes/lostCases.routes');
const clientRoutes = require('./routes/client.routes');
const { startMatchingQueue } = require('./services/matchingQueueService');
const { startAdminPasswordResetCleanup } = require('./services/adminPasswordResetService');
const { startClientPasswordResetCleanup } = require('./services/clientPasswordResetService');
const { initWebSocket } = require('./services/websocket');

const app = express();

const uploadsPath = path.resolve(process.env.UPLOADS_DIR || './uploads');
fs.mkdirSync(uploadsPath, { recursive: true });

const allowedOrigins = (process.env.ALLOWED_ORIGINS || '').split(',').map((o) => o.trim()).filter(Boolean);
const localOriginPattern = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i;

const corsOptions = {
  origin(origin, callback) {
    if (
      !origin ||
      allowedOrigins.length === 0 ||
      allowedOrigins.includes(origin) ||
      localOriginPattern.test(origin)
    ) {
      callback(null, true);
      return;
    }
    callback(new Error('Origin not allowed by CORS'));
  },
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'X-Requested-With'],
  credentials: true,
  optionsSuccessStatus: 204
};

app.use(helmet());
app.use(cors(corsOptions));
app.options(/.*/, cors(corsOptions));
app.use(morgan('dev'));
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));
app.use(attachAuditHelpers);

app.get('/health', async (_req, res) => {
  try {
    await db.raw('select 1+1 as result');
    res.json({ status: 'ok', time: new Date().toISOString() });
  } catch (error) {
    res.status(500).json({ status: 'error', message: error.message });
  }
});

app.use('/uploads', express.static(uploadsPath));

app.use('/auth', authRoutes);
app.use('/cases', casesRoutes);
app.use('/lost-cases', lostCasesRoutes);
app.use('/', registryRoutes);
app.use('/', claimsRoutes);
app.use('/public', publicRoutes);
app.use('/', reportsRoutes);
app.use('/', adminRoutes);
app.use('/', webhooksRoutes);
app.use('/', clientRoutes);

app.use((error, _req, res, _next) => {
  if (error.message?.includes('Unsupported file type')) {
    return res.status(400).json({ message: error.message });
  }

  if (error.code === 'LIMIT_FILE_SIZE') {
    return res.status(400).json({ message: 'Uploaded file is too large' });
  }

  return res.status(500).json({
    message: 'Internal server error',
    error: process.env.NODE_ENV === 'production' ? undefined : error.message
  });
});

const port = Number(process.env.PORT || 3000);
const host = process.env.HOST || '0.0.0.0';
startMatchingQueue();
startAdminPasswordResetCleanup();
startClientPasswordResetCleanup();

const httpServer = http.createServer(app);
initWebSocket(httpServer);

httpServer.listen(port, host, () => {
  console.log(`Lost & Found server running on http://${host}:${port}`);
  console.log(`WebSocket chat available at ws://${host}:${port}/ws/chat`);
});
