const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const db = require('../config/database');
const {
  issueRefreshTokenId,
  hasRefreshTokenId,
  revokeRefreshTokenId,
  revokeAccessJti
} = require('../services/sessionService');
const JWT_SECRET = process.env.JWT_SECRET || 'dev_only_change_me';

function signAccessToken(user) {
  const jti = crypto.randomUUID();
  const token = jwt.sign(
    {
      sub: user.id,
      role: user.role,
      district: user.district,
      email: user.email,
      full_name: user.full_name,
      type: 'access',
      jti
    },
    JWT_SECRET,
    { expiresIn: process.env.JWT_EXPIRES_IN || '8h' }
  );

  return { token, jti };
}

function signRefreshToken(user) {
  const refreshJti = issueRefreshTokenId(user.id);
  const token = jwt.sign(
    {
      sub: user.id,
      type: 'refresh',
      jti: refreshJti
    },
    JWT_SECRET,
    { expiresIn: process.env.JWT_REFRESH_EXPIRES_IN || '7d' }
  );

  return { token, refreshJti };
}

async function login(req, res) {
  try {
    const { email, password } = req.body;
    if (!email || !password) {
      return res.status(400).json({ message: 'Email and password are required' });
    }

    const user = await db('users')
      .where({ email })
      .where({ is_active: true })
      .first();

    if (!user) {
      return res.status(401).json({ message: 'Invalid credentials' });
    }

    const matches = await bcrypt.compare(password, user.password_hash);
    if (!matches) {
      return res.status(401).json({ message: 'Invalid credentials' });
    }

    const access = signAccessToken(user);
    const refresh = signRefreshToken(user);

    if (req.audit) {
      await req.audit({
        action: 'USER_LOGIN',
        userId: user.id,
        details: { email: user.email }
      });
    }

    return res.json({
      token: access.token,
      refresh_token: refresh.token,
      user: {
        id: user.id,
        full_name: user.full_name,
        email: user.email,
        role: user.role,
        district: user.district
      }
    });
  } catch (error) {
    return res.status(500).json({ message: 'Login failed', error: error.message });
  }
}

async function refresh(req, res) {
  try {
    const { refresh_token: refreshToken } = req.body;
    if (!refreshToken) {
      return res.status(400).json({ message: 'refresh_token is required' });
    }

    const payload = jwt.verify(refreshToken, JWT_SECRET);
    if (payload.type !== 'refresh') {
      return res.status(401).json({ message: 'Invalid token type' });
    }

    const exists = hasRefreshTokenId(payload.jti, payload.sub);
    if (!exists) {
      return res.status(401).json({ message: 'Refresh token revoked' });
    }

    const user = await db('users').where({ id: payload.sub, is_active: true }).first();
    if (!user) {
      return res.status(401).json({ message: 'User no longer active' });
    }

    revokeRefreshTokenId(payload.jti);
    const access = signAccessToken(user);
    const refresh = signRefreshToken(user);

    return res.json({
      token: access.token,
      refresh_token: refresh.token
    });
  } catch (error) {
    return res.status(401).json({ message: 'Invalid refresh token' });
  }
}

async function logout(req, res) {
  try {
    const { refresh_token: refreshToken } = req.body;

    if (req.user?.jti) {
      revokeAccessJti(req.user.jti);
    }

    if (refreshToken) {
      try {
        const payload = jwt.verify(refreshToken, JWT_SECRET);
        if (payload.type === 'refresh') {
          revokeRefreshTokenId(payload.jti);
        }
      } catch (_error) {
        // Ignore invalid refresh token on logout.
      }
    }

    if (req.audit && req.user) {
      await req.audit({
        action: 'USER_LOGOUT',
        userId: req.user.id,
        details: { email: req.user.email }
      });
    }

    return res.json({ message: 'Logged out successfully' });
  } catch (error) {
    return res.status(500).json({ message: 'Logout failed', error: error.message });
  }
}

async function updateOwnProfile(req, res) {
  try {
    const fullName = String(req.body.full_name || '').trim();
    if (!fullName) {
      return res.status(400).json({ message: 'full_name is required' });
    }

    await db('users').where({ id: req.user.id }).update({
      full_name: fullName,
      updated_at: new Date().toISOString()
    });

    const user = await db('users')
      .where({ id: req.user.id })
      .select('id', 'full_name', 'email', 'role', 'district')
      .first();

    if (req.audit) {
      await req.audit({
        action: 'PROFILE_UPDATED',
        userId: req.user.id,
        details: { fields: ['full_name'] }
      });
    }

    return res.json({ user });
  } catch (error) {
    return res.status(500).json({ message: 'Profile update failed', error: error.message });
  }
}

module.exports = {
  login,
  refresh,
  logout,
  updateOwnProfile
};
