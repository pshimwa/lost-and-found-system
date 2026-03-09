exports.seed = async function seed(knex) {
  await knex('people_registry').del();

  await knex('people_registry').insert([
    {
      document_number: '1199080012345678',
      document_type: 'NATIONAL_ID',
      full_name: 'Aline Uwase',
      phone: '+250788111222',
      email: 'aline.uwase@example.com',
      source: 'BULK_IMPORT'
    },
    {
      document_number: 'RW1234567',
      document_type: 'PASSPORT',
      full_name: 'Jean Ndayisaba',
      phone: '+250788333444',
      email: 'jean.ndayisaba@example.com',
      source: 'BULK_IMPORT'
    },
    {
      document_number: 'DL-250-7788',
      document_type: 'DRIVING_LICENCE',
      full_name: 'Clarisse Mukamana',
      phone: '+250788555666',
      email: 'clarisse.m@example.com',
      source: 'MANUAL',
      registered_by: 1
    }
  ]);
};
