function buildReferenceCode(caseId, date = new Date(), prefix = 'RWF') {
  const year = date.getUTCFullYear();
  const serial = String(caseId).padStart(5, '0');
  return `${prefix}-${year}-${serial}`;
}

module.exports = {
  buildReferenceCode
};
