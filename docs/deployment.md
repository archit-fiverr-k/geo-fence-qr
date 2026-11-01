# Deployment & Infrastructure Guide

## 1. Vercel Backend Deployment (Next.js)

1. **Connect Repository**: In the Vercel Dashboard, import the Git repository.
2. **Set Root Directory**: Point Root Directory to `apps/web`.
3. **Environment Variables**:
   - `DATABASE_URL`: Managed connection string from Neon PostgreSQL (with connection pooling enabled via PgBouncer / port 6543 or `-pooler` URL).
   - `DIRECT_URL`: Direct PostgreSQL connection string (port 5432) for running migrations.
   - `FIREBASE_PROJECT_ID`: Your Firebase project ID.
   - `FIREBASE_CLIENT_EMAIL`: Service account email.
   - `FIREBASE_PRIVATE_KEY`: Service account private key (with escaped `\n`).
   - `NEXT_PUBLIC_API_URL`: `https://your-domain.vercel.app/api/v1`
4. **Build Settings**:
   - Build Command: `npx prisma generate --schema=../../prisma/schema.prisma && next build`
   - Output Directory: `.next`

---

## 2. Neon PostgreSQL Database Setup

1. Provision a Neon Serverless PostgreSQL instance directly via the Vercel Marketplace or at [neon.tech](https://neon.tech).
2. Obtain both the Pooled connection URL (for Next.js Route Handlers) and the Direct connection URL (for Prisma CLI migrations).
3. Run migrations:
   ```bash
   npx prisma migrate deploy --schema=prisma/schema.prisma
   ```
4. Seed the database with initial university, departments, roles, and course data:
   ```bash
   npm run prisma:seed --workspace=apps/web
   ```

---

## 3. Flutter Mobile App Configuration

### Android Configuration
- Ensure Camera permission is present in `android/app/src/main/AndroidManifest.xml`:
  ```xml
  <uses-permission android:name="android.permission.CAMERA" />
  <uses-feature android:name="android.hardware.camera" android:required="false" />
  ```
- Build APK / App Bundle:
  ```bash
  cd apps/mobile
  flutter build apk --release
  ```

### iOS Configuration
- In `ios/Runner/Info.plist`:
  ```xml
  <key>NSCameraUsageDescription</key>
  <string>Camera access is required to scan attendance QR codes in the classroom.</string>
  ```
