const { Client } = require('pg');
require('dotenv').config();

async function main() {
  const c = new Client({
    connectionString: process.env.DIRECT_URL || process.env.DATABASE_URL,
    ssl: { rejectUnauthorized: false }
  });
  await c.connect();
  const cCols = await c.query("SELECT column_name, data_type, is_nullable FROM information_schema.columns WHERE table_name = 'courses' ORDER BY ordinal_position");
  console.log('Courses columns:', cCols.rows);
  const lCols = await c.query("SELECT column_name, data_type, is_nullable FROM information_schema.columns WHERE table_name = 'lectures' ORDER BY ordinal_position");
  console.log('Lectures columns:', lCols.rows);
  const caCols = await c.query("SELECT column_name, data_type, is_nullable FROM information_schema.columns WHERE table_name = 'course_assignments' ORDER BY ordinal_position");
  console.log('Course Assignments columns:', caCols.rows);
  const eCols = await c.query("SELECT column_name, data_type, is_nullable FROM information_schema.columns WHERE table_name = 'enrollments' ORDER BY ordinal_position");
  console.log('Enrollments columns:', eCols.rows);
  await c.end();
}

main().catch(console.error);
