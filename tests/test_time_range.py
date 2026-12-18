import json
import unittest
from pathlib import Path

from ecoscope.platform.tasks.filter import TimeRangeOptions
from ruamel.yaml import YAML

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = (
    ROOT
    / "ecoscope-workflows-hansen-deforestation-workflow"
    / "ecoscope_workflows_hansen_deforestation_workflow"
)


class TestHansenTimeRange(unittest.TestCase):
    def test_custom_range_matches_compiled_form(self):
        spec = YAML(typ="safe").load(ROOT / "spec.yaml")
        task = next(item for item in spec["workflow"] if item.get("id") == "time_range")
        options = TimeRangeOptions.model_validate(task["partial"]["time_range_options"])
        self.assertEqual(options.default.type, "custom")
        self.assertEqual(options.alternatives, [])

        declared = spec["rjsf-overrides"]["properties"][
            "time_range.ecoscope:time_range"
        ]
        self.assertEqual(declared, options.model_dump(mode="json", exclude_none=True))
        schema = json.loads((PACKAGE / "rjsf.json").read_text(encoding="utf-8"))
        form = schema["properties"]["time_range"]
        self.assertEqual(form["ecoscope:time_range"], declared)
        self.assertNotIn("time_range_options", form["properties"])
