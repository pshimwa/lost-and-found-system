const db = require('../config/database');

let freezeColumnPromise = null;

async function supportsCaseFreeze() {
  if (!freezeColumnPromise) {
    freezeColumnPromise = db.schema
      .hasColumn('found_cases', 'is_frozen')
      .catch(() => false);
  }
  return freezeColumnPromise;
}

module.exports = {
  supportsCaseFreeze
};
