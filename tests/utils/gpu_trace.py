import subprocess
import xml.etree.ElementTree as ET
from collections import defaultdict
from dataclasses import dataclass
from pathlib import Path


@dataclass
class GpuUsage:
    process: str
    milliseconds_per_second: float
    encoders_per_second: float


def export_table(trace: Path, schema: str) -> list[dict[str, ET.Element]]:
    xpath = f'/trace-toc/run[@number="1"]/data/table[@schema="{schema}"]'
    data = subprocess.run(
        ["xcrun", "xctrace", "export", "--input", str(trace), "--xpath", xpath],
        capture_output=True,
        check=True,
    ).stdout
    node = ET.fromstring(data).find("node")
    if node is None:
        raise RuntimeError(f"No {schema} table in {trace}.")
    columns = [column.findtext("mnemonic", "") for column in node.iter("col")]
    elements: dict[str, ET.Element] = {}
    rows = []
    for row in node.findall("row"):
        values = []
        for element in row:
            for descendant in element.iter():
                if "id" in descendant.attrib:
                    elements[descendant.attrib["id"]] = descendant
            values.append(elements[element.attrib["ref"]] if "ref" in element.attrib else element)
        rows.append(dict(zip(columns, values)))
    return rows


def read_gpu_usage(trace: Path, duration: float) -> list[GpuUsage]:
    intervals = [
        (int(row["start"].text or 0), int(row["duration"].text or 0), row["process"].attrib.get("fmt", "?"))
        for row in export_table(trace, "metal-gpu-intervals")
    ]
    if not intervals:
        raise RuntimeError(f"No GPU intervals in {trace}.")
    end = max(start + length for start, length, _ in intervals)
    begin = end - duration * 1_000_000_000
    milliseconds: defaultdict[str, float] = defaultdict(float)
    encoders: defaultdict[str, int] = defaultdict(int)
    for start, length, process in intervals:
        if start >= begin:
            milliseconds[process] += length / 1_000_000
            encoders[process] += 1
    return sorted(
        (
            GpuUsage(process, milliseconds[process] / duration, encoders[process] / duration)
            for process in milliseconds
        ),
        key=lambda usage: -usage.milliseconds_per_second,
    )


def read_gpu_performance_states(trace: Path, duration: float) -> dict[str, float]:
    intervals = [
        (
            int(row["start"].text or 0),
            int(row["duration"].text or 0),
            row["gpu-performance-state"].attrib.get("fmt", "?"),
        )
        for row in export_table(trace, "gpu-performance-state-intervals")
    ]
    if not intervals:
        return {}
    end = max(start + length for start, length, _ in intervals)
    begin = end - duration * 1_000_000_000
    times: defaultdict[str, float] = defaultdict(float)
    for start, length, state in intervals:
        if start >= begin:
            times[state] += length
    total = sum(times.values())
    return {state: 100 * length / total for state, length in sorted(times.items(), key=lambda item: -item[1])}
