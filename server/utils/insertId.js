function extractInsertId(insertResult) {
  if (Array.isArray(insertResult)) {
    const first = insertResult[0];
    if (typeof first === 'object' && first?.id) {
      return first.id;
    }
    return first;
  }
  return insertResult;
}

module.exports = {
  extractInsertId
};
