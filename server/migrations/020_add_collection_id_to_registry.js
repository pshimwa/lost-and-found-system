exports.up = async function (knex) {
  await knex.schema.alterTable('people_registry', (table) => {
    table
      .integer('collection_id')
      .unsigned()
      .nullable()
      .references('id')
      .inTable('registry_collections')
      .onDelete('SET NULL');
    table.index(['collection_id']);
  });

  // Assign existing entries to their default collection by item_type
  const collections = await knex('registry_collections').select('id', 'item_type');
  for (const col of collections) {
    await knex('people_registry')
      .whereNull('collection_id')
      .where('document_type', col.item_type)
      .update({ collection_id: col.id });
  }
};

exports.down = async function (knex) {
  await knex.schema.alterTable('people_registry', (table) => {
    table.dropColumn('collection_id');
  });
};
