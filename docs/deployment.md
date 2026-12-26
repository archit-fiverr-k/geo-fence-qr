# Setup and deployment

| Part | Hosted on | Address |
|---|---|---|
| Backend | Vercel project `backend` | https://backend-eta-black-10.vercel.app/api |
| Website | Vercel project `attendence-portal` | https://attendence-portal-tan.vercel.app |
| Database | Neon PostgreSQL | Private |
| App | APK file, installed directly | Not on Google Play |

## 1. Database

The repository has no script for the base tables, so copy the structure, without any data, from an existing database:

```bash
pg_dump --schema-only --no-owner --no-privileges "<existing database, direct address>" > schema.sql
createdb attendance_dev
psql -d attendance_dev -f schema.sql
```

Use `pg_dump` from the same or a newer PostgreSQL version than the source.

When the source is Neon, `psql` prints `unrecognized parameter "pg_attver"` and `schema "public" already exists`. Both are harmless: the tables are still created.

Then add the latest changes from `backend/`, with `DIRECT_URL` pointing at the new database:

```bash
npm run db:migrate
```

A new database is empty. Before anyone can register, it needs at least one row in `universities`, `departments` and `courses`, and a professor with an account.

Do not run `backend/src/db/initDb.ts`. It belongs to an older design.

## 2. Backend

Settings, in `backend/.env` locally and in the Vercel project when deployed:

| Name | Needed | Default | Purpose |
|---|---|---|---|
| `DATABASE_URL` | Yes | | Pooled database address used by the API |
| `DIRECT_URL` | For migrations | `DATABASE_URL` | Direct database address |
| `JWT_SECRET` | Yes | | Signs sessions; at least 32 characters |
| `JWT_EXPIRES_IN` | No | `7d` | How long an app sign-in lasts |
| `QR_TOKEN_SECRET` | No | Made from `JWT_SECRET` | Separate secret for codes; at least 32 characters |
| `QR_EXPIRATION_SECONDS` | No | `20` | How long an unscanned code lasts |
| `GEOFENCE_REQUIRED` | No | `true` | Require a location for classes started on a phone |
| `GEOFENCE_RADIUS_M` | No | `100` | Allowed distance in metres |
| `MAX_LOCATION_ACCURACY_M` | No | `100` | Largest GPS error accepted, in metres |
| `MAX_FAILED_LOGINS` | No | `5` | Wrong passwords before an account locks |
| `LOCKOUT_MINUTES` | No | `15` | How long it stays locked |
| `APP_TIMEZONE` | No | `Asia/Kolkata` | Decides which classes are today |
| `CORS_ORIGINS` | No | None | Other websites allowed to call the API |
| `DB_POOL_MAX` | No | `3` on Vercel, `10` elsewhere | Database connections per server |
| `PORT` | No | `5000` | Local port |

Make a secret with:

```bash
node -e "console.log(require('crypto').randomBytes(48).toString('base64url'))"
```

To release a new version, update the database first, then deploy from `backend/`:

```bash
npm run typecheck
npm run db:migrate
npx vercel deploy --prod
```

`db:migrate` changes whichever database `DIRECT_URL` names, so check it before you run the command.

Then open `/api/health`. It should show `"status": "ok"`. If something is wrong, `npx vercel rollback` returns to the previous version. It does not undo database changes.

## 3. Website

`apps/portal/vercel.json` forwards `/api` to the backend, so the browser sees one site. If the backend's address changes, update it there.

```bash
cd apps/portal
npm install
npm run build
npx vercel deploy --prod
```

## 4. Android app

From the project folder:

```bash
flutter pub get
flutter build apk --release --dart-define=PORTAL_URL=https://attendence-portal-tan.vercel.app
```

The file is `build/app/outputs/flutter-apk/app-release.apk`.

| Setting | Purpose |
|---|---|
| `PORTAL_URL` | Website address for the registration link on the sign-in screen |
| `API_BASE_URL` | Your own backend, ending in `/api`. The live one is used if this is left out |

The app ID is `com.tiyasha.attendence`. Release builds are signed with the debug key, which works for direct installation. Google Play needs a private release key.

## 5. Running the backend tests

The tests erase the database they run on, so they accept only a local one whose name ends in `_test`. Give it the same structure as in step 1:

```bash
createdb attendance_test
psql -d attendance_test -f schema.sql
cd backend
TEST_DATABASE_URL=postgres://postgres@127.0.0.1:5432/attendance_test npm test
```

In PowerShell, set the variable first:

```powershell
$env:TEST_DATABASE_URL = 'postgres://postgres@127.0.0.1:5432/attendance_test'
npm test
```

## 6. Choosing an HOD

In `backend/`, with the professor's employee ID:

```bash
npm run make-hod -- EMP001
npm run make-hod -- EMP001 --remove
```

This also uses `DIRECT_URL`. The professor must have a department.

## Checks after a release

1. `/api/health` shows `ok`.
2. The website's sign-in page opens, and registration lists the department.
3. A professor can sign in and see their classes.
4. In a test class, one phone can scan the code and the count goes up.
