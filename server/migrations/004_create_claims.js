exports.up = async function up(knex) {
  await knex.schema.createTable('claims', (table) => {
    table.increments('id').primary();
    table.integer('case_id').unsigned().notNullable().references('id').inTable('found_cases').onDelete('CASCADE');
    table.string('claimer_name', 255).notNullable();
    table.string('claimer_phone', 20).notNullable();
    table.text('proof_answers').nullable();
    table.boolean('otp_verified').notNullable().defaultTo(false);
    table.string('status', 30).notNullable().defaultTo('PENDING');
    table.integer('supervisor_approved_by').unsigned().references('id').inTable('users').onDelete('SET NULL');
    table.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at').notNullable().defaultTo(knex.fn.now());
    table.index(['case_id', 'status']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('claims');
};
