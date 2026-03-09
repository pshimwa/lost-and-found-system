const jwt = require('jsonwebtoken');
const { isAccessJtiRevoked } = require('../services/sessionService');
const JWT_SECRET = process.env.JWT_SECRET || 'dev_only_change_me';

function extractToken(req) {
  const auth = req.headers.authorization || '';
  if (!auth.startsWith('Bearer ')) {
    return null;
  }
  return auth.substring(7);
}

function requireAuth(req, res, next) {
  const token = extractToken(req);
  if (!token) {
    return res.status(401).json({ message: 'Missing bearer token' });
  }

  try {
    const payload = jwt.verify(token, JWT_SECRET);
    if (payload.type && payload.type !== 'access') {
      return res.status(401).json({ message: 'Invalid token type' });
    }

    if (isAccessJtiRevoked(payload.jti)) {
      return res.status(401).json({ message: 'Token revoked' });
    }

    req.user = {
      id: payload.sub,
      role: payload.role,
      district: payload.district,
      email: payload.email,
      full_name: payload.full_name,
      jti: payload.jti
    };

    req.accessToken = token;
    return next();
  } catch (error) {
    return res.status(401).json({ message: 'Invalid or expired token' });
  }
}

module.exports = {
  requireAuth,
  extractToken
};
