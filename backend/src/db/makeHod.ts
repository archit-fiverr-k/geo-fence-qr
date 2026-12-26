/**
 * Makes a professor the head of their department, or removes the role:
 *   npm run make-hod -- EMP001
 *   npm run make-hod -- EMP001 --remove
 */
import dotenv from 'dotenv';
import { Client } from 'pg';

dotenv.config();

async function main() {
  const [employeeId, flag] = process.argv.slice(2);
  if (!employeeId) throw new Error('Give an employee ID, for example: npm run make-hod -- EMP001');
  const connectionString = process.env.DIRECT_URL || process.env.DATABASE_URL;
  if (!connectionString) throw new Error('Set DIRECT_URL or DATABASE_URL');
  const isLocal = /@(localhost|127\.0\.0\.1)[:/]/.test(connectionString);
  const client = new Client({ connectionString, ssl: isLocal ? false : { rejectUnauthorized: true } });
  await client.connect();
  try {
    const r = await client.query(
      `UPDATE professors p SET is_hod = $2, updated_at = now()
         FROM users u, departments d
        WHERE u.id = p.user_id AND d.id = p.department_id AND LOWER(p.employee_id) = LOWER($1)
        RETURNING u.full_name, d.name`,
      [employeeId, flag !== '--remove'],
    );
    if (!r.rows[0]) throw new Error(`No professor with a department has the employee ID ${employeeId}.`);
    console.log(`${r.rows[0].full_name} is ${flag === '--remove' ? 'no longer' : 'now'} head of ${r.rows[0].name}.`);
  } finally {
    await client.end();
  }
}

main().catch((err) => {
  console.error('Failed:', err.message);
  process.exit(1);
});
