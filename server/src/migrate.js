import { readFile } from 'node:fs/promises';
import { neon } from '@neondatabase/serverless';
if (!process.env.DATABASE_URL) throw new Error('Missing DATABASE_URL');
const sql = neon(process.env.DATABASE_URL);
const schema = await readFile(new URL('../schema.sql', import.meta.url), 'utf8');
for (const statement of schema.split(';').map(value => value.trim()).filter(Boolean)) await sql.query(statement);
console.log('Alpha vault schema is ready');
