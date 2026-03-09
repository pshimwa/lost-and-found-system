exports.up = async function up(knex) {
  await knex.schema.createTable('lost_cases', (table) => {
    table.increments('id').primary();
    table.string('reference_code', 30).notNullable().unique();
    table.string('category', 40).notNullable();
    table.string('item_type', 100).notNullable();
    table.string('document_number', 100).nullable();
    table.string('title', 255).notNullable();
    table.text('description').nullable();
    table.string('district', 100).notNullable();
    table.string('sector', 100).notNullable();
    table.date('lost_date').nullable();
    table.string('reporter_name', 255).notNullable();
    table.string('reporter_phone', 20).notNullable();
    table.string('reporter_email', 255).nullable();
    table.string('status', 40).notNullable().defaultTo('OPEN');
    table.integer('matched_found_case_id').unsigned().references('id').inTable('found_cases').onDelete('SET NULL');
    table.integer('created_by').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.timestamp('resolved_at').nullable();
    table.timestamp('notified_at').nullable();
    table.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at').notNullable().defaultTo(knex.fn.now());
    table.index(['status']);
    table.index(['district', 'sector']);
    table.index(['item_type']);
    table.index(['document_number']);
  });

  await knex.schema.alterTable('found_cases', (table) => {
    table.integer('matched_lost_case_id').unsigned().nullable().references('id').inTable('lost_cases').onDelete('SET NULL');
    table.index(['matched_lost_case_id']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.alterTable('found_cases', (table) => {
    table.dropIndex(['matched_lost_case_id']);
    table.dropColumn('matched_lost_case_id');
  });

  await knex.schema.dropTableIfExists('lost_cases');
};
