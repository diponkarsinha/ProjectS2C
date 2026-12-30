"""Every data contract in contracts/ must be valid YAML with the agreed shape."""
from pathlib import Path

import pytest
import yaml

CONTRACTS = sorted(Path(__file__).resolve().parents[1].joinpath("contracts").glob("*.yml"))


def test_there_are_14_contracts():
    assert len(CONTRACTS) == 14


@pytest.mark.parametrize("path", CONTRACTS, ids=lambda p: p.name)
def test_contract_shape(path):
    c = yaml.safe_load(path.read_text(encoding="utf-8"))
    for key in ("name", "version", "owner", "format", "freshness", "primary_key", "rules"):
        assert key in c, f"{path.name}: missing {key}"
    columns = c.get("columns") or [col for v in c["versions"].values() for col in v["columns"]]
    assert columns, f"{path.name}: no columns"
    for col in columns:
        assert {"name", "type", "required"} <= set(col), f"{path.name}: column {col} is incomplete"
