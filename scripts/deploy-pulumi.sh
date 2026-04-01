#!/bin/bash

# Pulumi deployment script for Keycloak

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PULUMI_DIR="$(dirname "$SCRIPT_DIR")/pulumi"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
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
    log_info "Deploying Keycloak with Pulumi..."
    
    # Check if Pulumi is installed
    if ! command -v pulumi &> /dev/null; then
        log_error "Pulumi is not installed. Please install Pulumi from https://www.pulumi.com/docs/get-started/install/"
        exit 1
    fi
    
    # Check if Go is installed
    if ! command -v go &> /dev/null; then
        log_error "Go is not installed. Please install Go from https://golang.org/dl/"
        exit 1
    fi
    
    cd "$PULUMI_DIR"
    
    # Install Go dependencies
    log_info "Installing Go dependencies..."
    go mod download
    go mod tidy
    
    # Initialize Pulumi stack if not exists
    if ! pulumi stack ls | grep -q "dev"; then
        log_info "Creating Pulumi stack 'dev'..."
        pulumi stack init dev
    fi
    
    # Select the dev stack
    log_info "Selecting Pulumi stack 'dev'..."
    pulumi stack select dev
    
    # Set configuration values
    log_info "Setting Pulumi configuration..."
    pulumi config set keycloak:admin-password "admin123!@#" --secret
    pulumi config set database:postgres-password "postgres123!@#" --secret
    
    # Deploy using Pulumi
    log_info "Running Pulumi deployment..."
    pulumi up --yes
    
    log_info "Pulumi deployment completed!"
    log_info ""
    log_info "To view the deployed resources:"
    log_info "  pulumi stack output"
    log_info ""
    log_info "To destroy the deployment:"
    log_info "  pulumi destroy"
}

main "$@"
