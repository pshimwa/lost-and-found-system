exports.up = async function up(knex) {
  await knex.schema.createTable('admin_password_resets', (table) => {
    table.increments('id').primary();
    table.integer('user_id').unsigned().notNullable().references('id').inTable('users').onDelete('CASCADE');
    table.string('email', 255).notNullable();
    table.string('code_hash', 255).notNullable();
    table.string('reset_token_hash', 255).nullable();
    table.integer('attempt_count').notNullable().defaultTo(0);
    table.timestamp('verified_at').nullable();
    table.timestamp('expires_at').notNullable();
    table.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at').notNullable().defaultTo(knex.fn.now());
    table.index(['user_id']);
    table.index(['email']);
    table.index(['expires_at']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('admin_password_resets');
};
