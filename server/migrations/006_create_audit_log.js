exports.up = async function up(knex) {
  await knex.schema.createTable('audit_log', (table) => {
    table.increments('id').primary();
    table.integer('user_id').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.integer('case_id').unsigned().references('id').inTable('found_cases').onDelete('SET NULL');
    table.string('action', 100).notNullable();
    table.text('details').nullable();
    table.string('ip_address', 50).nullable();
    table.timestamp('timestamp').notNullable().defaultTo(knex.fn.now());
    table.index(['case_id']);
    table.index(['user_id']);
    table.index(['action']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('audit_log');
};
