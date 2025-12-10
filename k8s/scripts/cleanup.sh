#!/bin/bash
#
# Script to remove jambonz-feature-server from Kubernetes
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K8S_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

NAMESPACE="jambonz"

echo "========================================"
echo "Removing Jambonz Feature Server"
echo "========================================"
echo ""

read -p "Are you sure you want to delete all jambonz resources? (y/N): " -n 1 -r
echo ""

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cancelled."
    exit 0
fi

echo ""
echo "Deleting resources..."

cd "$K8S_DIR"

# Delete via kustomize
kubectl delete -k . --ignore-not-found=true

# Delete PVCs (data will be lost!)
read -p "Delete PersistentVolumeClaims (data will be lost)? (y/N): " -n 1 -r
echo ""

if [[ $REPLY =~ ^[Yy]$ ]]; then
    kubectl delete pvc -n $NAMESPACE --all --ignore-not-found=true
    echo "PVCs deleted."
fi

# Optionally delete namespace
read -p "Delete namespace '$NAMESPACE'? (y/N): " -n 1 -r
echo ""

if [[ $REPLY =~ ^[Yy]$ ]]; then
    kubectl delete namespace $NAMESPACE --ignore-not-found=true
    echo "Namespace deleted."
fi

echo ""
echo "========================================"
echo "Cleanup complete!"
echo "========================================"
