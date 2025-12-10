#!/bin/bash
#
# Script to build jambonz-feature-server Docker image
# and load it into a local Kubernetes cluster
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

IMAGE_NAME="jambonz-feature-server"
IMAGE_TAG="${1:-local}"
FULL_IMAGE="${IMAGE_NAME}:${IMAGE_TAG}"

echo "========================================"
echo "Building jambonz-feature-server image"
echo "========================================"
echo "Project root: $PROJECT_ROOT"
echo "Image: $FULL_IMAGE"
echo ""

cd "$PROJECT_ROOT"

# Build image
echo "Building Docker image..."
docker build -t "$FULL_IMAGE" .

echo ""
echo "Image built successfully: $FULL_IMAGE"

# Detect cluster type and load image
if command -v minikube &> /dev/null && minikube status &> /dev/null; then
    echo ""
    echo "Detected minikube, loading image..."
    minikube image load "$FULL_IMAGE"
    echo "Image loaded to minikube"
    
elif command -v kind &> /dev/null && kind get clusters &> /dev/null 2>&1; then
    CLUSTER_NAME=$(kind get clusters | head -1)
    echo ""
    echo "Detected kind cluster: $CLUSTER_NAME, loading image..."
    kind load docker-image "$FULL_IMAGE" --name "$CLUSTER_NAME"
    echo "Image loaded to kind"
    
elif command -v k3d &> /dev/null && k3d cluster list &> /dev/null 2>&1; then
    CLUSTER_NAME=$(k3d cluster list -o json | jq -r '.[0].name')
    echo ""
    echo "Detected k3d cluster: $CLUSTER_NAME, loading image..."
    k3d image import "$FULL_IMAGE" -c "$CLUSTER_NAME"
    echo "Image loaded to k3d"
    
else
    echo ""
    echo "WARNING: Could not detect local Kubernetes cluster type (minikube/kind/k3d)"
    echo "Please load the image manually into your cluster."
    echo ""
    echo "For minikube:  minikube image load $FULL_IMAGE"
    echo "For kind:      kind load docker-image $FULL_IMAGE"
    echo "For k3d:       k3d image import $FULL_IMAGE"
fi

echo ""
echo "========================================"
echo "Done!"
echo "========================================"
echo ""
echo "Next steps:"
echo "1. Update k8s/feature-server/deployment.yaml:"
echo "   image: $FULL_IMAGE"
echo "   imagePullPolicy: Never"
echo ""
echo "2. Apply manifests:"
echo "   kubectl apply -k k8s/"
