exports.up = async function up(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.text('document_details').nullable();
  });

  await knex.schema.alterTable('lost_cases', (table) => {
    table.text('document_details').nullable();
  });

  await knex.schema.createTable('deleted_case_backups', (table) => {
    table.increments('id').primary();
    table.integer('case_id').unsigned().nullable();
    table.string('reference_code', 30).notNullable();
    table.text('payload_ciphertext').notNullable();
    table.string('payload_iv', 255).notNullable();
    table.string('payload_tag', 255).notNullable();
    table.integer('deleted_by').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.text('delete_reason').nullable();
    table.timestamp('deleted_at').notNullable();
    table.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at').notNullable().defaultTo(knex.fn.now());
    table.index(['reference_code']);
    table.index(['deleted_at']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('deleted_case_backups');

  await knex.schema.alterTable('lost_cases', (table) => {
    table.dropColumn('document_details');
  });

  await knex.schema.alterTable('found_cases', (table) => {
    table.dropColumn('document_details');
  });
};
