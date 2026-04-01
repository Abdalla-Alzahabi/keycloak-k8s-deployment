#!/bin/bash

# Setup script for local Kubernetes cluster and Keycloak deployment

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."
    
    # Check if Docker is installed
    if ! command -v docker &> /dev/null; then
        log_error "Docker is not installed. Please install Docker."
        exit 1
    fi
    
    # Check if kubectl is installed
    if ! command -v kubectl &> /dev/null; then
        log_error "kubectl is not installed. Please install kubectl."
        exit 1
    fi
    
    # Check if Pulumi is installed (optional but recommended)
    if command -v pulumi &> /dev/null; then
        log_info "Pulumi is installed: $(pulumi version)"
    else
        log_warn "Pulumi is not installed. You can still use kubectl for deployment."
    fi
    
    log_info "All prerequisites are met!"
}

# Setup local Kubernetes cluster with kind
setup_kind_cluster() {
    local cluster_name="keycloak-local"
    
    log_info "Setting up local Kubernetes cluster with kind..."
    
    # Check if kind is installed
    if ! command -v kind &> /dev/null; then
        log_error "kind is not installed. Installing kind..."
        go install sigs.k8s.io/kind@latest || {
            log_error "Failed to install kind. Please install it manually."
            exit 1
        }
    fi
    
    # Check if cluster already exists
    if kind get clusters | grep -q "$cluster_name"; then
        log_info "Kind cluster '$cluster_name' already exists. Skipping creation."
    else
        log_info "Creating kind cluster '$cluster_name'..."
        kind create cluster --name "$cluster_name" --config "$SCRIPT_DIR/kind-config.yaml"
    fi
    
    # Get the kubeconfig
    kind get kubeconfig --name "$cluster_name" > /tmp/kubeconfig-kind.yaml
    export KUBECONFIG="/tmp/kubeconfig-kind.yaml"
    
    log_info "Kind cluster is ready!"
}

# Install NGINX Ingress Controller
install_nginx_ingress() {
    log_info "Installing NGINX Ingress Controller..."
    
    kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.8.1/deploy/static/provider/kind/deploy.yaml
    
    log_info "Waiting for NGINX Ingress Controller to be ready..."
    kubectl wait --namespace ingress-nginx \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/component=controller \
        --timeout=120s || log_warn "NGINX Ingress Controller took longer to be ready"
    
    log_info "NGINX Ingress Controller is ready!"
}

# Install cert-manager (optional but recommended for HTTPS)
install_cert_manager() {
    log_info "Installing cert-manager..."
    
    kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml
    
    log_info "Waiting for cert-manager to be ready..."
    kubectl wait --namespace cert-manager \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/instance=cert-manager \
        --timeout=120s || log_warn "cert-manager took longer to be ready"
    
    log_info "cert-manager is ready!"
}

# Deploy Keycloak using kubectl
deploy_keycloak_kubectl() {
    log_info "Deploying Keycloak using kubectl..."
    
    kubectl apply -f "$PROJECT_ROOT/k8s-manifests/01-namespace.yaml"
    kubectl apply -f "$PROJECT_ROOT/k8s-manifests/02-postgresql.yaml"
    kubectl apply -f "$PROJECT_ROOT/k8s-manifests/03-keycloak-config.yaml"
    kubectl apply -f "$PROJECT_ROOT/k8s-manifests/05-keycloak-deployment.yaml"
    kubectl apply -f "$PROJECT_ROOT/k8s-manifests/06-network-policies.yaml"
    kubectl apply -f "$PROJECT_ROOT/k8s-manifests/07-ingress.yaml"
    kubectl apply -f "$PROJECT_ROOT/k8s-manifests/08-hpa-pdb.yaml"
    
    log_info "Keycloak deployment manifests applied!"
}

# Wait for Keycloak to be ready
wait_for_keycloak() {
    log_info "Waiting for Keycloak to be ready..."
    
    kubectl wait --namespace keycloak \
        --for=condition=ready pod \
        --selector=app=keycloak \
        --timeout=300s || {
        log_error "Keycloak failed to become ready"
        kubectl logs -n keycloak -l app=keycloak --tail=100
        exit 1
    }
    
    log_info "Keycloak is ready!"
}

# Configure /etc/hosts for local access
configure_hosts() {
    local hosts_entry="127.0.0.1 keycloak.local"
    
    log_info "Configuring /etc/hosts..."
    
    # Check if entry already exists
    if grep -q "keycloak.local" /etc/hosts 2>/dev/null; then
        log_info "keycloak.local already in /etc/hosts"
    else
        log_info "Adding keycloak.local to /etc/hosts (requires sudo)"
        echo "$hosts_entry" | sudo tee -a /etc/hosts > /dev/null
    fi
}

# Port forward for local access
setup_port_forward() {
    log_info "Setting up port forwarding..."
    
    # Kill any existing port forwards
    pkill -f "kubectl port-forward" || true
    
    # Port forward for HTTP
    nohup kubectl port-forward -n keycloak svc/keycloak 8080:80 > /tmp/keycloak-http.log 2>&1 &
    
    # Port forward for HTTPS
    nohup kubectl port-forward -n keycloak svc/keycloak 8443:443 > /tmp/keycloak-https.log 2>&1 &
    
    sleep 2
    log_info "Port forwarding is set up!"
}

# Display access information
show_access_info() {
    log_info "============================================"
    log_info "Keycloak Deployment Complete!"
    log_info "============================================"
    log_info ""
    log_info "Keycloak Access Information:"
    log_info "  URL: http://localhost:8080"
    log_info "  Admin Console: http://localhost:8080/admin"
    log_info "  Username: admin"
    log_info "  Password: admin123!@#"
    log_info ""
    log_info "PostgreSQL Access Information:"
    log_info "  Host: localhost (via port-forward)"
    log_info "  Port: 5432"
    log_info "  Username: keycloak"
    log_info "  Password: postgres123!@#"
    log_info "  Database: keycloak"
    log_info ""
    log_info "To view logs:"
    log_info "  kubectl logs -n keycloak -l app=keycloak -f"
    log_info ""
    log_info "To delete the deployment:"
    log_info "  $SCRIPT_DIR/cleanup.sh"
    log_info "============================================"
}

# Main execution
main() {
    log_info "Starting Keycloak deployment setup..."
    
    check_prerequisites
    setup_kind_cluster
    install_nginx_ingress
    install_cert_manager
    deploy_keycloak_kubectl
    wait_for_keycloak
    configure_hosts
    setup_port_forward
    show_access_info
    
    log_info "Setup completed successfully!"
}

main "$@"
