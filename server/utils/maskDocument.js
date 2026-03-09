function maskDocument(documentNumber = '') {
  if (!documentNumber) {
    return '';
  }

  if (documentNumber.length <= 4) {
    return '*'.repeat(documentNumber.length);
  }

  const visible = documentNumber.slice(-4);
  return `${'*'.repeat(Math.max(0, documentNumber.length - 4))}${visible}`;
}

module.exports = {
  maskDocument
};
