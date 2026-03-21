const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const db = require('../config/database');
const { sendEmail } = require('../services/mailerService');
const {
  issueRefreshTokenId,
  hasRefreshTokenId,
  revokeRefreshTokenId,
  revokeAccessJti
} = require('../services/sessionService');
const {
  RESET_CODE_LENGTH,
  RESET_MAX_ATTEMPTS,
  RESET_TTL_MINUTES,
  normalizeResetCode,
  cleanupExpiredAdminPasswordResets,
  clearAdminPasswordResetsForUser,
  createAdminPasswordReset,
  getLatestAdminPasswordReset,
  registerFailedAdminPasswordResetAttempt,
  markAdminPasswordResetVerified,
  isResetCodeMatch,
  isResetTokenMatch
} = require('../services/adminPasswordResetService');
const JWT_SECRET = process.env.JWT_SECRET || 'dev_only_change_me';

function normalizeEmail(email) {
  return String(email || '').trim().toLowerCase();
}

function validatePassword(value) {
  const password = String(value || '');
  if (password.length < 8) {
    return 'Password must be at least 8 characters long';
  }
  if (!/[A-Za-z]/.test(password) || !/\d/.test(password)) {
    return 'Password must contain both letters and numbers';
  }
  return null;
}

async function findActiveAdminByEmail(email) {
  return db('users')
    .whereRaw('LOWER(email) = ?', [normalizeEmail(email)])
    .where({ role: 'ADMIN', is_active: true })
    .first();
}

function buildAdminPasswordResetEmail(user, code) {
  return {
    subject: 'Admin password reset code',
    text: [
      `Hello ${user.full_name || 'Admin'},`,
      '',
      `Your password reset code is: ${code}`,
      '',
      `This code expires in ${RESET_TTL_MINUTES} minutes.`,
      `You have ${RESET_MAX_ATTEMPTS} attempts to enter it correctly.`,
      '',
      'If you did not request this reset, ignore this email.'
    ].join('\n'),
    html: `
      <div style="font-family: Arial, sans-serif; color: #18324a; line-height: 1.5;">
        <h2 style="margin: 0 0 12px;">Admin password reset</h2>
        <p>Hello ${user.full_name || 'Admin'},</p>
        <p>Use this code to reset your password:</p>
        <div style="display: inline-block; padding: 12px 18px; margin: 8px 0 16px; border-radius: 8px; background: #e9f3fa; font-size: 24px; font-weight: 700; letter-spacing: 3px;">
          ${code}
        </div>
        <p>This code expires in <strong>${RESET_TTL_MINUTES} minutes</strong>.</p>
        <p>You have <strong>${RESET_MAX_ATTEMPTS} attempts</strong> to enter it correctly.</p>
        <p>If you did not request this reset, you can ignore this email.</p>
      </div>
    `
  };
}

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

