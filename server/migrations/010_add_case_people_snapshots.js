exports.up = async function up(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.text('finder_details').nullable();
    table.text('last_notified_details').nullable();
    table.text('resolution_details').nullable();
  });

  await knex.schema.alterTable('notifications', (table) => {
    table.text('recipient_details').nullable();
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('notifications', (table) => {
    table.dropColumn('recipient_details');
  });

  await knex.schema.alterTable('found_cases', (table) => {
    table.dropColumn('finder_details');
    table.dropColumn('last_notified_details');
    table.dropColumn('resolution_details');
  });
};
