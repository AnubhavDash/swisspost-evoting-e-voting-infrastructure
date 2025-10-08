#!/usr/bin/env bash
#
# (c) Copyright 2025 Swiss Post Ltd.
#

# Script to setup the docker external environment for an end to end.
#

set -o errexit

# Import utils.sh in a way that it works independently of the filesystem and the shell.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd | sed -E 's|(.*?/end-to-end).*|\1/shared/utils.sh|')"

# Rewrite the env var path to be compatible with the script.
EVOTING_INFRASTRUCTURE_HOME=$(buildOsPathToScriptPath "$EVOTING_INFRASTRUCTURE_HOME")

NAMESPACE="external-e2e"
K8S_MANIFESTS_DIR="$EVOTING_INFRASTRUCTURE_HOME"/end-to-end/external/k8s-manifests/

# Prepare namespace.
if kubectl get namespace $NAMESPACE >/dev/null 2>&1; then
  info "⏳ Deleting namespace '$NAMESPACE'..."
  kubectl delete namespace $NAMESPACE
fi

info "Creating namespace '$NAMESPACE'..."
kubectl create namespace "$NAMESPACE"

kubectl config set-context --current --namespace="$NAMESPACE"

# Apply k8s manifests in correct order.
info "🐘 Applying database..."
kubectl apply -f $K8S_MANIFESTS_DIR/database/secrets.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/database/pvc-pg-volumes.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/database/service.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/database/statefulset.yaml

info "📨 Applying message-broker..."
kubectl apply -f $K8S_MANIFESTS_DIR/message-broker/base/message-broker-pvc.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/message-broker/base/message-broker-monitoring-configmap.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/message-broker/base/message-broker-primary-configmap.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/message-broker/base/message-broker-backup-configmap.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/message-broker/base/message-broker-primary-service.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/message-broker/base/message-broker-backup-service.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/message-broker/base/message-broker-primary-deployment.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/message-broker/base/message-broker-backup-deployment.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/message-broker/ingress/

info "🎛️ Applying control-component..."
kubectl apply -f $K8S_MANIFESTS_DIR/control-component/control-component-1-secret.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/control-component/control-component-1-deployment.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/control-component/control-component-2-secret.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/control-component/control-component-2-deployment.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/control-component/control-component-3-secret.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/control-component/control-component-3-deployment.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/control-component/control-component-4-secret.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/control-component/control-component-4-deployment.yaml

info "📬 Applying voting-server..."
kubectl apply -f $K8S_MANIFESTS_DIR/voting-server/secret.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/voting-server/service.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/voting-server/deployment.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/voting-server/ingress.yaml

info "🌐 Applying voter-portal..."
kubectl apply -f $K8S_MANIFESTS_DIR/voter-portal/httpd-configmap.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/voter-portal/service.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/voter-portal/deployment.yaml
kubectl apply -f $K8S_MANIFESTS_DIR/voter-portal/ingress.yaml

info "✅ All resources applied successfully."
