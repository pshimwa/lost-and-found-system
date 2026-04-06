exports.up = async function up(knex) {
  await knex.schema.alterTable('registry_collections', (table) => {
    table.dropUnique(['name']);
    table.unique(['created_by', 'name']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('registry_collections', (table) => {
    table.dropUnique(['created_by', 'name']);
    table.unique(['name']);
  });
};
