# Keycloak on Kubernetes - Complete Deployment Solution

A fully automated Keycloak deployment using Infrastructure as Code (Pulumi + Go).

## Quick Summary

- **What:** Keycloak 24.0.1 with PostgreSQL on Kubernetes
- **How:** Automated one-command setup: `bash scripts/setup.sh`
- **Time:** 5-10 minutes to full deployment
- **Access:** http://localhost:8080
- **Credentials:** admin / admin123!@#

---

## Overview

This project automates the complete deployment of a highly available Keycloak instance on a local Kubernetes cluster. It includes:

✅ **Automated Kubernetes Cluster Setup** (using Kind)
✅ **Keycloak 24.0.1** with PostgreSQL backend
✅ **HTTPS/TLS Support** (self-signed certificates)
✅ **Infrastructure as Code** (Pulumi + Go)
✅ **Security Hardening** (Network policies, RBAC, pod security contexts)
✅ **High Availability** (Multi-replica deployment with PDB & HPA)
✅ **Ingress Controller** (NGINX with TLS termination)
✅ **Admin Account Pre-configured**
✅ **Comprehensive Monitoring** (Health checks, metrics enabled)
✅ **Production-Ready** (Resource limits, affinity, graceful shutdown)

---

## Architecture

### Components

```
┌─────────────────────────────────────────────────────────────────┐
│                    Local Kubernetes Cluster (Kind)               │
├─────────────────────────────────────────────────────────────────┤
│                                                                   │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │                    keycloak namespace                     │   │
│  ├──────────────────────────────────────────────────────────┤   │
│  │                                                            │   │
│  │  ┌─────────────────────┐      ┌──────────────────────┐  │   │
│  │  │ NGINX Ingress       │      │ Keycloak Deployment  │  │   │
│  │  │ (TLS Termination)   │◄────►│ (2 Replicas)         │  │   │
│  │  └─────────────────────┘      │ - Admin Console      │  │   │
│  │                                │ - REST API           │  │   │
│  │                                │ - Health Checks      │  │   │
│  │                                │ - Metrics            │  │   │
│  │                                └──────────────────────┘  │   │
│  │                                      │                   │   │
│  │                                      ▼                   │   │
│  │  ┌──────────────────────────────────────────────────┐  │   │
│  │  │ PostgreSQL Database (1 Replica)                  │  │   │
│  │  │ - Database: keycloak                             │  │   │
│  │  │ - User: keycloak                                 │  │   │
│  │  │ - Persistent Volume: 10Gi                        │  │   │
│  │  └──────────────────────────────────────────────────┘  │   │
│  │                                                            │   │
│  │  Network Policies: Ingress/Egress rules enforced         │   │
│  │  Pod Security: Non-root user, read-only FS              │   │
│  │  Auto-scaling: HPA 2-5 replicas (CPU/Memory)            │   │
│  │                                                            │   │
│  └──────────────────────────────────────────────────────────┘   │
│                                                                   │
└─────────────────────────────────────────────────────────────────┘
```

### Network Flow

```
User Browser
    │
    ▼
127.0.0.1:8080/8443 (Port Forward)
    │
    ▼
NGINX Ingress Controller (TLS Termination)
    │
    ▼
Keycloak Service (LoadBalancer)
    │
    ▼
Keycloak Pods (2 Replicas)
    │
    ▼
PostgreSQL Service
    │
    ▼
PostgreSQL Pod
```

---

## Prerequisites

### Required

- **Docker** (for running Kind cluster)
- **kubectl** (Kubernetes CLI)

### Optional (auto-installed if missing)

- **kind** (local Kubernetes cluster)
- **Go 1.21+** (only for Pulumi method)
- **Pulumi** (only for Pulumi method)

---

## Quick Start

```bash
git clone https://github.com/Abdalla-Alzahabi/keycloak-k8s-deployment.git
cd keycloak-k8s-deployment
bash scripts/setup.sh
```

**That's it!** The script handles:
- Prerequisite checks
- Kubernetes cluster creation
- NGINX Ingress setup
- Keycloak & PostgreSQL deployment
- Port forwarding configuration
- Access credential display

**Deployment time:** 5-10 minutes

---

## Configuration

All configuration is in `Pulumi.yaml` and manifest files (`k8s-manifests/`).

**Default values:**
- Keycloak version: 24.0.1
- Replicas: 2 (scales to 5)
- Admin user: admin
- Admin password: admin123!@#
- Database: PostgreSQL 15
- Storage: 10Gi PVC

---

## Security Features

