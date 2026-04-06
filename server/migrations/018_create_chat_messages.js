exports.up = function (knex) {
  return knex.schema.createTable('chat_messages', (table) => {
    table.increments('id').primary();
    table.integer('case_id').notNullable().references('id').inTable('found_cases').onDelete('CASCADE');
    table.integer('sender_client_id').nullable().references('id').inTable('client_users').onDelete('SET NULL');
    table.integer('sender_staff_id').nullable().references('id').inTable('users').onDelete('SET NULL');
    table.string('sender_type').notNullable(); // 'CLIENT' | 'STAFF' | 'ADMIN'
    table.text('message_text').nullable();
    table.string('image_path').nullable();
    table.float('location_lat').nullable();
    table.float('location_lng').nullable();
    table.string('location_label').nullable();
    table.datetime('created_at').notNullable().defaultTo(knex.fn.now());
  });
};

exports.down = function (knex) {
  return knex.schema.dropTableIfExists('chat_messages');
};
