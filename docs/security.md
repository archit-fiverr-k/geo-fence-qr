# Security and privacy

Every decision is made on the server. The app and website only show the result.

## Possible misuse and how it is handled

| Possible misuse | Protection |
|---|---|
| Sending a photo of the code | A code works once and expires, by default after 20 seconds |
| Two students using one code together | One database update can succeed; the other student needs the next code |
| Marking a friend from the same phone | A unique rule allows one student per phone in each class |
| Scanning from elsewhere | For classes started on a phone, distance from the professor is checked and reported mock locations are refused |
| Guessing a code | Codes are made with a secret key (HMAC-SHA-256); the database stores only their hash |
| Fake registrations | The HOD must approve each student |
| Guessing passwords | An account locks for 15 minutes after 5 wrong attempts, and requests are limited |
| Sharing one login | A new sign-in on the app ends the earlier app session |
| An HOD opening another department | The department comes from the signed-in account, never from the request |
| Another website acting for a signed-in user | The cookie is same-site, and changes need an extra header |
| Marking attendance from a browser | The scan route accepts only app sessions |

## Sign-in

- Passwords are stored as bcrypt hashes. New ones need at least 8 characters.
- **App:** a signed token, kept in the phone's secure storage and sent as a bearer token. It lasts 7 days by default.
- **Website:** the token is in a cookie that page scripts cannot read (`HttpOnly`, `SameSite=Strict`, and `Secure` in production). It lasts 12 hours. Changes also need the header `x-attendence-portal: 1`.
- An app token does not work on the website, or the other way round.
- The account is checked in the database on every request, so turning it off or signing out takes effect at once.
- Passwords set by the HOD are temporary. They must be replaced on the website before anything else works.
- A pending or rejected student sees the status of their request only after entering the right password.

## Location check

- The allowed distance is 100 m by default, plus the student's GPS error up to 50 m.
- A position with an error above 100 m is refused by default.
- The kind of session decides whether a class has this check. The app cannot ask to skip it.

## Request limits

| Request | Limit |
|---|---|
| Sign-in, per name and network | 10 in 15 minutes |
| Sign-in, per network | 600 in 15 minutes |
| Scans, per student | 120 a minute |
| Password changes, per user | 10 in 15 minutes |
| Registrations, per network | 400 an hour |
| Other signed-in requests, per user | 240 a minute on most routes |

Network limits are high because a whole class often shares one campus address. The counts are kept per server instance, so the account lockout is the main protection against password guessing.

## Privacy

- Location is read while attendance is being started or marked, not in the background at other times.
- For a class with a location check, the database keeps the position used to mark the student, its accuracy and the distance.
- The phone's identifier is stored only as a keyed hash.
- Each scan log also keeps the network (IP) address.
- HOD actions are recorded with the person, time, network address and browser.
- API responses are marked `no-store`, so they are not cached.

## Remaining risks

- Classes started on a laptop have no location check. A student outside the room could scan a code shared by video call. Reports label these classes "No location check".
- The server relies on the phone to report mock locations, so a modified phone or app could hide them.
- GPS cannot separate neighbouring rooms.
- A student could hand their phone and password to someone in the class.

## Secrets

Keep `DATABASE_URL`, `DIRECT_URL`, `JWT_SECRET` and `QR_TOKEN_SECRET` in `backend/.env` locally and in the Vercel project settings when deployed. Never commit them. Changing `JWT_SECRET` signs everyone out. It also changes the phone hashes and current codes unless `QR_TOKEN_SECRET` is set, so change it when no attendance is open.
