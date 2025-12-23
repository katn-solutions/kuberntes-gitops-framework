#!/usr/bin/env bash
set -e
set -u
set -o pipefail

# Build Cluster Resources from Jsonnet
#
# Usage: ./build-cluster.sh <cluster-name>
#
# Example: ./build-cluster.sh prod-01

if [ $# -ne 1 ]; then
  echo "Usage: $0 <cluster-name>"
  echo ""
  echo "Examples:"
  echo "  $0 prod-01"
  echo "  $0 dev-01"
  exit 1
fi

CLUSTER=$1

echo "* Building Cluster Resources for $CLUSTER"

# Check required tools
GOJSONTOYAML=$(which gojsontoyaml || true)
JSONNET=$(which jsonnet || true)
KUSTOMIZE=$(which kustomize || true)
JB=$(which jb || true)

if [ -z "$JSONNET" ]; then
  echo "ERROR: jsonnet not found in PATH"
  echo "Install: https://jsonnet.org/"
  exit 1
fi

if [ -z "$GOJSONTOYAML" ]; then
  echo "ERROR: gojsontoyaml not found in PATH"
  echo "Install: go install github.com/brancz/gojsontoyaml@latest"
  exit 1
fi

if [ -z "$KUSTOMIZE" ]; then
  echo "ERROR: kustomize not found in PATH"
  echo "Install: https://kubectl.docs.kubernetes.io/installation/kustomize/"
  exit 1
fi

if [ -z "$JB" ]; then
  echo "ERROR: jb (jsonnet-bundler) not found in PATH"
  echo "Install: go install -a github.com/jsonnet-bundler/jsonnet-bundler/cmd/jb@latest"
  exit 1
fi

# Install jsonnet dependencies if needed
if [ ! -d "vendor" ]; then
  echo "* Installing jsonnet dependencies..."
  $JB install
fi

# Check config exists
if [ ! -f "config/organization.libsonnet" ]; then
  echo "ERROR: config/organization.libsonnet not found"
  echo ""
  echo "Create it from the example:"
  echo "  cp config/organization.libsonnet.example config/organization.libsonnet"
  echo "  vim config/organization.libsonnet"
  exit 1
fi

SRC_FILE="cluster/specs/${CLUSTER}.jsonnet"
OUTPUT_DIR="cluster/resources/${CLUSTER}/generated"

if [ ! -f "$SRC_FILE" ]; then
  echo "ERROR: Cluster spec not found: $SRC_FILE"
  echo ""
  echo "Available clusters:"
  ls cluster/specs/*.jsonnet 2>/dev/null | xargs -n1 basename | sed 's/.jsonnet$//' | sed 's/^/  /'
  exit 1
fi

START_DIR=$(pwd)

echo "* Cleaning Output Dir: '${OUTPUT_DIR}'"
rm -rf "${OUTPUT_DIR}"

echo "* Recreate Output Dir: '${OUTPUT_DIR}'"
mkdir -p "$OUTPUT_DIR"

echo "* Generate Resource JSON Files from '${SRC_FILE}' into '${OUTPUT_DIR}'"
# Use vendor/ directory from jsonnet-bundler
$JSONNET -J vendor -m "${OUTPUT_DIR}" "${SRC_FILE}"

echo "* Convert all JSON files in '${OUTPUT_DIR}' to YAML"

IFS=$'\n'
JSONFILES=($(find "$OUTPUT_DIR" -name "*.json"))

for JSONFILE in "${JSONFILES[@]}"; do
  YAMLFILE=${JSONFILE//\.json/\.yaml}
  cat "$JSONFILE" | $GOJSONTOYAML > "$YAMLFILE"
done

echo "* Delete Generated JSON Files in '${OUTPUT_DIR}'"
find "${OUTPUT_DIR}" -type f ! -name '*.yaml' -delete

echo "* Remove Old Kustomization File from '${OUTPUT_DIR}'"
rm -f "${OUTPUT_DIR}/kustomization.yaml"

echo "* Writing Kustomization File to '${OUTPUT_DIR}'"
cat <<EOF > "${OUTPUT_DIR}/kustomization.yaml"
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

EOF

echo "* Moving into '${OUTPUT_DIR}'"
cd "${OUTPUT_DIR}"

echo "* Add Generated Files in '${OUTPUT_DIR}' to Kustomization"
$KUSTOMIZE edit add resource *.yaml

echo "* Returning to '${START_DIR}'"
cd "${START_DIR}"

echo ""
echo "✅ Successfully built cluster resources for: $CLUSTER"
echo ""
echo "Next steps:"
echo "  1. Review generated resources:"
echo "     ls ${OUTPUT_DIR}"
echo "     kustomize build ${OUTPUT_DIR%/generated}"
echo ""
echo "  2. Commit to git:"
echo "     git add ${OUTPUT_DIR}"
echo "     git commit -m 'cluster: build resources for $CLUSTER'"
echo ""
echo "  3. Bootstrap cluster (if new):"
echo "     See cluster/bootstrap/README.md"
