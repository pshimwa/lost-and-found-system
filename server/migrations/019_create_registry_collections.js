exports.up = async function (knex) {
  await knex.schema.createTable('registry_collections', (table) => {
    table.increments('id').primary();
    table.string('name', 255).notNullable().unique();
    table.string('item_type', 50).notNullable(); // NATIONAL_ID, PASSPORT, etc.
    table.text('description').nullable();
    table.integer('created_by').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at').notNullable().defaultTo(knex.fn.now());
    table.index(['item_type']);
  });

  // Seed one default collection per existing sensitive item type
  const now = new Date().toISOString();
  const defaults = [
    { name: 'National IDs',      item_type: 'NATIONAL_ID',     description: 'Rwanda National Identity Cards' },
    { name: 'Passports',         item_type: 'PASSPORT',        description: 'Travel Passports' },
    { name: 'Driving Licences',  item_type: 'DRIVING_LICENCE', description: 'Driving Licences' },
    { name: 'Bank Cards',        item_type: 'BANK_CARD',       description: 'Bank / ATM Cards' },
    { name: 'Student Cards',     item_type: 'STUDENT_CARD',    description: 'General Student Cards' },
  ];
  for (const d of defaults) {
    await knex('registry_collections').insert({ ...d, created_at: now, updated_at: now });
  }
};

exports.down = async function (knex) {
  await knex.schema.dropTableIfExists('registry_collections');
};
