const crypto = require('crypto');
const db = require('../config/database');

const RESET_CODE_LENGTH = 12;
const RESET_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const RESET_TTL_MINUTES = Math.max(1, Number(process.env.ADMIN_RESET_CODE_TTL_MINUTES || 5));
const RESET_MAX_ATTEMPTS = Math.max(1, Number(process.env.ADMIN_RESET_MAX_ATTEMPTS || 5));
const RESET_CLEANUP_MS = Math.max(15000, Number(process.env.ADMIN_RESET_CLEANUP_MS || 60000));

function nowIso() {
  return new Date().toISOString();
}

function hashSecret(value) {
  return crypto.createHash('sha256').update(String(value)).digest('hex');
}

function normalizeResetCode(code) {
  return String(code || '').trim().toUpperCase();
}

function generateResetCode() {
  let code = '';
  while (code.length < RESET_CODE_LENGTH) {
    const bytes = crypto.randomBytes(RESET_CODE_LENGTH);
    for (const byte of bytes) {
      code += RESET_ALPHABET[byte % RESET_ALPHABET.length];
      if (code.length >= RESET_CODE_LENGTH) {
        break;
      }
    }
  }
  return code;
}

function generateResetToken() {
  return `${crypto.randomUUID()}${crypto.randomUUID()}`.replace(/-/g, '');
}

function buildExpiryIso() {
  return new Date(Date.now() + (RESET_TTL_MINUTES * 60 * 1000)).toISOString();
}

async function cleanupExpiredAdminPasswordResets(database = db) {
  return database('admin_password_resets')
    .where('expires_at', '<=', nowIso())
    .del();
}

async function clearAdminPasswordResetsForUser(userId, database = db) {
  return database('admin_password_resets').where({ user_id: userId }).del();
}

async function createAdminPasswordReset({ userId, email }, database = db) {
  await cleanupExpiredAdminPasswordResets(database);
  await clearAdminPasswordResetsForUser(userId, database);

  const code = generateResetCode();
  const expiresAt = buildExpiryIso();
  await database('admin_password_resets').insert({
    user_id: userId,
    email,
    code_hash: hashSecret(normalizeResetCode(code)),
    reset_token_hash: null,
    attempt_count: 0,
    verified_at: null,
    expires_at: expiresAt,
    created_at: nowIso(),
    updated_at: nowIso(),
  });

  return { code, expiresAt };
}

async function getLatestAdminPasswordReset({ userId, email }, database = db) {
  await cleanupExpiredAdminPasswordResets(database);
  return database('admin_password_resets')
    .where({ user_id: userId, email })
    .orderBy('created_at', 'desc')
    .first();
}

async function registerFailedAdminPasswordResetAttempt(row, database = db) {
  const nextCount = Number(row.attempt_count || 0) + 1;
  if (nextCount >= RESET_MAX_ATTEMPTS) {
    await database('admin_password_resets').where({ id: row.id }).del();
    return {
      expired: true,
      remainingAttempts: 0,
    };
  }

  await database('admin_password_resets').where({ id: row.id }).update({
    attempt_count: nextCount,
    updated_at: nowIso(),
  });

  return {
    expired: false,
    remainingAttempts: RESET_MAX_ATTEMPTS - nextCount,
  };
}

async function markAdminPasswordResetVerified(rowId, database = db) {
  const resetToken = generateResetToken();
  await database('admin_password_resets').where({ id: rowId }).update({
    verified_at: nowIso(),
    reset_token_hash: hashSecret(resetToken),
    updated_at: nowIso(),
  });
  return resetToken;
}

function isResetCodeMatch(row, code) {
  return row?.code_hash === hashSecret(normalizeResetCode(code));
}

function isResetTokenMatch(row, resetToken) {
  return row?.reset_token_hash === hashSecret(String(resetToken || '').trim());
}

function startAdminPasswordResetCleanup() {
  cleanupExpiredAdminPasswordResets().catch(() => {});
  const timer = setInterval(() => {
    cleanupExpiredAdminPasswordResets().catch(() => {});
  }, RESET_CLEANUP_MS);
  if (typeof timer.unref === 'function') {
    timer.unref();
  }
}

module.exports = {
  RESET_CODE_LENGTH,
  RESET_TTL_MINUTES,
  RESET_MAX_ATTEMPTS,
  normalizeResetCode,
  cleanupExpiredAdminPasswordResets,
  clearAdminPasswordResetsForUser,
  createAdminPasswordReset,
  getLatestAdminPasswordReset,
  registerFailedAdminPasswordResetAttempt,
  markAdminPasswordResetVerified,
  isResetCodeMatch,
  isResetTokenMatch,
  startAdminPasswordResetCleanup,
};
