Playnex Backend — Quick Start (VS Code)
A short setup guide for the Node.js + Express + PostgreSQL + Prisma backend used by the Playnex Flutter app.
1. Requirements
- Node.js and npm
- PostgreSQL running locally
- VS Code with the Playnex backend folder open
2. Install dependencies
Open Terminal → New Terminal in VS Code (PowerShell), then run from the folder containing package.json:
npm ci
3. Configure .env
Copy .env.example to .env if you don't already have one:
Copy-Item .env.example .env
Edit .env and set your own private values. At minimum, the server needs:
NODE_ENV=development
PORT=8080
DATABASE_URL="postgresql://USERNAME:PASSWORD@localhost:5432/playnex?schema=public"
JWT_SECRET="REPLACE_WITH_A_RANDOM_SECRET_AT_LEAST_32_CHARACTERS"
ENABLE_CRON=true
For real password-reset emails, configure SMTP_HOST=smtp.gmail.com, SMTP_PORT=465, SMTP_USER, SMTP_PASS (a Google App Password, not the Gmail login password), SMTP_FROM, and PASSWORD_RESET_URL.

For Khalti payment testing, configure KHALTI_MODE=sandbox, KHALTI_SECRET_KEY, and PUBLIC_BASE_URL as required by your local setup.

Important: The included .env.example in the uploaded project still has outdated eSewa settings. Use the current Gmail/Khalti variables above instead. Never commit or share .env.
4. Prepare the database (first setup only)
Create a PostgreSQL database called playnex (or update the name in DATABASE_URL). For a fresh development database:
npx prisma validate
npx prisma migrate deploy
npx prisma generate
If your database is already migrated, do not reset it. Running npx prisma generate is enough after updating the Prisma client. Back up an existing database before applying new migrations.

Optional: populate a new development database with test users, devices, and pricing (set SEED_OWNER_PASSWORD, SEED_STAFF_PASSWORD, and SEED_GAMER_PASSWORD in .env first; each must be at least 12 characters):
node seeds/seed.js
Do not seed a production database.
5. Start the backend
npm run dev
Expected terminal output includes:
PostgreSQL Connected Successfully
Playnex Server Running on Port 8080
For running without Nodemon:
npm start
6. Check that it works
Open this in your browser or Postman:

GET http://localhost:8080/api/health

Expected: HTTP 200 OK, with "database": "connected".
7. Connect Flutter
- Android emulator API base URL: http://10.0.2.2:8080
- On the same PC: http://localhost:8080
- Physical phone: Use a reachable backend host on the same network for development, or a deployed HTTPS API.
- Send protected requests with Authorization: Bearer <JWT_TOKEN>.
Flutter should use backend APIs such as POST /api/auth/login, POST /api/auth/forgot-password, and POST /api/auth/reset-password. A GET /reset-password webpage is not part of the uploaded API; the Flutter team must handle the password-reset screen/link (or you must separately build a web page).
Troubleshooting
- Database connection failed: Start PostgreSQL and check DATABASE_URL.
- JWT_SECRET error: Set a random secret of at least 32 characters.
- Cannot find module: Run npm ci again in the backend folder.
- Prisma Client error: Run npx prisma generate.
- Flutter emulator cannot connect: Use 10.0.2.2, not localhost, and keep npm run dev running.