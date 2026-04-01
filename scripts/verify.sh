#!/bin/bash

# Verify Keycloak deployment

set -e

# Color output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

main() {
    log_info "Verifying Keycloak deployment..."
    
    # Check namespace
    log_info "Checking Keycloak namespace..."
    if kubectl get namespace keycloak &> /dev/null; then
        log_info "✓ Keycloak namespace exists"
    else
        log_error "✗ Keycloak namespace not found"
        exit 1
    fi
    
    # Check PostgreSQL
    log_info "Checking PostgreSQL deployment..."
    postgresql_replicas=$(kubectl get deployment -n keycloak postgresql -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo "0")
    if [ "$postgresql_replicas" -gt 0 ]; then
        log_info "✓ PostgreSQL is running ($postgresql_replicas replica(s))"
    else
        log_warn "✗ PostgreSQL is not ready yet"
    fi
    
    # Check Keycloak
    log_info "Checking Keycloak deployment..."
    keycloak_replicas=$(kubectl get deployment -n keycloak keycloak -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo "0")
    if [ "$keycloak_replicas" -gt 0 ]; then
        log_info "✓ Keycloak is running ($keycloak_replicas replica(s))"
    else
        log_warn "✗ Keycloak is not ready yet"
    fi
    
    # Check Keycloak service
    log_info "Checking Keycloak service..."
    keycloak_service=$(kubectl get svc -n keycloak keycloak -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "pending")
    if [ "$keycloak_service" != "pending" ] && [ -n "$keycloak_service" ]; then
        log_info "✓ Keycloak service external IP: $keycloak_service"
    else
        log_warn "✗ Keycloak service external IP is pending"
    fi
    
    # Check if port forward is running
    if pgrep -f "kubectl port-forward.*keycloak" > /dev/null; then
        log_info "✓ Port forwarding is active"
    else
        log_warn "✗ Port forwarding is not active"
    fi
    
    # Test Keycloak health endpoint
    log_info "Testing Keycloak health endpoint..."
    if curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/health/ready 2>/dev/null | grep -q "200"; then
        log_info "✓ Keycloak is healthy"
    else
        log_warn "✗ Keycloak is not responding yet"
    fi
    
    # Display pod status
    log_info ""
    log_info "Pod Status:"
    kubectl get pods -n keycloak
    
    log_info ""
    log_info "Service Status:"
    kubectl get svc -n keycloak
    
    log_info ""
    log_info "Deployment Summary:"
    log_info "  Keycloak Console: http://localhost:8080"
    log_info "  Admin Console: http://localhost:8080/admin"
    log_info "  Health Check: http://localhost:8080/health/ready"
    
    log_info "Verification completed!"
}

main "$@"
