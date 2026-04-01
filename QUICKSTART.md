# Keycloak Kubernetes - Quick Reference Guide

## 🚀 Quick Start (5 minutes)

```bash
# 1. Clone the project
git clone https://github.com/Abdalla-Alzahabi/keycloak-k8s-deployment.git
cd keycloak-k8s-deployment

# 2. Run setup
bash scripts/setup.sh

# 3. Wait for deployment to complete (~2-3 minutes)

# 4. Access Keycloak
open http://localhost:8080
```

**Credentials:**
- Username: `admin`
- Password: `admin123!@#`


---

## Verification Checklist

- [ ] Docker is running
- [ ] kubectl is configured
- [ ] Kind cluster created: `kind get clusters`
- [ ] Keycloak pods running: `kubectl get pods -n keycloak`
- [ ] PostgreSQL is ready: `kubectl get pod -n keycloak -l app=postgresql`
- [ ] Can access UI: `http://localhost:8080`
- [ ] Admin login successful
- [ ] Database connected (check Keycloak logs)

---

