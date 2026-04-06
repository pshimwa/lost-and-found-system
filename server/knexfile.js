require('dotenv').config({ quiet: true });

const dbType = process.env.DB_TYPE || 'sqlite';

const base = {
  migrations: {
    directory: './migrations'
  },
  seeds: {
    directory: './seeds'
  },
  pool: {
    min: 1,
    max: 10
  }
};

const sqliteConfig = {
  ...base,
  client: 'sqlite3',
  connection: {
    filename: process.env.SQLITE_PATH || './data/lostfound.db'
  },
  useNullAsDefault: true
};

const mysqlConfig = {
  ...base,
  client: 'mysql2',
  connection: {
    host: process.env.DB_HOST || 'localhost',
    port: Number(process.env.DB_PORT || 3306),
    database: process.env.DB_NAME || 'lostfound',
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASSWORD || ''
  }
};

const selected = dbType === 'mysql' ? mysqlConfig : sqliteConfig;

module.exports = {
  sqlite: sqliteConfig,
  mysql: mysqlConfig,
  development: selected,
  production: selected
};
