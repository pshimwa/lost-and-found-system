exports.up = async function up(knex) {
  const hasIsSuspended = await knex.schema.hasColumn('client_users', 'is_suspended');
  const hasSuspendedAt = await knex.schema.hasColumn('client_users', 'suspended_at');
  const hasSuspendedBy = await knex.schema.hasColumn('client_users', 'suspended_by');
  const hasSuspendedReason = await knex.schema.hasColumn('client_users', 'suspended_reason');

  await knex.schema.alterTable('client_users', (table) => {
    if (!hasIsSuspended) {
      table.boolean('is_suspended').notNullable().defaultTo(false);
    }
    if (!hasSuspendedAt) {
      table.timestamp('suspended_at').nullable();
    }
    if (!hasSuspendedBy) {
      table
        .integer('suspended_by')
        .unsigned()
        .nullable()
        .references('id')
        .inTable('users')
        .onDelete('SET NULL');
    }
    if (!hasSuspendedReason) {
      table.string('suspended_reason', 255).nullable();
    }
  });
};

exports.down = async function down(knex) {
  const hasIsSuspended = await knex.schema.hasColumn('client_users', 'is_suspended');
  const hasSuspendedAt = await knex.schema.hasColumn('client_users', 'suspended_at');
  const hasSuspendedBy = await knex.schema.hasColumn('client_users', 'suspended_by');
  const hasSuspendedReason = await knex.schema.hasColumn('client_users', 'suspended_reason');

  await knex.schema.alterTable('client_users', (table) => {
    if (hasSuspendedReason) {
      table.dropColumn('suspended_reason');
    }
    if (hasSuspendedBy) {
      table.dropColumn('suspended_by');
    }
    if (hasSuspendedAt) {
      table.dropColumn('suspended_at');
    }
    if (hasIsSuspended) {
      table.dropColumn('is_suspended');
    }
  });
};
