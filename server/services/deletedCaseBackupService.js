const crypto = require('crypto');
function getEncryptionKey() {
  const secret = process.env.BACKUP_ENCRYPTION_KEY || 'dev-only-backup-secret-change-me';
  return crypto.createHash('sha256').update(secret).digest();
}

function encryptPayload(payload) {
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', getEncryptionKey(), iv);
  const serialized = JSON.stringify(payload);
  const encrypted = Buffer.concat([
    cipher.update(serialized, 'utf8'),
    cipher.final()
  ]);
  const tag = cipher.getAuthTag();

  return {
    iv: iv.toString('base64'),
    tag: tag.toString('base64'),
    content: encrypted.toString('base64')
  };
}

async function backupDeletedCase({
  trx,
  caseRow,
  claims,
  notifications,
  inventory,
  audits,
  deletedBy,
  reason
}) {
  const encrypted = encryptPayload({
    case: caseRow,
    claims,
    notifications,
    inventory,
    audits
  });

  const insertResult = await trx('deleted_case_backups').insert({
    case_id: caseRow.id,
    reference_code: caseRow.reference_code,
    payload_ciphertext: encrypted.content,
    payload_iv: encrypted.iv,
    payload_tag: encrypted.tag,
    deleted_by: deletedBy,
    delete_reason: reason || null,
    deleted_at: new Date().toISOString(),
    created_at: new Date().toISOString(),
    updated_at: new Date().toISOString()
  });

  return Array.isArray(insertResult) ? insertResult[0] : insertResult;
}

function decryptPayload(row) {
  const decipher = crypto.createDecipheriv(
    'aes-256-gcm',
    getEncryptionKey(),
    Buffer.from(row.payload_iv, 'base64')
  );
  decipher.setAuthTag(Buffer.from(row.payload_tag, 'base64'));

  const decrypted = Buffer.concat([
    decipher.update(Buffer.from(row.payload_ciphertext, 'base64')),
    decipher.final()
  ]);

  return JSON.parse(decrypted.toString('utf8'));
}

module.exports = {
  backupDeletedCase,
  decryptPayload
};
