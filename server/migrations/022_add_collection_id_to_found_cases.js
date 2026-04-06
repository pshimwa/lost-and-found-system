exports.up = async function up(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table
      .integer('collection_id')
      .unsigned()
      .nullable()
      .references('id')
      .inTable('registry_collections')
      .onDelete('SET NULL');
    table.index(['collection_id']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.dropIndex(['collection_id']);
    table.dropColumn('collection_id');
  });
};
