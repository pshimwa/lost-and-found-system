const express = require('express');
const rateLimit = require('express-rate-limit');
const jwt = require('jsonwebtoken');
const db = require('../config/database');
const {
  register,
  login,
  requestPasswordReset,
  verifyPasswordReset,
  completePasswordReset,
  getMe
} = require('../controllers/client_auth.controller');
const {
  postFoundItem,
  submitCitizenClaim,
  getMyCitizenClaim,
  listMyItems,
  listItemClaims,
  approveItemClaim,
  rejectItemClaim,
  updateMyItem,
  deleteMyItem,
  releaseItem,
  requestHandoverConfirmation,
  resolveItem
} = require('../controllers/citizen_items.controller');
const { getChatMessages, uploadChatImage, adminGetChatMessages, listMyChats } = require('../controllers/chat.controller');
const {
  listMyClientNotifications,
  markMyClientNotificationRead,
  markAllMyClientNotificationsRead
} = require('../controllers/client_notifications.controller');
const { upload } = require('../middleware/upload');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 20,
  standardHeaders: true,
  legacyHeaders: false
});

const clientLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  limit: 60,
  standardHeaders: true,
  legacyHeaders: false
});

// Middleware: require CLIENT role token
async function requireClientAuth(req, res, next) {
  const auth = req.headers.authorization || '';
  if (!auth.startsWith('Bearer ')) {
    return res.status(401).json({ message: 'Missing bearer token' });
  }
  const token = auth.substring(7);
  const JWT_SECRET = process.env.JWT_SECRET || 'dev_only_change_me';
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    if (payload.role !== 'CLIENT') {
      return res.status(403).json({ message: 'Client account required' });
    }

    const client = await db('client_users').where({ id: payload.sub }).first();
    if (!client) {
      return res.status(401).json({ message: 'Client account not found' });
    }
    if (client.is_suspended === true || client.is_suspended === 1 || client.suspended_at) {
      return res.status(403).json({
        message: 'Your account is suspended. Please contact support.',
        suspended: true
      });
    }

    req.user = {
      id: payload.sub,
      role: 'CLIENT',
      full_name: client.full_name,
      phone: client.phone,
      email: client.email
    };
    return next();
  } catch (_) {
    return res.status(401).json({ message: 'Invalid or expired token' });
  }
}

// Allow either CLIENT or staff/admin
async function requireAnyAuth(req, res, next) {
  const auth = req.headers.authorization || '';
  if (!auth.startsWith('Bearer ')) {
    return res.status(401).json({ message: 'Missing bearer token' });
  }
  const token = auth.substring(7);
  const JWT_SECRET = process.env.JWT_SECRET || 'dev_only_change_me';
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    if (payload.role === 'CLIENT') {
      const client = await db('client_users').where({ id: payload.sub }).first();
      if (!client) {
        return res.status(401).json({ message: 'Client account not found' });
      }
      if (client.is_suspended === true || client.is_suspended === 1 || client.suspended_at) {
        return res.status(403).json({
          message: 'Your account is suspended. Please contact support.',
          suspended: true
        });
      }
      req.user = {
        id: payload.sub,
        role: payload.role,
        full_name: client.full_name,
        phone: client.phone,
        email: client.email,
        district: payload.district
      };
      return next();
    }

    req.user = {
      id: payload.sub,
      role: payload.role,
      full_name: payload.full_name,
      phone: payload.phone,
      email: payload.email,
      district: payload.district
    };
    return next();
  } catch (_) {
    return res.status(401).json({ message: 'Invalid or expired token' });
  }
}

// ─── Auth ─────────────────────────────────────────────────────────────────────
router.post('/client/auth/register', authLimiter, register);
router.post('/client/auth/login', authLimiter, login);
router.post('/client/auth/password-reset/request', authLimiter, requestPasswordReset);
router.post('/client/auth/password-reset/verify', authLimiter, verifyPasswordReset);
router.post('/client/auth/password-reset/complete', authLimiter, completePasswordReset);
router.get('/client/auth/me', requireClientAuth, getMe);

// ─── Citizen found items ───────────────────────────────────────────────────────
router.post('/client/items', clientLimiter, requireClientAuth, upload.single('photo'), postFoundItem);
router.post('/client/cases/:id/claim', clientLimiter, requireClientAuth, submitCitizenClaim);
router.get('/client/cases/:id/my-claim', requireClientAuth, getMyCitizenClaim);
router.get('/client/items', requireClientAuth, listMyItems);
router.get('/client/items/:id/claims', requireClientAuth, listItemClaims);
router.patch('/client/items/:id/claims/:claimId/approve-chat', requireClientAuth, approveItemClaim);
router.patch('/client/items/:id/claims/:claimId/reject', requireClientAuth, rejectItemClaim);
router.patch('/client/items/:id', requireClientAuth, updateMyItem);
router.delete('/client/items/:id', requireClientAuth, deleteMyItem);
router.patch('/client/items/:id/release', requireClientAuth, releaseItem);
router.patch('/client/items/:id/request-handover-confirmation', requireClientAuth, requestHandoverConfirmation);
router.patch('/client/items/:id/resolve', requireClientAuth, resolveItem);

// ─── Chat (REST - history & image upload) ────────────────────────────────────
router.get('/client/chats', requireClientAuth, listMyChats);
router.get('/client/chat/:caseId/messages', requireAnyAuth, getChatMessages);
router.post('/client/chat/upload-image', clientLimiter, requireAnyAuth, upload.single('image'), uploadChatImage);
router.get('/client/notifications', requireClientAuth, listMyClientNotifications);
router.patch('/client/notifications/read-all', requireClientAuth, markAllMyClientNotificationsRead);
router.patch('/client/notifications/:id/read', requireClientAuth, markMyClientNotificationRead);

// ─── Admin: view all chats ───────────────────────────────────────────────────
router.get('/admin/chat/:caseId/messages', requireAuth, adminGetChatMessages);

module.exports = router;
