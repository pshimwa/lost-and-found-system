exports.up = async function up(knex) {
  const hasClaimerClientId = await knex.schema.hasColumn('claims', 'claimer_client_id');
  const hasReviewedByClientId = await knex.schema.hasColumn('claims', 'reviewed_by_client_id');
  const hasReviewedAt = await knex.schema.hasColumn('claims', 'reviewed_at');

  await knex.schema.alterTable('claims', (table) => {
    if (!hasClaimerClientId) {
      table
        .integer('claimer_client_id')
        .unsigned()
        .nullable()
        .references('id')
        .inTable('client_users')
        .onDelete('SET NULL');
      table.index(['case_id', 'claimer_client_id'], 'claims_case_claimer_client_idx');
    }

    if (!hasReviewedByClientId) {
      table
        .integer('reviewed_by_client_id')
        .unsigned()
        .nullable()
        .references('id')
        .inTable('client_users')
        .onDelete('SET NULL');
    }

    if (!hasReviewedAt) {
      table.timestamp('reviewed_at').nullable();
    }
  });
};

exports.down = async function down(knex) {
  const hasClaimerClientId = await knex.schema.hasColumn('claims', 'claimer_client_id');
  const hasReviewedByClientId = await knex.schema.hasColumn('claims', 'reviewed_by_client_id');
  const hasReviewedAt = await knex.schema.hasColumn('claims', 'reviewed_at');

  await knex.schema.alterTable('claims', (table) => {
    if (hasReviewedAt) {
      table.dropColumn('reviewed_at');
    }

    if (hasReviewedByClientId) {
      table.dropColumn('reviewed_by_client_id');
    }

    if (hasClaimerClientId) {
      table.dropIndex(['case_id', 'claimer_client_id'], 'claims_case_claimer_client_idx');
      table.dropColumn('claimer_client_id');
    }
  });
};
