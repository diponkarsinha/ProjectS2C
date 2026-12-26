"""Profile the two SAP XML files (DuckDB cannot read XML).

Usage (from the ProjectS2C folder):
    python scripts/profile_xml.py | tee -a docs/proof/01-output.txt
Uses only the Python standard library.
"""
import glob
import xml.etree.ElementTree as ET
from collections import Counter

BASE = "../Data-S2C/data/initial/sap"

# suppliers: one E1LFA1M segment per supplier (SAP CREMAS IDoc)
root = ET.parse(glob.glob(f"{BASE}/suppliers/*.xml")[0]).getroot()
sups = root.findall(".//E1LFA1M")
ids = [s.findtext("LIFNR") for s in sups]
print("\n=== SAP suppliers (XML)")
print("row_count            ", len(sups))
print("distinct_supplier_ids", len(set(ids)))
print("duplicate_ids        ", len(ids) - len(set(ids)))
print("missing_vat          ", sum(1 for s in sups if not (s.findtext("STCEG") or "").strip()))
print("blocked (SPERR set)  ", sum(1 for s in sups if (s.findtext("SPERR") or "").strip()))
print("top countries        ", Counter(s.findtext("LAND1") for s in sups).most_common(5))

# fx rates: one Cube per month, one child Cube per currency
fx = ET.parse(glob.glob(f"{BASE}/fx_rates/*.xml")[0]).getroot()
months = fx.findall("Cube")
print("\n=== SAP fx_rates (XML)")
print("months               ", len(months), f"({months[0].get('time')} to {months[-1].get('time')})")
print("currencies           ", sorted({c.get("currency") for m in months for c in m}))
print("rates per month      ", sorted({len(list(m)) for m in months}))

# cross-check: every supplier on a PO line exists in the supplier master
import csv
po = list(csv.DictReader(open(glob.glob(f"{BASE}/po_items/*.csv")[0]), delimiter=";"))
missing = {r["LIFNR"] for r in po} - set(ids)
print("\n=== cross-check")
print("po suppliers missing in master", len(missing))
