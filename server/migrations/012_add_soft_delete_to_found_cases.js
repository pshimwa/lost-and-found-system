exports.up = async function up(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.timestamp('deleted_at').nullable();
    table.integer('deleted_by').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.text('delete_reason').nullable();
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.dropColumn('delete_reason');
    table.dropColumn('deleted_by');
    table.dropColumn('deleted_at');
  });
};
