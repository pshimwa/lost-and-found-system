exports.up = function (knex) {
  return knex.schema.createTable('client_users', (table) => {
    table.increments('id').primary();
    table.string('full_name').notNullable();
    table.string('phone').notNullable().unique();
    table.string('email').nullable();
    table.string('password_hash').notNullable();
    table.datetime('created_at').notNullable().defaultTo(knex.fn.now());
    table.datetime('updated_at').notNullable().defaultTo(knex.fn.now());
  });
};

exports.down = function (knex) {
  return knex.schema.dropTableIfExists('client_users');
};
