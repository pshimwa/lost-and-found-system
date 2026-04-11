const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const db = require('../config/database');
const { requireFields } = require('../utils/validators');
const { sendEmail } = require('../services/mailerService');
const {
  RESET_CODE_LENGTH,
  RESET_MAX_ATTEMPTS,
  RESET_TTL_MINUTES,
  normalizeResetCode,
  cleanupExpiredClientPasswordResets,
  clearClientPasswordResetsForUser,
  createClientPasswordReset,
  getLatestClientPasswordReset,
  registerFailedClientPasswordResetAttempt,
  markClientPasswordResetVerified,
  isResetCodeMatch,
  isResetTokenMatch,
} = require('../services/clientPasswordResetService');

const JWT_SECRET = process.env.JWT_SECRET || 'dev_only_change_me';
const ACCESS_TTL = '8h';

function normalizePhone(phone) {
  return String(phone || '').replace(/\s+/g, '').trim();
}

function normalizeEmail(email) {
  return String(email || '').trim().toLowerCase();
}

function isValidEmail(email) {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(String(email || '').trim());
}

function validatePassword(value) {
  const password = String(value || '');
  if (password.length < 6) {
    return 'Password must be at least 6 characters';
  }
  return null;
}

function issueToken(client) {
  return jwt.sign(
    {
      sub: client.id,
      role: 'CLIENT',
      full_name: client.full_name,
      phone: client.phone,
      email: client.email,
      type: 'access'
    },
    JWT_SECRET,
    { expiresIn: ACCESS_TTL }
  );
}

async function findClientByEmail(email) {
  return db('client_users')
    .whereRaw('LOWER(email) = ?', [normalizeEmail(email)])
    .first();
}

async function findClientByIdentifier(identifier) {
  const phone = normalizePhone(identifier);
  const email = normalizeEmail(identifier);

  return db('client_users')
    .where((builder) => {
      if (phone) {
        builder.where({ phone });
      }
      if (email) {
        builder.orWhereRaw('LOWER(email) = ?', [email]);
      }
    })
    .first();
}

