exports.up = async function up(knex) {
  await knex.schema.createTable('people_registry', (table) => {
    table.increments('id').primary();
    table.string('document_number', 100).notNullable();
    table.string('document_type', 50).notNullable();
    table.string('full_name', 255).notNullable();
    table.string('phone', 20).notNullable();
    table.string('email', 255).nullable();
    table.integer('registered_by').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.string('source', 50).notNullable().defaultTo('MANUAL');
    table.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at').notNullable().defaultTo(knex.fn.now());
    table.unique(['document_number', 'document_type']);
    table.index(['document_number', 'document_type']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('people_registry');
};
