const crypto = require('crypto');

const refreshTokens = new Map();
const revokedAccessJtis = new Set();

function issueRefreshTokenId(userId) {
  const tokenId = crypto.randomUUID();
  refreshTokens.set(tokenId, {
    userId,
    createdAt: Date.now()
  });
  return tokenId;
}

function hasRefreshTokenId(tokenId, userId) {
  const record = refreshTokens.get(tokenId);
  if (!record) {
    return false;
  }
  return Number(record.userId) === Number(userId);
}

function revokeRefreshTokenId(tokenId) {
  if (!tokenId) {
    return;
  }
  refreshTokens.delete(tokenId);
}

function revokeAccessJti(jti) {
  if (!jti) {
    return;
  }
  revokedAccessJtis.add(jti);
}

function isAccessJtiRevoked(jti) {
  if (!jti) {
    return false;
  }
  return revokedAccessJtis.has(jti);
}

module.exports = {
  issueRefreshTokenId,
  hasRefreshTokenId,
  revokeRefreshTokenId,
  revokeAccessJti,
  isAccessJtiRevoked
};