✅ **TLS/HTTPS encryption** (self-signed for local development)
✅ **Network policies** (ingress/egress rules)
✅ **Pod security contexts** (non-root user, read-only filesystem)
✅ **Resource limits** (CPU/memory controls)
✅ **Health checks** (liveness & readiness probes)
✅ **Auto-scaling** (2-5 replicas based on load)
✅ **Pod disruption budget** (minimum 1 replica always available)

---

## Access Instructions

### Default Credentials

| Component | URL | Username | Password |
|-----------|-----|----------|----------|
| **Keycloak UI** | `http://localhost:8080` | admin | admin123!@# |
| **Admin Console** | `http://localhost:8080/admin` | admin | admin123!@# |
| **Health Check** | `http://localhost:8080/health/ready` | N/A | N/A |
| **Metrics** | `http://localhost:8080/metrics` | N/A | N/A |

### PostgreSQL Access

```bash
# Port forward PostgreSQL (optional)
kubectl port-forward -n keycloak svc/postgresql 5432:5432 &

# Connect with psql
psql -h localhost -U keycloak -d keycloak -W
# Password: postgres123!@#

# Or use pgAdmin in Docker
docker run -p 5050:80 -e PGADMIN_DEFAULT_EMAIL=admin@keycloak.local \
  -e PGADMIN_DEFAULT_PASSWORD=admin dpage/pgadmin4
```

### Verify Deployment

```bash
# Run verification script
bash scripts/verify.sh

# View pod status
kubectl get pods -n keycloak

# View service status
kubectl get svc -n keycloak

# View Keycloak logs
kubectl logs -n keycloak -l app=keycloak -f

# View PostgreSQL logs
kubectl logs -n keycloak -l app=postgresql -f

# Check resource usage
kubectl top pods -n keycloak
```

### Configure Hosts File (Optional)

For proper hostname resolution:

```bash
# Add to /etc/hosts
sudo echo "127.0.0.1 keycloak.local" >> /etc/hosts

# Verify
ping keycloak.local
```

---

## Troubleshooting

### Keycloak pods not starting

```bash
kubectl describe pod -n keycloak -l app=keycloak
kubectl logs -n keycloak -l app=keycloak
```

Common causes: PostgreSQL not ready (wait 30-60s), insufficient Docker resources, image pull issues.

### Database connection errors

```bash
kubectl exec -it -n keycloak <pod-name> -- nc -zv postgresql.keycloak.svc.cluster.local 5432
kubectl logs -n keycloak -l app=postgresql
```

### Cannot access from browser

```bash
ps aux | grep "kubectl port-forward"
pkill -f "kubectl port-forward"
kubectl port-forward -n keycloak svc/keycloak 8080:80 &
```

### General debugging

```bash
kubectl get all -n keycloak                    # View all resources
kubectl describe deployment keycloak -n keycloak  # Details
kubectl logs -n keycloak -l app=keycloak -f   # Live logs
kubectl top pods -n keycloak                  # Resource usage
```

---

## Cleanup

```bash
# Full cleanup - removes everything
bash scripts/cleanup.sh

# Or manually:
pkill -f "kubectl port-forward"           # Stop port forwarding
kubectl delete namespace keycloak         # Delete Keycloak
kind delete cluster --name keycloak-local # Delete cluster
```

---

## Project Structure

```
keycloak-k8s-deployment/
│
├── README.md                          # This file
│
├── pulumi/                           # Pulumi IaC (Go)
│   ├── Pulumi.yaml                  # Stack configuration
│   ├── Pulumi.dev.yaml              # Development stack values
│   ├── go.mod                       # Go module definition
│   ├── go.sum                       # Go dependencies hash
│   └── main.go                      # Pulumi program (Go)
│
├── k8s-manifests/                    # Kubernetes manifests
│   ├── 01-namespace.yaml            # Keycloak namespace
│   ├── 02-postgresql.yaml           # PostgreSQL deployment
│   ├── 03-keycloak-config.yaml      # ConfigMap & Secrets
│   ├── 04-keycloak-tls.yaml         # TLS certificate
│   ├── 05-keycloak-deployment.yaml  # Keycloak deployment
│   ├── 06-network-policies.yaml     # Network policies
│   ├── 07-ingress.yaml              # NGINX Ingress
│   └── 08-hpa-pdb.yaml              # HPA & PDB
│
└── scripts/                           # Deployment scripts
    ├── setup.sh                      # Automated setup (recommended)
    ├── cleanup.sh                    # Full cleanup
    ├── kind-config.yaml              # Kind cluster config
    ├── create-kind-config.sh         # Generate Kind config
    ├── generate-tls.sh               # Generate TLS cert
    ├── deploy-pulumi.sh              # Pulumi deployment
    └── verify.sh                     # Verify deployment


---


- **Total Development Time:** ~4 hours
