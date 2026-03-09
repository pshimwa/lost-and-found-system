exports.up = async function up(knex) {
  await knex.schema.createTable('inventory_ledger', (table) => {
    table.increments('id').primary();
    table.integer('case_id').unsigned().notNullable().references('id').inTable('found_cases').onDelete('CASCADE');
    table.string('movement_type', 10).notNullable();
    table.integer('handled_by').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.text('notes').nullable();
    table.timestamp('timestamp').notNullable().defaultTo(knex.fn.now());
    table.index(['case_id', 'movement_type']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('inventory_ledger');
};
