exports.up = async function up(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.timestamp('handover_confirmation_requested_at').nullable();
    table.integer('handover_confirmation_requested_by_client_id').unsigned().nullable();
    table.timestamp('handover_confirmed_at').nullable();
    table.integer('handover_confirmed_by_client_id').unsigned().nullable();
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.dropColumn('handover_confirmation_requested_at');
    table.dropColumn('handover_confirmation_requested_by_client_id');
    table.dropColumn('handover_confirmed_at');
    table.dropColumn('handover_confirmed_by_client_id');
  });
};
