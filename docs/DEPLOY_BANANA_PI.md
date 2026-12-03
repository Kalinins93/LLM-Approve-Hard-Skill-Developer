# Deploy backend on Banana Pi

## Option A: Docker (recommended)

### 1. On Banana Pi
Install Docker + Compose plugin (Debian/Armbian/Ubuntu):
```bash
curl -fsSL https://get.docker.com | sh
sudo usermod -aG docker $USER
# re-login, then:
docker --version
docker compose version
```

### 2. Copy project to Banana Pi
From your PC:
```bash
scp -r java-interview-prep <user>@<BANANA_PI_IP>:~/
```
Or clone on Banana Pi:
```bash
git clone https://github.com/Kalinins93/LLM-Approve-Hard-Skill-Developer.git
cd LLM-Approve-Hard-Skill-Developer
```

### 3. Configure env
Edit `docker-compose.yml` environment:
- `JWT_SECRET` — set a strong secret
- `CORS_ORIGIN` — your frontend URL/app origin, or `*` for MVP
- `LLM_API_KEY` — optional

### 4. Start
```bash
docker compose up -d --build
docker compose logs -f backend
```

Backend will be available at `http://<BANANA_PI_IP>:4000/api/health`.

## Option B: Node.js directly (no Docker)

```bash
# On Banana Pi (Node 20+ required)
sudo apt update
sudo apt install -y nodejs npm
node -v
cd java-interview-prep/backend
cp .env.example .env
# edit .env: PORT, JWT_SECRET, CORS_ORIGIN, DATABASE_URL
npm ci
npm run prisma:generate
npm run prisma:deploy
npm run build
npm run seed   # first time only
node dist/index.js
```

For auto-start, create a systemd service.

## Notes
- SQLite DB in Docker is stored in volume `backend_data`.
- For Android app, set `API_BASE_URL=http://<BANANA_PI_IP>:4000/api`.
- Open port 4000 on firewall if needed: `sudo ufw allow 4000/tcp`.
