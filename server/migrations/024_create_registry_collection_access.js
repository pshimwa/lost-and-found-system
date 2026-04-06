exports.up = async function (knex) {
  const exists = await knex.schema.hasTable('registry_collection_access');
  if (exists) {
    return;
  }

  await knex.schema.createTable('registry_collection_access', (table) => {
    table.increments('id').primary();
    table
      .integer('collection_id')
      .unsigned()
      .notNullable()
      .references('id')
      .inTable('registry_collections')
      .onDelete('CASCADE');
    table
      .integer('user_id')
      .unsigned()
      .notNullable()
      .references('id')
      .inTable('users')
      .onDelete('CASCADE');
    table
      .integer('assigned_by')
      .unsigned()
      .nullable()
      .references('id')
      .inTable('users')
      .onDelete('SET NULL');
    table.datetime('created_at').notNullable().defaultTo(knex.fn.now());
    table.unique(['collection_id', 'user_id']);
    table.index(['collection_id']);
    table.index(['user_id']);
  });
};

exports.down = async function (knex) {
  const exists = await knex.schema.hasTable('registry_collection_access');
  if (!exists) {
    return;
  }
  await knex.schema.dropTableIfExists('registry_collection_access');
};
