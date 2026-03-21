exports.up = async function up(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.boolean('is_frozen').notNullable().defaultTo(false);
    table.integer('frozen_by').unsigned().nullable().references('id').inTable('users').onDelete('SET NULL');
    table.timestamp('frozen_at').nullable();
    table.text('freeze_reason').nullable();
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.dropColumn('freeze_reason');
    table.dropColumn('frozen_at');
    table.dropColumn('frozen_by');
    table.dropColumn('is_frozen');
  });
};
