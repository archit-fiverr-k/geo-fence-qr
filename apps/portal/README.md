# Attendence website

Sign-in for professors and heads of department (HOD), and student registration. React + Vite + Astryx.
It uses the API in `backend/`; `vercel.json` forwards `/api` to it, so sign-in cookies stay on one site.

## Run locally

1. In `backend/`: point `DATABASE_URL` and `DIRECT_URL` at a local database, then `npm run db:migrate` and `npm run dev`.
2. Here: `npm install`, then `npm run dev` and open http://localhost:5173. Set `API_ORIGIN` if the backend isn't on port 5000.

## Make someone HOD

In `backend/`: `npm run make-hod -- EMP001` (add `--remove` to undo). Students can register only for departments with an HOD.

## API tests

In `backend/`, against an empty local database whose name ends in `_test`, loaded with the production table structure:
`TEST_DATABASE_URL=postgres://postgres@127.0.0.1:5432/attendance_test npm test`. They erase that database's data.
