# PR Tracker — Architecture

## Overview

PR Tracker is a full-stack GitHub pull request management platform built with a microservices architecture. It tracks PRs across multiple repositories, provides AI-powered analysis, and exposes an observability stack for operational visibility.

---

## System Architecture (High Availability — Multi-AZ)

```text
USER ─ HTTP ──► AWS Application Load Balancer (2 AZs, health check: /api/health)
                      │
        ┌─────────────┴─────────────┐
   EC2 App Node (AZ-1)         EC2 App Node (AZ-2)    [Auto Scaling Group: min 2, max 4]
   ├── Nginx (:80)             ├── Nginx (:80)
   ├── React dist/             ├── React dist/
   ├── Gateway (:5003) ────────┴──► ElastiCache Redis (:6379)  [shared rate-limit store]
   ├── Auth (:5005)            ├── Auth (:5005)
   ├── Main (:5002)            ├── Main (:5002)
   ├── AI Agent (:5001)        ├── AI Agent (:5001)
   └── MongoDB Svc (:5004)     └── MongoDB Svc (:5004)
                                      │
                               MongoDB Atlas (MONGO_URI)

   Dedicated Monitor EC2 (separate instance)
   ├── Nagios4 (:8080/nagios4) ──► checks ALB + NRPE (:5666) on all live ASG nodes
   └── Singleton Poller        ──► hourly sync via ALB (/api/repos/all → /api/prs/sync)
```

---

## Services (Native Systemd + Host Nginx)

| Service / Unit | Port | Entrypoint | Purpose |
|---|---|---|---|
| `nginx` | 80 | `/etc/nginx/nginx.conf` | Reverse proxy + serves `pr-tracker-client/dist` |
| `pr-tracker-gateway` | 5003 | `pr-tracker-service-router/src/index.js` | API Gateway — auth, rate-limit, routing |
| `pr-tracker-auth` | 5005 | `pr-tracker-backend/server.js` | GitHub OAuth, JWT issuance |
| `pr-tracker-main` | 5002 | `pr-tracker-main-backend/src/index.js` | Core — repos, PRs, webhooks |
| `pr-tracker-ai` | 5001 | `pr-tracker-ai-agent/index.js` | LLM-powered PR analysis (Mistral) |
| `pr-tracker-mongodb` | 5004 | `pr-tracker-mongodb/src/index.js` | Data access layer |
| `pr-tracker-poller` | — | `pr-tracker-poller/src/index.js` | Background worker — hourly repo sync |

---

## Key Architectural Decisions

| # | Decision | ADR |
|---|---|---|
| 1 | Polling moved server-side | [ADR 001](ADR/001-server-side-polling.md) |

---

## Data Flow

### PR Sync (server-side)
1. Kubernetes CronJob fires `pr-poller` every hour.
2. Poller calls `GET /api/repos/all` on `main-backend`.
3. For each repo, poller calls `POST /api/prs/sync`.
4. `main-backend` fetches PRs from GitHub API and upserts into MongoDB.

### PR View (user request)
1. User opens React app → fetches `GET /api/repos` via `api-gateway`.
2. Gateway validates JWT cookie → forwards to `main-backend`.
3. `main-backend` reads from MongoDB → returns PR list.
4. User clicks "Analyze" → gateway applies AI rate limit → forwards to `ai-agent`.

---

## Infrastructure, Configuration & Observability

| Tool | Purpose | Entrypoint / URL |
|---|---|---|
| Terraform | Multi-AZ VPC, ALB, ASG (`min 2`), ElastiCache Redis, and dedicated Monitor EC2 | `terraform/main.tf` |
| Ansible | Self-bootstraps new ASG EC2s (`ansible-pull`), bootstraps Monitor/Poller EC2, and runs rolling zero-downtime deploys (`serial: 1`) | `ansible/playbooks/bootstrap_asg_node.yml`, `ansible/playbooks/bootstrap_monitor.yml`, `ansible/playbooks/deploy.yml` |
| Nagios4 + NRPE | Dedicated Monitor EC2 watching ALB endpoints, Monitor host, and all ASG app nodes over VPC port `5666` | `http://<MONITOR_EIP>:8080/nagios4` (`nagios/objects/pr-tracker.cfg.j2`) |

### Key monitored endpoints & metrics
- ALB: `http://<ALB_DNS>/` and `http://<ALB_DNS>/api/health`
- Per-node NRPE: `check_load`, `check_disk_root`, `check_app_services`, `check_github_rate_limit`, `check_ai_error_rate`
- Monitor NRPE: `check_monitor_services` (`pr-tracker-poller`, `nagios4`, `apache2`)

---

## Provisioning & Management

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Store runtime secrets in AWS SSM Parameter Store under /pr-tracker/prod/*

make tf-init           # Initialize Terraform providers
make tf-apply          # Provision Multi-AZ ALB, ASG, Redis & Monitor EC2
make bootstrap-monitor # Set up Nagios4 + Singleton Poller on Monitor EC2
make deploy            # Zero-downtime rolling deploy across ASG + Monitor EC2
```

---

## CI/CD

Two GitHub Actions workflows:
- **`ci-cd.yml`** — Lint + test + Vite build check on PRs; zero-downtime rolling deploy across ASG + Monitor EC2 via **Ansible** (`aws_ec2.yml`) on `main`.
- **`dependency-audit.yml`** — Weekly npm audit auto-PRs.
