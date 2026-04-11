exports.up = async function up(knex) {
  await knex.schema.createTable('client_notifications', (table) => {
    table.increments('id').primary();
    table
      .integer('recipient_client_id')
      .unsigned()
      .notNullable()
      .references('id')
      .inTable('client_users')
      .onDelete('CASCADE');
    table
      .integer('sent_by_user_id')
      .unsigned()
      .nullable()
      .references('id')
      .inTable('users')
      .onDelete('SET NULL');
    table.string('title', 120).notNullable().defaultTo('Admin Notice');
    table.text('message').notNullable();
    table.boolean('sent_via_sms').notNullable().defaultTo(false);
    table.string('sms_sid', 80).nullable();
    table.string('sms_status', 20).nullable();
    table.boolean('is_read').notNullable().defaultTo(false);
    table.timestamp('read_at').nullable();
    table.timestamp('created_at').notNullable().defaultTo(knex.fn.now());
    table.timestamp('updated_at').notNullable().defaultTo(knex.fn.now());
    table.index(['recipient_client_id', 'created_at'], 'client_notifications_recipient_created_idx');
  });
};

exports.down = async function down(knex) {
  await knex.schema.dropTableIfExists('client_notifications');
};
