exports.up = async function up(knex) {
  const hasRegistryDetails = await knex.schema.hasColumn('people_registry', 'document_details');
  if (!hasRegistryDetails) {
    await knex.schema.alterTable('people_registry', (table) => {
      table.text('document_details').nullable();
    });
  }

  const collectionColumns = [
    ['document_number_max_length', (table) => table.integer('document_number_max_length').nullable()],
    ['document_number_charset', (table) => table.string('document_number_charset', 32).notNullable().defaultTo('ALPHANUMERIC')],
    ['requires_passport_expiry', (table) => table.boolean('requires_passport_expiry').notNullable().defaultTo(false)],
    ['requires_driving_categories', (table) => table.boolean('requires_driving_categories').notNullable().defaultTo(false)],
    ['requires_bank_account_number', (table) => table.boolean('requires_bank_account_number').notNullable().defaultTo(false)],
    ['bank_account_number_max_length', (table) => table.integer('bank_account_number_max_length').nullable()],
  ];

  for (const [columnName, addColumn] of collectionColumns) {
    const exists = await knex.schema.hasColumn('registry_collections', columnName);
    if (!exists) {
      await knex.schema.alterTable('registry_collections', (table) => {
        addColumn(table);
      });
    }
  }

  await knex('registry_collections')
    .where({ item_type: 'NATIONAL_ID' })
    .update({
      document_number_max_length: 16,
      document_number_charset: 'NUMERIC_ONLY',
      requires_passport_expiry: false,
      requires_driving_categories: false,
      requires_bank_account_number: false,
      bank_account_number_max_length: null,
    });

  await knex('registry_collections')
    .where({ item_type: 'PASSPORT' })
    .update({
      document_number_max_length: 9,
      document_number_charset: 'ALPHANUMERIC',
      requires_passport_expiry: true,
      requires_driving_categories: false,
      requires_bank_account_number: false,
      bank_account_number_max_length: null,
    });

  await knex('registry_collections')
    .where({ item_type: 'DRIVING_LICENCE' })
    .update({
      document_number_max_length: 15,
      document_number_charset: 'ALPHANUMERIC',
      requires_passport_expiry: false,
      requires_driving_categories: true,
      requires_bank_account_number: false,
      bank_account_number_max_length: null,
    });

  await knex('registry_collections')
    .where({ item_type: 'BANK_CARD' })
    .update({
      document_number_max_length: 19,
      document_number_charset: 'NUMERIC_ONLY',
      requires_passport_expiry: false,
      requires_driving_categories: false,
      requires_bank_account_number: true,
      bank_account_number_max_length: 16,
    });

  await knex('registry_collections')
    .where({ item_type: 'STUDENT_CARD' })
    .update({
      document_number_max_length: 20,
      document_number_charset: 'ALPHANUMERIC',
      requires_passport_expiry: false,
      requires_driving_categories: false,
      requires_bank_account_number: false,
      bank_account_number_max_length: null,
    });
};

exports.down = async function down(knex) {
  const collectionColumns = [
    'document_number_max_length',
    'document_number_charset',
    'requires_passport_expiry',
    'requires_driving_categories',
    'requires_bank_account_number',
    'bank_account_number_max_length',
  ];

  for (const columnName of collectionColumns) {
    const exists = await knex.schema.hasColumn('registry_collections', columnName);
    if (exists) {
      await knex.schema.alterTable('registry_collections', (table) => {
        table.dropColumn(columnName);
      });
    }
  }

  const hasRegistryDetails = await knex.schema.hasColumn('people_registry', 'document_details');
  if (hasRegistryDetails) {
    await knex.schema.alterTable('people_registry', (table) => {
      table.dropColumn('document_details');
    });
  }
};

exports.config = {
  transaction: false
};
