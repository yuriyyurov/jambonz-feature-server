#!/bin/bash
#
# Script to deploy jambonz-feature-server to Kubernetes
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K8S_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

NAMESPACE="jambonz"

echo "========================================"
echo "Deploying Jambonz Feature Server"
echo "========================================"
echo ""

# Check kubectl
if ! command -v kubectl &> /dev/null; then
    echo "ERROR: kubectl not found. Please install kubectl."
    exit 1
fi

# Check cluster connection
if ! kubectl cluster-info &> /dev/null; then
    echo "ERROR: Cannot connect to Kubernetes cluster."
    echo "Please check your kubeconfig."
    exit 1
fi

echo "Kubernetes cluster: $(kubectl config current-context)"
echo ""

# Apply manifests
echo "Applying manifests from: $K8S_DIR"
echo ""

cd "$K8S_DIR"
kubectl apply -k .

echo ""
echo "Waiting for pods to be ready..."
echo ""

# Wait for pods to be ready
kubectl wait --for=condition=ready pod -l app=mysql -n $NAMESPACE --timeout=120s 2>/dev/null || true
kubectl wait --for=condition=ready pod -l app=redis -n $NAMESPACE --timeout=60s 2>/dev/null || true
kubectl wait --for=condition=ready pod -l app=drachtio -n $NAMESPACE --timeout=60s 2>/dev/null || true
kubectl wait --for=condition=ready pod -l app=freeswitch -n $NAMESPACE --timeout=90s 2>/dev/null || true
kubectl wait --for=condition=ready pod -l app=jambonz-feature-server -n $NAMESPACE --timeout=120s 2>/dev/null || true

echo ""
echo "========================================"
echo "Deployment Status"
echo "========================================"
echo ""

kubectl get pods -n $NAMESPACE

echo ""
echo "========================================"
echo "Services"
echo "========================================"
echo ""

kubectl get svc -n $NAMESPACE

echo ""
echo "========================================"
echo "Done!"
echo "========================================"
echo ""
echo "Useful commands:"
echo "  # View logs"
echo "  kubectl logs -n $NAMESPACE -l app=jambonz-feature-server -f"
echo ""
echo "  # Port forward to feature-server"
echo "  kubectl port-forward -n $NAMESPACE svc/jambonz-feature-server 3000:3000"
echo ""
echo "  # Check pod status"
echo "  kubectl get pods -n $NAMESPACE -w"
