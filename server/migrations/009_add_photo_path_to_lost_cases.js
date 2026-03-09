exports.up = async function up(knex) {
  const hasTable = await knex.schema.hasTable('lost_cases');
  if (!hasTable) {
    return;
  }

  const hasColumn = await knex.schema.hasColumn('lost_cases', 'photo_path');
  if (!hasColumn) {
    await knex.schema.alterTable('lost_cases', (table) => {
      table.string('photo_path', 500).nullable();
    });
  }
};

exports.down = async function down(knex) {
  const hasTable = await knex.schema.hasTable('lost_cases');
  if (!hasTable) {
    return;
  }

  const hasColumn = await knex.schema.hasColumn('lost_cases', 'photo_path');
  if (hasColumn) {
    await knex.schema.alterTable('lost_cases', (table) => {
      table.dropColumn('photo_path');
    });
  }
};
