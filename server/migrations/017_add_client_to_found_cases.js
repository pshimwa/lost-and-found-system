exports.up = function (knex) {
  return knex.schema.alterTable('found_cases', (table) => {
    table.integer('posted_by_client_id').nullable().references('id').inTable('client_users').onDelete('SET NULL');
    table.string('holder_location_text').nullable();
  });
};

exports.down = function (knex) {
  return knex.schema.alterTable('found_cases', (table) => {
    table.dropColumn('posted_by_client_id');
    table.dropColumn('holder_location_text');
  });
};
