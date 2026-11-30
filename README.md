# Lager

Inventory management for every screen. Flutter app in `frontend/`, Fastify + Prisma API in `backend/`.

## Run it

```sh
docker compose up -d

cd backend
cp .env.example .env
npm install
npx prisma generate
npx prisma migrate deploy
npm run dev
```

```sh
cd frontend
flutter pub get
flutter run --dart-define=LAGER_API=http://localhost:8080
```

The server URL can also be changed on the sign-in screen and in Settings → Data & Export.

Set `REDIS_URL` in `backend/.env` to cache dashboard stats. Lager runs without it.

## API

All routes live under `/api/v1`. Everything except `/auth/*` needs `Authorization: Bearer <access token>`. Send `X-Workspace-Id` to pick a workspace; the first one is used otherwise.

| Method | Path | |
|---|---|---|
| POST | `/auth/signup` | Create account and first workspace |
| POST | `/auth/login` | Email and password sign-in |
| POST | `/auth/refresh` | Swap a refresh token for a new pair |
| GET | `/me` | Current user and workspaces |
| POST | `/me/sessions/revoke` | Sign out on every device |
| GET, POST | `/workspaces` | List or create workspaces |
| PATCH, DELETE | `/workspaces/:id` | Rename, recolor, change currency, delete |
| GET, POST | `/items` | Search (`q`, `filter`, `category`, `barcode`) or create |
| GET, PATCH, DELETE | `/items/:id` | Detail with stock history, edit, delete |
| GET | `/items/categories` | Distinct categories |
| GET | `/items/export` | CSV export |
| GET, POST | `/movements` | Restock, sale, damage, transfer, count |
| GET | `/alerts` | Items at or below their reorder point |
| POST | `/alerts/:id/dismiss` | Snooze until the next movement |
| GET | `/dashboard/stats` | SKUs, low stock, today's movements, value |
| GET, POST | `/locations` | Transfer destinations |
