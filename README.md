# Cruise Infrastructure (Cruise-infra)

> **Centralized Infrastructure as Code (IaC), Container Orchestration, Reverse Proxy, High Availability (HA) & Observability for the Cruise Management System.**

---

## 🏗️ Architecture Overview

The infrastructure layer coordinates containerized services across both shipboard edge environments (local offline-first deployment) and cloud/VPS production deployment:

```
Cruise_Infra/
├── .github/workflows/
│   └── docker-publish.yml      # CI/CD: Build & push 6 Docker images (GHCR + optional Docker Hub)
├── compose/                    # Modular Docker Compose configurations
│   ├── Dockerfile.api          # Shared multi-stage Dockerfile for Cruise-api services
│   ├── Dockerfile.web          # Multi-stage Dockerfile for Cruise-web (Node 22 -> Nginx)
│   ├── docker-compose.base.yml # Core data store: PostgreSQL 18 & Redis 7
│   ├── docker-compose.app.yml  # Backend stack: 5 Spring Boot microservices (local build)
│   ├── docker-compose.web.yml  # Web & Reverse Proxy stack: Cruise-web + Nginx Proxy (local build)
│   └── docker-compose.prod.yml # Production stack pulling pre-built images from GHCR/Docker Hub
├── proxy/                      # Nginx Gateway & Reverse Proxy
│   ├── nginx.conf              # Global Nginx worker/gzip configuration
│   └── conf.d/default.conf     # Unified port 80 router for Web SPA & 5 API microservices (+ SSE)
├── db/                         # Database initialization, replication & backup
│   └── init/01-init-schemas.sql
├── .env.example                # Centralized environment variable template
├── Makefile                    # Linux/macOS command runner
├── manage.ps1                  # Windows PowerShell command runner
├── start-all.bat / stop-all.bat         # Windows 1-click full stack (DB + API + Web + Proxy)
└── start-backend.bat / stop-backend.bat # Windows 1-click backend-only launcher
```

---

## 🚀 Quickstart (1-Click Full Stack on Docker)

### Prerequisites
- [Docker Desktop](https://www.docker.com/products/docker-desktop) (Docker Engine 24+ & Docker Compose v2+)
- Git 2.40+

### 1. Initialize Configuration
```bash
# On Linux / macOS:
make init

# On Windows (PowerShell):
.\manage.ps1 init
```

### 2. Start Everything (DB + Redis + 5 API Microservices + Cruise-web + Nginx Proxy)
```bash
# Windows 1-click: double-click start-all.bat, OR:
.\manage.ps1 up-all

# Linux / macOS:
make up-all
```
Sau khi khởi động xong:
- **Unified App (Web + API via Nginx Proxy):** `http://localhost`
- **Web Direct Port:** `http://localhost:3000`
- **API Gateway Health:** `http://localhost/api/health`

### 3. Port Allocation Matrix

| Service | Container Name | Host Port | Internal Port | Status / Purpose |
|---|---|---|---|---|
| **Nginx Reverse Proxy** | `cruise-fleet-proxy` | `80, 3000` | `80` | Unified router (`/` -> Web, `/api/*` -> 5 microservices) |
| **PostgreSQL Primary** | `cruise-fleet-db-primary` | `127.0.0.1:5432` | `5432` | Core relational data store (`auth`, `itinerary`, `activity`, `pos`) |
| **Redis Cache** | `cruise-fleet-redis` | `127.0.0.1:6379` | `6379` | Distributed session & cache |
| **Cruise Gateway / API** | `cruise-fleet-gateway` | `8080` | `8080` | Spring Boot API Gateway (`/api/health`, `/api/info`, `/api/ping`) |
| **Cruise Auth Service** | `cruise-fleet-auth-service` | `8081` | `8081` | Authentication & RBAC Microservice |
| **Cruise Itinerary Service** | `cruise-fleet-itinerary-service` | `8082` | `8082` | Fleet, Ships & Itinerary Microservice |
| **Cruise Activity Service** | `cruise-fleet-activity-service` | `8083` | `8083` | Excursions, Activities, Boarding & SSE Microservice |
| **Cruise POS Service** | `cruise-fleet-pos-service` | `8084` | `8084` | Point of Sale & Folio Microservice |
| **Cruise Web** | `cruise-fleet-web` | `internal (via proxy)` | `80` | Passenger & Crew Web Portal (React 19 + Vite static SPA) |

---

## ☁️ Production Deployment (GHCR / Docker Hub + VPS)

### A. Automated Image Build & Push (GitHub Actions)
Workflow [docker-publish.yml](.github/workflows/docker-publish.yml) tự động build & push 6 Docker images (`cruise-gateway`, `cruise-auth-service`, `cruise-itinerary-service`, `cruise-activity-service`, `cruise-pos-service`, `cruise-web`) khi push lên `main` hoặc chạy thủ công (`workflow_dispatch`):
- **Mặc định đẩy lên GitHub Container Registry (`ghcr.io`):** dùng sẵn `GITHUB_TOKEN` (không cần cấu hình thêm).
- **Đẩy thêm lên Docker Hub (tùy chọn):** thêm `DOCKERHUB_USERNAME` và `DOCKERHUB_TOKEN` vào GitHub Repository Secrets.
- *(Nếu `Cruise-api` hoặc `Cruise-web` để chế độ Private repo, thêm `ORG_READ_TOKEN` có quyền đọc repo trong org).*

### B. Deploy lên Ubuntu VPS (chỉ cần thư mục `Cruise_Infra`, không cần source code Java/React)
Khuyến nghị VPS tối thiểu **4 GB RAM** (chạy 5 JVM microservices + Postgres + Redis + Web + Nginx):

```bash
# 1. Trên VPS, clone mỗi Cruise_Infra
git clone https://github.com/Cruise-JavaCLass/Cruise_Infra.git
cd Cruise_Infra

# 2. Tạo .env với mật khẩu/secret ngẫu nhiên
make init

# 3. Nếu dùng Docker Hub thay cho GHCR, chỉnh 2 dòng trong .env:
#    IMAGE_REGISTRY=docker.io
#    IMAGE_NAMESPACE=<your-dockerhub-username>
#    CORS_ALLOWED_ORIGINS=https://your-domain.com,http://<VPS_IP>

# 4. Pull pre-built images và khởi chạy full stack
make up-prod
make status-prod
```

*(Nếu dùng `ghcr.io` với private package, chạy `docker login ghcr.io` trước `make up-prod`.)*

---

## 🛠️ Common Operations

```bash
# Start full local stack (DB + Redis + 5 APIs + Web + Nginx Proxy)
make up-all          # or: .\manage.ps1 up-all (or double-click start-all.bat)

# Start backend-only stack (DB + Redis + 5 APIs)
make up-backend      # or: .\manage.ps1 up-backend (or double-click start-backend.bat)

# Production pull & start (on VPS/server)
make up-prod         # or: .\manage.ps1 up-prod

# Inspect status & logs
make status-all      # or: .\manage.ps1 status-all
make logs-all        # or: .\manage.ps1 logs-all

# Stop stack safely
make down-all        # or: .\manage.ps1 down-all (or double-click stop-all.bat)
```

---

## 🔐 Security & Compliance Note
- **Secrets Isolation**: Never commit `.env` or production credentials to source control.
- **Port Binding**: By default, database and cache ports bind to `127.0.0.1` (loopback) to prevent unauthorized network exposure.
- **PCI-DSS & Maritime Hardening**: Non-root execution (`appuser` in `Dockerfile.api`) and security response headers (`nosniff`, `SAMEORIGIN`) are applied in container configs.