function buildClientPasswordResetEmail(user, code) {
  return {
    subject: 'Citizen password reset code',
    text: [
      `Hello ${user.full_name || 'Citizen'},`,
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
        <h2 style="margin: 0 0 12px;">Citizen password reset</h2>
        <p>Hello ${user.full_name || 'Citizen'},</p>
        <p>Use this code to reset your password:</p>
        <div style="display: inline-block; padding: 12px 18px; margin: 8px 0 16px; border-radius: 8px; background: #e9f3fa; font-size: 24px; font-weight: 700; letter-spacing: 4px;">
          ${code}
        </div>
        <p>This code expires in <strong>${RESET_TTL_MINUTES} minutes</strong>.</p>
        <p>You have <strong>${RESET_MAX_ATTEMPTS} attempts</strong> to enter it correctly.</p>
        <p>If you did not request this reset, you can ignore this email.</p>
      </div>
    `
  };
}

async function register(req, res) {
  try {
    const required = requireFields(req.body, ['full_name', 'phone', 'email', 'password']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const phone = normalizePhone(req.body.phone);
    const fullName = String(req.body.full_name || '').trim();
    const password = String(req.body.password || '');
    const email = normalizeEmail(req.body.email);

    if (!fullName) {
      return res.status(400).json({ message: 'Full name is required' });
    }
    if (!phone) {
      return res.status(400).json({ message: 'Phone number is required' });
    }
    if (!email) {
      return res.status(400).json({ message: 'Email is required' });
    }
    if (!isValidEmail(email)) {
      return res.status(400).json({ message: 'Enter a valid email address' });
    }

    const passwordError = validatePassword(password);
    if (passwordError) {
      return res.status(400).json({ message: passwordError });
    }

    const existingPhone = await db('client_users').where({ phone }).first();
    if (existingPhone) {
      return res.status(409).json({ message: 'An account with this phone number already exists' });
    }

    const existingEmail = await findClientByEmail(email);
    if (existingEmail) {
      return res.status(409).json({ message: 'An account with this email already exists' });
    }

    const password_hash = await bcrypt.hash(password, 10);
    const now = new Date().toISOString();

    const [id] = await db('client_users').insert({
      full_name: fullName,
      phone,
      email,
      password_hash,
      created_at: now,
      updated_at: now
    });

    const client = { id, full_name: fullName, phone, email };
    const token = issueToken(client);

    return res.status(201).json({
      token,
      user: { id, full_name: fullName, phone, email, role: 'CLIENT' }
    });
  } catch (error) {
    return res.status(500).json({ message: 'Registration failed', error: error.message });
  }
}

async function login(req, res) {
  try {
    const identifier = String(req.body.identifier || req.body.phone || req.body.email || '').trim();
    const password = String(req.body.password || '');

    if (!identifier || !password) {
      return res.status(400).json({ message: 'Email or phone number and password are required' });
    }

    const client = await findClientByIdentifier(identifier);
    if (!client) {
      return res.status(401).json({ message: 'Invalid email or phone number or password' });
    }

    if (client.is_suspended === true || client.is_suspended === 1 || client.suspended_at) {
      const reason = String(client.suspended_reason || '').trim();
      return res.status(403).json({
        message: reason.length > 0
          ? `Your account is suspended. Reason: ${reason}`
          : 'Your account is suspended. Please contact support.',
        suspended: true
      });
    }

    const valid = await bcrypt.compare(password, client.password_hash);
    if (!valid) {
      return res.status(401).json({ message: 'Invalid email or phone number or password' });
    }

    const token = issueToken(client);

    return res.json({
      token,
      user: {
        id: client.id,
        full_name: client.full_name,
        phone: client.phone,
        email: client.email,
        role: 'CLIENT'
      }
    });
  } catch (error) {
    return res.status(500).json({ message: 'Login failed', error: error.message });
  }
}

async function requestPasswordReset(req, res) {
  try {
    await cleanupExpiredClientPasswordResets();

    const email = normalizeEmail(req.body.email);
    if (!email) {
      return res.status(400).json({ message: 'Email is required' });
    }
    if (!isValidEmail(email)) {
      return res.status(400).json({ message: 'Enter a valid email address' });
    }

    const user = await findClientByEmail(email);
    if (!user) {
      return res.status(404).json({ message: 'No citizen account was found for this email' });
    }

    const reset = await createClientPasswordReset({
      userId: user.id,
      email: user.email
    });

    const emailPayload = buildClientPasswordResetEmail(user, reset.code);
    const emailResult = await sendEmail({
      to: user.email,
      subject: emailPayload.subject,
      text: emailPayload.text,
      html: emailPayload.html
    });

    if (!emailResult.sent || emailResult.mock) {
      await clearClientPasswordResetsForUser(user.id);
      return res.status(503).json({
        message: emailResult.mock
          ? 'SMTP email is not configured. Set SMTP_PASS before using citizen password reset.'
          : 'Failed to send reset code email'
      });
    }

    return res.json({
      message: 'Reset code sent to your email',
      expires_at: reset.expiresAt
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to start password reset', error: error.message });
  }
}

async function verifyPasswordReset(req, res) {
  try {
    await cleanupExpiredClientPasswordResets();

    const email = normalizeEmail(req.body.email);
    const code = normalizeResetCode(req.body.code);

    if (!email || !code) {
      return res.status(400).json({ message: 'Email and reset code are required' });
    }
    if (code.length !== RESET_CODE_LENGTH) {
      return res.status(400).json({ message: `Reset code must be exactly ${RESET_CODE_LENGTH} digits` });
    }

    const user = await findClientByEmail(email);
    if (!user) {
      return res.status(404).json({ message: 'No citizen account was found for this email' });
    }

    const resetRow = await getLatestClientPasswordReset({
      userId: user.id,
      email: user.email
    });

    if (!resetRow) {
      return res.status(400).json({ message: 'No active reset code was found. Request a new code.' });
    }

    if (!isResetCodeMatch(resetRow, code)) {
      const attemptResult = await registerFailedClientPasswordResetAttempt(resetRow);
      if (attemptResult.expired) {
        return res.status(400).json({
          message: 'Reset code expired after too many wrong attempts. Request a new code.'
        });
      }

      return res.status(400).json({
        message: `Reset code is invalid. ${attemptResult.remainingAttempts} attempt(s) remaining.`
      });
    }

    const resetToken = await markClientPasswordResetVerified(resetRow.id);

    return res.json({
      message: 'Reset code verified',
      reset_token: resetToken,
      expires_at: resetRow.expires_at
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to verify reset code', error: error.message });
  }
}

async function completePasswordReset(req, res) {
  try {
    await cleanupExpiredClientPasswordResets();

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

    const user = await findClientByEmail(email);
    if (!user) {
      return res.status(404).json({ message: 'No citizen account was found for this email' });
    }

    const resetRow = await getLatestClientPasswordReset({
      userId: user.id,
      email: user.email
    });

    if (!resetRow || !resetRow.verified_at || !isResetTokenMatch(resetRow, resetToken)) {
      return res.status(400).json({ message: 'Reset verification is invalid or expired. Request a new code.' });
    }

    const passwordHash = await bcrypt.hash(newPassword, 10);

    await db.transaction(async (trx) => {
      await trx('client_users').where({ id: user.id }).update({
        password_hash: passwordHash,
        updated_at: new Date().toISOString()
      });
      await clearClientPasswordResetsForUser(user.id, trx);
    });

    return res.json({ message: 'Password reset successful' });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to complete password reset', error: error.message });
  }
}

async function getMe(req, res) {
  try {
    const client = await db('client_users').where({ id: req.user.id }).first();
    if (!client) {
      return res.status(404).json({ message: 'Account not found' });
    }
    if (client.is_suspended === true || client.is_suspended === 1 || client.suspended_at) {
      return res.status(403).json({
        message: 'Your account is suspended. Please contact support.',
        suspended: true
      });
    }
    return res.json({
      id: client.id,
      full_name: client.full_name,
      phone: client.phone,
      email: client.email,
      role: 'CLIENT'
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load profile', error: error.message });
  }
}

module.exports = {
  register,
  login,
  requestPasswordReset,
  verifyPasswordReset,
  completePasswordReset,
  getMe
};
