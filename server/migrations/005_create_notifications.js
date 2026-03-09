exports.up = async function up(knex) {
  await knex.schema.createTable('notifications', (table) => {
    table.increments('id').primary();
    table.integer('case_id').unsigned().notNullable().references('id').inTable('found_cases').onDelete('CASCADE');
    table.string('channel', 20).notNullable();
    table.string('recipient', 255).notNullable();
    table.text('message').notNullable();
    table.string('twilio_sid', 120).nullable();
    table.string('status', 20).notNullable().defaultTo('SENT');
    table.timestamp('sent_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at').notNullable().defaultTo(knex.fn.now());
    table.index(['case_id', 'channel']);
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('notifications');
};
