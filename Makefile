# Kubernetes GitOps Framework - Build and Validation Targets
#
# Default target: make (validates all manifests)
#
# Build Usage:
#   make cluster-prod-01           # Build single cluster
#   make clusters-production       # Build all production clusters
#   make clusters-development      # Build all development clusters
#   make all-clusters              # Build all clusters
#
# Validation Usage:
#   make                           # Validate all generated manifests (default)
#   make validate-all              # Validate all generated manifests
#   make validate-cluster CLUSTER=prod-01   # Validate a specific cluster's manifests
#
# Requirements:
#   For validation: kubeconform (https://github.com/yannh/kubeconform)
#
# Customize these targets for your organization's cluster topology.

KUBECONFORM := kubeconform
KUBECONFORM_FLAGS := -strict -ignore-missing-schemas -summary -verbose

.DEFAULT_GOAL := validate-all

.PHONY: help all-clusters clusters-production clusters-development validate-cluster validate-all check-tools
.PHONY: cluster-prod-01 cluster-prod-02 cluster-prod-03
.PHONY: cluster-staging-01 cluster-staging-02
.PHONY: cluster-dev-01 cluster-dev-02

help:
	@echo "Default Target:"
	@echo "  make                        - Validate all cluster manifests (default)"
	@echo ""
	@echo "Build Targets:"
	@echo "  make cluster-prod-01        - Build production cluster 01"
	@echo "  make cluster-prod-02        - Build production cluster 02"
	@echo "  make cluster-prod-03        - Build production cluster 03"
	@echo "  make cluster-staging-01     - Build staging cluster 01"
	@echo "  make cluster-staging-02     - Build staging cluster 02"
	@echo "  make cluster-dev-01         - Build development cluster 01"
	@echo "  make cluster-dev-02         - Build development cluster 02"
	@echo ""
	@echo "  make clusters-production    - Build all production clusters"
	@echo "  make clusters-staging       - Build all staging clusters"
	@echo "  make clusters-development   - Build all development clusters"
	@echo "  make all-clusters           - Build all clusters"
	@echo ""
	@echo "Validation Targets:"
	@echo "  make validate-cluster CLUSTER=prod-01  - Validate specific cluster"
	@echo "  make validate-all                      - Validate all clusters"
	@echo ""
	@echo "Customize this Makefile for your organization's cluster topology."

# Individual Production Clusters
cluster-prod-01:
	./build-cluster.sh production prod-01
	@echo "✓ Production cluster 01 built successfully"

cluster-prod-02:
	./build-cluster.sh production prod-02
	@echo "✓ Production cluster 02 built successfully"

cluster-prod-03:
	./build-cluster.sh production prod-03
	@echo "✓ Production cluster 03 built successfully"

# Individual Staging Clusters
cluster-staging-01:
	./build-cluster.sh staging staging-01
	@echo "✓ Staging cluster 01 built successfully"

cluster-staging-02:
	./build-cluster.sh staging staging-02
	@echo "✓ Staging cluster 02 built successfully"

# Individual Development Clusters
cluster-dev-01:
	./build-cluster.sh development dev-01
	@echo "✓ Development cluster 01 built successfully"

cluster-dev-02:
	./build-cluster.sh development dev-02
	@echo "✓ Development cluster 02 built successfully"

# Group Targets - Production
clusters-production: cluster-prod-01 cluster-prod-02 cluster-prod-03
	@echo ""
	@echo "✓ All production clusters built successfully"

# Group Targets - Staging
clusters-staging: cluster-staging-01 cluster-staging-02
	@echo ""
	@echo "✓ All staging clusters built successfully"

# Group Targets - Development
clusters-development: cluster-dev-01 cluster-dev-02
	@echo ""
	@echo "✓ All development clusters built successfully"

# Build all clusters
all-clusters: clusters-production clusters-staging clusters-development
	@echo ""
	@echo "✓ All clusters built successfully"

# Validation Targets

# Validate a specific cluster's manifests
# Usage: make validate-cluster CLUSTER=prod-01
validate-cluster:
ifndef CLUSTER
	@echo "✗ Error: CLUSTER variable not set"
	@echo "Usage: make validate-cluster CLUSTER=prod-01"
	@exit 1
endif
	@echo "Validating cluster: $(CLUSTER)"
	@if [ ! -d "cluster/$(CLUSTER)" ]; then \
		echo "✗ Cluster directory not found: cluster/$(CLUSTER)"; \
		exit 1; \
	fi
	@FILE_COUNT=$$(find cluster/$(CLUSTER) -name '*.yaml' -type f | wc -l); \
	if [ "$$FILE_COUNT" -eq 0 ]; then \
		echo "ℹ No YAML files found in cluster/$(CLUSTER)"; \
		echo "ℹ Build the cluster first with: make cluster-$(CLUSTER)"; \
	else \
		find cluster/$(CLUSTER) -name '*.yaml' -type f -print0 | \
		xargs -0 $(KUBECONFORM) $(KUBECONFORM_FLAGS) && \
		echo "✓ Cluster $(CLUSTER) manifests are valid ($$FILE_COUNT files)"; \
	fi

# Validate all generated manifests
validate-all:
	@echo "Validating all cluster manifests..."
	@FILE_COUNT=$$(find cluster -name '*.yaml' -type f 2>/dev/null | wc -l); \
	if [ "$$FILE_COUNT" -eq 0 ]; then \
		echo "ℹ No YAML files found in cluster directories"; \
		echo "ℹ Build clusters first with: make all-clusters"; \
		echo "ℹ Or build individual clusters with: make cluster-<name>"; \
	else \
		find cluster -name '*.yaml' -type f -print0 | \
		xargs -0 $(KUBECONFORM) $(KUBECONFORM_FLAGS) && \
		echo "✓ All cluster manifests are valid ($$FILE_COUNT files)"; \
	fi

# Check if required validation tools are installed
check-tools:
	@echo "Checking for required tools..."
	@command -v $(KUBECONFORM) >/dev/null 2>&1 || \
		(echo "✗ kubeconform not found. Install from: https://github.com/yannh/kubeconform" && exit 1)
	@echo "✓ All required tools installed"
