const bcrypt = require('bcryptjs');

exports.seed = async function seed(knex) {
  await knex('users').del();

  const passwordHash = await bcrypt.hash('Passw0rd!', 12);

  await knex('users').insert([
    {
      full_name: 'System Admin',
      email: 'admin@lostfound.rw',
      password_hash: passwordHash,
      role: 'ADMIN',
      district: 'Kigali',
      is_active: true
    },
    {
      full_name: 'Claims Supervisor',
      email: 'supervisor@lostfound.rw',
      password_hash: passwordHash,
      role: 'SUPERVISOR',
      district: 'Gasabo',
      is_active: true
    },
    {
      full_name: 'Field Staff',
      email: 'staff@lostfound.rw',
      password_hash: passwordHash,
      role: 'STAFF',
      district: 'Gasabo',
      is_active: true
    }
  ]);
};
