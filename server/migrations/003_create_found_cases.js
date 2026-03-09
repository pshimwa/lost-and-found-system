exports.up = async function up(knex) {
  await knex.schema.createTable('found_cases', (table) => {
    table.increments('id').primary();
    table.string('reference_code', 30).notNullable().unique();
    table.string('category', 40).notNullable();
    table.string('item_type', 100).notNullable();
    table.string('document_number', 100).nullable();
    table.string('title', 255).notNullable();
    table.text('description').nullable();
    table.string('district', 100).notNullable();
    table.string('sector', 100).notNullable();
    table.string('pickup_point_name', 255).notNullable();
    table.date('found_date').nullable();
    table.string('status', 40).notNullable().defaultTo('UNMATCHED');
    table.integer('matched_person_id').unsigned().references('id').inTable('people_registry').onDelete('SET NULL');
    table.string('photo_path', 500).nullable();
    table.integer('created_by').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.integer('resolved_by').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.timestamp('resolved_at').nullable();
    table.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at').notNullable().defaultTo(knex.fn.now());
    table.index(['status']);
    table.index(['district', 'sector']);
    table.index(['item_type']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('found_cases');
};
