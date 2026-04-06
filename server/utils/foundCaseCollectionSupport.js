const db = require('../config/database');

let collectionColumnPromise = null;

async function supportsFoundCaseCollection() {
  if (!collectionColumnPromise) {
    collectionColumnPromise = db.schema
      .hasColumn('found_cases', 'collection_id')
      .catch(() => false);
  }
  return collectionColumnPromise;
}

module.exports = {
  supportsFoundCaseCollection
};