async function requestAdminPasswordReset(req, res) {
  try {
    await cleanupExpiredAdminPasswordResets();

    const email = normalizeEmail(req.body.email);
    if (!email) {
      return res.status(400).json({ message: 'Email is required' });
    }

    const user = await findActiveAdminByEmail(email);
    if (!user) {
      return res.status(404).json({ message: 'No active admin account was found for this email' });
    }

    const reset = await createAdminPasswordReset({
      userId: user.id,
      email: user.email
    });

    const emailPayload = buildAdminPasswordResetEmail(user, reset.code);
    const emailResult = await sendEmail({
      to: user.email,
      subject: emailPayload.subject,
      text: emailPayload.text,
      html: emailPayload.html
    });

    if (!emailResult.sent || emailResult.mock) {
      await clearAdminPasswordResetsForUser(user.id);
      return res.status(503).json({
        message: emailResult.mock
          ? 'SMTP email is not configured. Set SMTP_PASS before using admin password reset.'
          : 'Failed to send reset code email'
      });
    }

    if (req.audit) {
      await req.audit({
        action: 'ADMIN_PASSWORD_RESET_REQUESTED',
        userId: user.id,
        details: { email: user.email }
      });
    }

    return res.json({
      message: 'Reset code sent to your admin email',
      expires_at: reset.expiresAt
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to start password reset', error: error.message });
  }
}

async function verifyAdminPasswordReset(req, res) {
  try {
    await cleanupExpiredAdminPasswordResets();

    const email = normalizeEmail(req.body.email);
    const code = normalizeResetCode(req.body.code);
    if (!email || !code) {
      return res.status(400).json({ message: 'Email and reset code are required' });
    }

    if (code.length != RESET_CODE_LENGTH) {
      return res.status(400).json({ message: `Reset code must be exactly ${RESET_CODE_LENGTH} characters` });
    }

    const user = await findActiveAdminByEmail(email);
    if (!user) {
      return res.status(404).json({ message: 'No active admin account was found for this email' });
    }

    const resetRow = await getLatestAdminPasswordReset({
      userId: user.id,
      email: user.email
    });

    if (!resetRow) {
      return res.status(400).json({ message: 'No active reset code was found. Request a new code.' });
    }

    if (!isResetCodeMatch(resetRow, code)) {
      const attemptResult = await registerFailedAdminPasswordResetAttempt(resetRow);
      if (attemptResult.expired) {
        return res.status(400).json({
          message: 'Reset code expired after too many wrong attempts. Request a new code.'
        });
      }

      return res.status(400).json({
        message: `Reset code is invalid. ${attemptResult.remainingAttempts} attempt(s) remaining.`
      });
    }

    const resetToken = await markAdminPasswordResetVerified(resetRow.id);

    if (req.audit) {
      await req.audit({
        action: 'ADMIN_PASSWORD_RESET_CODE_VERIFIED',
        userId: user.id,
        details: { email: user.email }
      });
    }

    return res.json({
      message: 'Reset code verified',
      reset_token: resetToken,
      expires_at: resetRow.expires_at
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to verify reset code', error: error.message });
  }
}

async function completeAdminPasswordReset(req, res) {
  try {
    await cleanupExpiredAdminPasswordResets();

    const email = normalizeEmail(req.body.email);
    const resetToken = String(req.body.reset_token || '').trim();
    const newPassword = String(req.body.new_password || '');

    if (!email || !resetToken || !newPassword) {
      return res.status(400).json({ message: 'Email, reset token, and new password are required' });
    }

    const passwordError = validatePassword(newPassword);
    if (passwordError) {
      return res.status(400).json({ message: passwordError });
    }

    const user = await findActiveAdminByEmail(email);
    if (!user) {
      return res.status(404).json({ message: 'No active admin account was found for this email' });
    }

    const resetRow = await getLatestAdminPasswordReset({
      userId: user.id,
      email: user.email
    });

    if (!resetRow || !resetRow.verified_at || !isResetTokenMatch(resetRow, resetToken)) {
      return res.status(400).json({ message: 'Reset verification is invalid or expired. Request a new code.' });
    }

    const passwordHash = await bcrypt.hash(newPassword, 12);

    await db.transaction(async (trx) => {
      await trx('users').where({ id: user.id }).update({
        password_hash: passwordHash,
        updated_at: new Date().toISOString()
      });
      await clearAdminPasswordResetsForUser(user.id, trx);
    });

    if (req.audit) {
      await req.audit({
        action: 'ADMIN_PASSWORD_RESET_COMPLETED',
        userId: user.id,
        details: { email: user.email }
      });
    }

    return res.json({ message: 'Password reset successful. You can sign in with the new password now.' });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to reset password', error: error.message });
  }
}

module.exports = {
  login,
  refresh,
  logout,
  updateOwnProfile,
  requestAdminPasswordReset,
  verifyAdminPasswordReset,
  completeAdminPasswordReset
};
