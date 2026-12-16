#!/bin/bash
# Regenerate ONLY rjsf.json, skipping environment resolution entirely.
#
# Two steps:
#   1. Run wt-registry directly against the ALREADY-INSTALLED compiled
#      workflow env (fast — no pixi solve, no ephemeral environment).
#   2. Feed that registry dump into wt-compiler's schema-generation logic
#      (which needs the root env's wt_compiler/wt_contracts packages) to
#      build the final, spec.yaml-shaped, rjsf-overrides-applied rjsf.json.
#
# Usage: ./dev/regenerate_rjsf.sh

set -e

WORKFLOW_DIR="."
GENERATED_DIR="${WORKFLOW_DIR}/ecoscope-workflows-hansen-deforestation-workflow"
REGISTRY_BIN="${GENERATED_DIR}/.pixi/envs/default/bin/wt-registry"
REGISTRY_JSON="/tmp/wt_registry_output.json"

if [ ! -x "$REGISTRY_BIN" ]; then
    echo "Error: $REGISTRY_BIN not found or not executable. Compile the workflow once first (./dev/recompile.sh)."
    exit 1
fi

echo "1/2: Dumping task registry from the already-installed env..."
time "$REGISTRY_BIN" --format json \
    --package ecoscope.platform.tasks \
    > "$REGISTRY_JSON"

echo ""
echo "2/2: Building rjsf.json from the registry dump + spec.yaml..."
pixi run --manifest-path pixi.toml python -c "
import json
from pathlib import Path

import ruamel.yaml

from wt_contracts.registry import RegistryOutput
from wt_compiler.compiler import DagCompiler
from wt_compiler.discovery import _registry_output_to_known_tasks
from wt_compiler.spec import Spec, known_tasks

registry_output = RegistryOutput.model_validate_json(Path('$REGISTRY_JSON').read_text())
known_tasks.clear()
known_tasks.update(_registry_output_to_known_tasks(registry_output))

yaml = ruamel.yaml.YAML(typ='safe')
spec = Spec.model_validate(yaml.load(Path('${WORKFLOW_DIR}/spec.yaml')))
dc = DagCompiler(
    spec=spec,
    pkg_name_prefix='ecoscope-workflows',
    results_env_var='ECOSCOPE_WORKFLOWS_RESULTS',
    registry_executable=Path('$REGISTRY_BIN'),
)
result = dc.get_rjsf().model_dump(by_alias=True, exclude_none=True)

out = Path('$GENERATED_DIR') / 'ecoscope_workflows_hansen_deforestation_workflow' / 'rjsf.json'
out.write_text(json.dumps(result, indent=2) + '\n')
print('written:', out)
"
