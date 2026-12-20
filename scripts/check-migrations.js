// Refuses to start n8n on a database migrated by a newer n8n. n8n does not check it, runs
// anyway and may corrupt data: a downgrade is not supported.
const { Client } = require('pg');
const { postgresMigrations } = require('@n8n/db');

const env = process.env;
if (env.DB_TYPE !== 'postgresdb' || env.N8N_SKIP_MIGRATION_CHECK === 'true') process.exit(0);

const table = `"${env.DB_POSTGRESDB_SCHEMA || 'public'}"."${env.DB_TABLE_PREFIX || ''}migrations"`;
const client = new Client({
  host: env.DB_POSTGRESDB_HOST,
  port: Number(env.DB_POSTGRESDB_PORT || 5432),
  user: env.DB_POSTGRESDB_USER,
  password: env.DB_POSTGRESDB_PASSWORD,
  database: env.DB_POSTGRESDB_DATABASE,
  ssl: env.DB_POSTGRESDB_SSL_ENABLED === 'true'
    ? { rejectUnauthorized: env.DB_POSTGRESDB_SSL_REJECT_UNAUTHORIZED !== 'false' }
    : false,
});

(async () => {
  await client.connect();
  const { rows: [{ exists }] } = await client.query('SELECT to_regclass($1) IS NOT NULL AS exists', [table]);
  const applied = exists ? (await client.query(`SELECT name FROM ${table} ORDER BY timestamp`)).rows.map(row => row.name) : [];
  await client.end();

  const known = new Set(postgresMigrations.map(migration => migration.name));
  const unknown = applied.filter(name => !known.has(name));
  if (unknown.length) {
    const { version } = require('n8n/package.json');
    console.error(` !     The database has ${unknown.length} migrations unknown to n8n ${version} (latest: ${unknown.at(-1)}).`);
    console.error(' !     It was migrated by a newer n8n: set N8N_VERSION to that version or newer.');
    process.exit(1);
  }
})().catch(error => {
  console.error(` !     Unable to check the database migrations: ${error.message}`);
  process.exit(1);
});
