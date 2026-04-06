exports.up = async function up(knex) {
  await knex.schema.alterTable('people_registry', (table) => {
    table.dropUnique(['document_number', 'document_type']);
    table.unique(['collection_id', 'document_number', 'document_type']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('people_registry', (table) => {
    table.dropUnique(['collection_id', 'document_number', 'document_type']);
    table.unique(['document_number', 'document_type']);
  });
};
