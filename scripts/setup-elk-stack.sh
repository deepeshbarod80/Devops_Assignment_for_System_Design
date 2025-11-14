#!/bin/bash

# ELK Stack Setup Script
# Supports both Helm and manifest-based installation

set -euo pipefail

# Configuration
NAMESPACE="logging"
INSTALLATION_METHOD="${1:-manifests}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    if ! command -v kubectl &> /dev/null; then
        error "kubectl not found. Please install kubectl."
        exit 1
    fi
    
    if ! kubectl cluster-info &> /dev/null; then
        error "Cannot connect to Kubernetes cluster."
        exit 1
    fi
    
    if [[ "$INSTALLATION_METHOD" == "helm" ]] && ! command -v helm &> /dev/null; then
        error "Helm not found. Please install Helm for helm installation."
        exit 1
    fi
    
    log "Prerequisites check passed."
}

# Create namespace
create_namespace() {
    log "Creating namespace: $NAMESPACE"
    kubectl apply -f ../k8s/logging-namespace.yaml
}

# Install ELK stack using manifests
install_with_manifests() {
    log "Installing ELK stack using Kubernetes manifests..."
    
    # Apply ELK stack
    kubectl apply -f ../k8s/elk-stack.yaml
    
    # Apply Filebeat
    kubectl apply -f ../k8s/filebeat.yaml
    
    # Apply app logging config
    kubectl apply -f ../k8s/app-logging-config.yaml
    
    # Apply Kibana ingress
    kubectl apply -f ../k8s/kibana-ingress.yaml
}

# Install ELK stack using Helm
install_with_helm() {
    log "Installing ELK stack using Helm..."
    
    # Add Elastic Helm repository
    helm repo add elastic https://helm.elastic.co
    helm repo update
    
    # Install Elasticsearch
    helm upgrade --install elasticsearch elastic/elasticsearch \
        --namespace $NAMESPACE \
        --set replicas=3 \
        --set minimumMasterNodes=2 \
        --set resources.requests.cpu=1000m \
        --set resources.requests.memory=2Gi \
        --set resources.limits.cpu=2000m \
        --set resources.limits.memory=4Gi \
        --set volumeClaimTemplate.resources.requests.storage=10Gi \
        --set persistence.enabled=true
    
    # Install Logstash
    helm upgrade --install logstash elastic/logstash \
        --namespace $NAMESPACE \
        --set replicas=2 \
        --set resources.requests.cpu=500m \
        --set resources.requests.memory=1Gi \
        --set resources.limits.cpu=1000m \
        --set resources.limits.memory=2Gi
    
    # Install Kibana
    helm upgrade --install kibana elastic/kibana \
        --namespace $NAMESPACE \
        --set resources.requests.cpu=500m \
        --set resources.requests.memory=1Gi \
        --set resources.limits.cpu=1000m \
        --set resources.limits.memory=2Gi
    
    # Install Filebeat
    helm upgrade --install filebeat elastic/filebeat \
        --namespace $NAMESPACE \
        --set daemonset.enabled=true
}

# Wait for pods to be ready
wait_for_pods() {
    log "Waiting for ELK stack pods to be ready..."
    
    kubectl wait --for=condition=ready pod -l app=elasticsearch-master -n $NAMESPACE --timeout=600s
    kubectl wait --for=condition=ready pod -l app=logstash -n $NAMESPACE --timeout=300s
    kubectl wait --for=condition=ready pod -l app=kibana -n $NAMESPACE --timeout=300s
    kubectl wait --for=condition=ready pod -l app=filebeat -n $NAMESPACE --timeout=300s
    
    log "All ELK stack pods are ready."
}

# Verify installation
verify_installation() {
    log "Verifying ELK stack installation..."
    
    # Check Elasticsearch health
    ES_POD=$(kubectl get pods -n $NAMESPACE -l app=elasticsearch-master -o jsonpath='{.items[0].metadata.name}')
    kubectl exec -n $NAMESPACE $ES_POD -- curl -s http://localhost:9200/_cluster/health
    
    # List all pods
    kubectl get pods -n $NAMESPACE
    
    # Get services
    kubectl get svc -n $NAMESPACE
    
    log "ELK stack verification completed."
}

# Configure index patterns
configure_kibana() {
    log "Configuring Kibana index patterns..."
    
    # Wait for Kibana to be fully ready
    sleep 60
    
    KIBANA_POD=$(kubectl get pods -n $NAMESPACE -l app=kibana -o jsonpath='{.items[0].metadata.name}')
    
    # Create index pattern for application logs
    kubectl exec -n $NAMESPACE $KIBANA_POD -- curl -X POST "localhost:5601/api/saved_objects/index-pattern/filebeat-*" \
        -H "Content-Type: application/json" \
        -H "kbn-xsrf: true" \
        -d '{
            "attributes": {
                "title": "filebeat-*",
                "timeFieldName": "@timestamp"
            }
        }' || warn "Index pattern creation failed or already exists"
    
    log "Kibana configuration completed."
}

# Main execution
main() {
    log "Starting ELK stack installation with method: $INSTALLATION_METHOD"
    
    check_prerequisites
    create_namespace
    
    case $INSTALLATION_METHOD in
        "helm")
            install_with_helm
            ;;
        "manifests")
            install_with_manifests
            ;;
        *)
            error "Invalid installation method. Use 'helm' or 'manifests'"
            exit 1
            ;;
    esac
    
    wait_for_pods
    verify_installation
    configure_kibana
    
    log "ELK stack installation completed successfully!"
    log "Access Kibana at: kubectl port-forward svc/kibana-kibana 5601:5601 -n $NAMESPACE"
}

# Run main function
main "$@"