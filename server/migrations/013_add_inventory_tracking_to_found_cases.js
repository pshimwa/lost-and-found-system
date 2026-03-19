const SENSITIVE_ITEM_TYPES = [
  'NATIONAL_ID',
  'PASSPORT',
  'DRIVING_LICENCE',
  'BANK_CARD',
  'STUDENT_CARD',
];

exports.up = async function up(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.boolean('inventory_tracking_enabled').notNullable().defaultTo(true);
  });

  await knex('found_cases')
    .whereNotIn('item_type', SENSITIVE_ITEM_TYPES)
    .andWhereNot('category', 'SENSITIVE_DOCUMENT')
    .whereNotExists(function whereNoInventory() {
      this.select(knex.raw('1'))
        .from('inventory_ledger as l')
        .whereRaw('l.case_id = found_cases.id');
    })
    .update({ inventory_tracking_enabled: false });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.dropColumn('inventory_tracking_enabled');
  });
};
