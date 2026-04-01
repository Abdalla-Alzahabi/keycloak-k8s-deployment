.PHONY: help setup cleanup verify logs deploy-kubectl deploy-pulumi install-deps generate-tls destroy

help:
	@echo "Keycloak Kubernetes Deployment - Available Commands"
	@echo ""
	@echo "Setup & Deployment:"
	@echo "  make setup              - Full automated setup (recommended)"
	@echo "  make deploy-kubectl     - Deploy using kubectl only"
	@echo "  make deploy-pulumi      - Deploy using Pulumi (Go)"
	@echo ""
	@echo "Verification & Monitoring:"
	@echo "  make verify             - Verify deployment status"
	@echo "  make logs               - View Keycloak logs"
	@echo "  make logs-db            - View PostgreSQL logs"
	@echo "  make port-forward       - Setup port forwarding"
	@echo "  make status             - Show cluster and deployment status"
	@echo ""
	@echo "Utilities:"
	@echo "  make install-deps       - Install required dependencies"
	@echo "  make generate-tls       - Generate self-signed TLS certificate"
	@echo "  make cleanup            - Delete all resources (interactive)"
	@echo "  make destroy-cluster    - Delete Kind cluster"
	@echo "  make shell-keycloak     - Open shell in Keycloak pod"
	@echo "  make shell-db           - Open shell in PostgreSQL pod"
	@echo ""
	@echo "Configuration:"
	@echo "  make config-show        - Show current configuration"
	@echo "  make resources          - Show resource usage"
	@echo ""

setup:
	@bash scripts/setup.sh

deploy-kubectl:
	@echo "Deploying with kubectl..."
	@kubectl apply -f k8s-manifests/01-namespace.yaml
	@kubectl apply -f k8s-manifests/02-postgresql.yaml
	@kubectl apply -f k8s-manifests/03-keycloak-config.yaml
	@kubectl apply -f k8s-manifests/05-keycloak-deployment.yaml
	@kubectl apply -f k8s-manifests/06-network-policies.yaml
	@kubectl apply -f k8s-manifests/07-ingress.yaml
	@kubectl apply -f k8s-manifests/08-hpa-pdb.yaml
	@echo "Deployment manifests applied!"
	@make verify

deploy-pulumi:
	@bash scripts/deploy-pulumi.sh

verify:
	@bash scripts/verify.sh

logs:
	@kubectl logs -n keycloak -l app=keycloak -f

logs-db:
	@kubectl logs -n keycloak -l app=postgresql -f

port-forward:
	@echo "Setting up port forwarding..."
	@pkill -f "kubectl port-forward" || true
	@nohup kubectl port-forward -n keycloak svc/keycloak 8080:80 > /tmp/keycloak-http.log 2>&1 &
	@nohup kubectl port-forward -n keycloak svc/keycloak 8443:443 > /tmp/keycloak-https.log 2>&1 &
	@sleep 2
	@echo "Port forwarding is active!"
	@echo "  HTTP:  http://localhost:8080"
	@echo "  HTTPS: https://localhost:8443"

status:
	@echo "=== Kind Clusters ==="
	@kind get clusters || echo "No clusters found"
	@echo ""
	@echo "=== Kubernetes Nodes ==="
	@kubectl get nodes || echo "No nodes found"
	@echo ""
	@echo "=== Keycloak Namespace ==="
	@kubectl get all -n keycloak || echo "Namespace not found"
	@echo ""
	@echo "=== Pod Status ==="
	@kubectl get pods -n keycloak || echo "No pods found"

install-deps:
	@echo "Installing dependencies..."
	@command -v docker >/dev/null 2>&1 || (echo "Installing Docker..." && brew install docker)
	@command -v kubectl >/dev/null 2>&1 || (echo "Installing kubectl..." && brew install kubectl)
	@command -v kind >/dev/null 2>&1 || (echo "Installing kind..." && go install sigs.k8s.io/kind@latest)
	@command -v pulumi >/dev/null 2>&1 || (echo "Installing Pulumi..." && brew install pulumi)
	@echo "Dependencies installed!"

generate-tls:
	@bash scripts/generate-tls.sh

cleanup:
	@bash scripts/cleanup.sh

destroy-cluster:
	@echo "Deleting Kind cluster..."
	@kind delete cluster --name keycloak-local
	@echo "Cluster deleted!"

config-show:
	@echo "=== Keycloak Configuration ==="
	@kubectl get configmap -n keycloak keycloak-config -o yaml
	@echo ""
	@echo "=== Keycloak Secrets (encrypted) ==="
	@echo "Secrets are encrypted in Kubernetes"

shell-keycloak:
	@POD=$$(kubectl get pod -n keycloak -l app=keycloak -o jsonpath='{.items[0].metadata.name}'); \
	echo "Opening shell in Keycloak pod: $$POD"; \
	kubectl exec -it -n keycloak $$POD -- /bin/bash

shell-db:
	@POD=$$(kubectl get pod -n keycloak -l app=postgresql -o jsonpath='{.items[0].metadata.name}'); \
	echo "Opening shell in PostgreSQL pod: $$POD"; \
	kubectl exec -it -n keycloak $$POD -- /bin/bash

resources:
	@echo "=== Pod Resource Usage ==="
	@kubectl top pods -n keycloak || echo "Metrics not available yet"
	@echo ""
	@echo "=== Node Resource Usage ==="
	@kubectl top nodes || echo "Metrics not available"

.PHONY: help setup cleanup verify logs deploy-kubectl deploy-pulumi install-deps \
	generate-tls destroy port-forward status logs-db config-show resources shell-keycloak shell-db
