require('dotenv').config({ quiet: true });
const knex = require('knex');
const knexConfig = require('../knexfile');

const dbType = process.env.DB_TYPE || 'sqlite';
const config = knexConfig[dbType] || knexConfig.sqlite;

const db = knex(config);

module.exports = db;
