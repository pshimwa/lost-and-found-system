require('dotenv').config({ quiet: true });

const knex = require('knex')(require('../knexfile')[process.env.NODE_ENV || 'development']);

async function ensureColumn(tableName, columnName, addColumn) {
  const exists = await knex.schema.hasColumn(tableName, columnName);
  if (!exists) {
    await knex.schema.alterTable(tableName, addColumn);
  }
}

async function main() {
  const migrationName = '025_add_registry_collection_rules_and_entry_details.js';
  const existing = await knex('knex_migrations').where({ name: migrationName }).first();

  if (!existing) {
    await ensureColumn('people_registry', 'document_details', (table) => {
      table.text('document_details').nullable();
    });

    await ensureColumn('registry_collections', 'document_number_max_length', (table) => {
      table.integer('document_number_max_length').nullable();
    });
    await ensureColumn('registry_collections', 'document_number_charset', (table) => {
      table.string('document_number_charset', 32).notNullable().defaultTo('ALPHANUMERIC');
    });
    await ensureColumn('registry_collections', 'requires_passport_expiry', (table) => {
      table.boolean('requires_passport_expiry').notNullable().defaultTo(false);
    });
    await ensureColumn('registry_collections', 'requires_driving_categories', (table) => {
      table.boolean('requires_driving_categories').notNullable().defaultTo(false);
    });
    await ensureColumn('registry_collections', 'requires_bank_account_number', (table) => {
      table.boolean('requires_bank_account_number').notNullable().defaultTo(false);
    });
    await ensureColumn('registry_collections', 'bank_account_number_max_length', (table) => {
      table.integer('bank_account_number_max_length').nullable();
    });

    await knex('registry_collections').where({ item_type: 'NATIONAL_ID' }).update({
      document_number_max_length: 16,
      document_number_charset: 'NUMERIC_ONLY',
      requires_passport_expiry: false,
      requires_driving_categories: false,
      requires_bank_account_number: false,
      bank_account_number_max_length: null
    });

    await knex('registry_collections').where({ item_type: 'PASSPORT' }).update({
      document_number_max_length: 9,
      document_number_charset: 'ALPHANUMERIC',
      requires_passport_expiry: true,
      requires_driving_categories: false,
      requires_bank_account_number: false,
      bank_account_number_max_length: null
    });

    await knex('registry_collections').where({ item_type: 'DRIVING_LICENCE' }).update({
      document_number_max_length: 15,
      document_number_charset: 'ALPHANUMERIC',
      requires_passport_expiry: false,
      requires_driving_categories: true,
      requires_bank_account_number: false,
      bank_account_number_max_length: null
    });

    await knex('registry_collections').where({ item_type: 'BANK_CARD' }).update({
      document_number_max_length: 19,
      document_number_charset: 'NUMERIC_ONLY',
      requires_passport_expiry: false,
      requires_driving_categories: false,
      requires_bank_account_number: true,
      bank_account_number_max_length: 16
    });

    await knex('registry_collections').where({ item_type: 'STUDENT_CARD' }).update({
      document_number_max_length: 20,
      document_number_charset: 'ALPHANUMERIC',
      requires_passport_expiry: false,
      requires_driving_categories: false,
      requires_bank_account_number: false,
      bank_account_number_max_length: null
    });

    const batchRow = await knex('knex_migrations').max({ batch: 'batch' }).first();
    await knex('knex_migrations').insert({
      name: migrationName,
      batch: Number(batchRow?.batch || 0) + 1,
      migration_time: new Date().toISOString()
    });
  }

  const collectionColumns = await knex.raw("PRAGMA table_info('registry_collections')");
  const registryColumns = await knex.raw("PRAGMA table_info('people_registry')");
  console.log(JSON.stringify({
    applied: !existing,
    collection_columns: collectionColumns,
    registry_columns: registryColumns
  }, null, 2));
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(() => knex.destroy());
