#!/usr/bin/env python3
"""Inspect a flattened Yosys JSON netlist for ready-to-valid combinational paths.

Usage: python3 check_sie_ready_cone.py netlist.json module [valid_port] [ready_port]
Exit 0 means no path, 1 means a path exists, and 2 means the check is blocked.
The inspected module must contain the SIE source that drives valid.
"""
import json
import sys
from collections import defaultdict, deque

SEQUENTIAL_PREFIXES = (
    "$dff", "$adff", "$sdff", "$dffe", "$adffe", "$sdffe",
    "$aldff", "$ff", "$sr",
    "$_DFF_", "$_DFFE_", "$_SDFF_", "$_SDFFE_", "$_DFFSR_", "$_SR_",
)
# Standard Yosys combinational primitives. Unknown or hierarchical cell types
# cannot safely be assumed combinational or sequential.
COMBINATIONAL_TYPES = {
    "$not", "$pos", "$neg", "$and", "$or", "$xor", "$xnor",
    "$reduce_and", "$reduce_or", "$reduce_xor", "$reduce_xnor",
    "$reduce_bool", "$logic_not", "$logic_and", "$logic_or",
    "$mux", "$pmux", "$bmux", "$demux", "$tribuf",
    "$add", "$sub", "$mul", "$div", "$mod", "$pow",
    "$eq", "$eqx", "$ne", "$nex", "$lt", "$le", "$gt", "$ge",
    "$shl", "$shr", "$sshl", "$sshr", "$shift", "$shiftx",
    "$concat", "$slice", "$dlatch", "$adlatch", "$dlatchsr",
}
def is_combinational(cell_type):
    return cell_type in COMBINATIONAL_TYPES or cell_type.startswith((
        "$_NOT_", "$_AND_", "$_OR_", "$_XOR_", "$_XNOR_", "$_MUX_", "$_NMUX_",
        "$_NAND_", "$_NOR_", "$_ANDNOT_", "$_ORNOT_", "$_AOI", "$_OAI",
        "$_DLATCH_",
    ))


def check(module, valid_name, ready_name):
    ports = module.get("ports", {})
    if valid_name not in ports or ready_name not in ports:
        raise ValueError("required valid or ready port is missing")
    if ports[valid_name].get("direction") != "output" or ports[ready_name].get("direction") != "input":
        raise ValueError("valid must be an output and ready must be an input of the SIE source")
    valid_bits=ports[valid_name]["bits"]
    if any(b in ("x","z") for b in valid_bits):
        raise ValueError("valid is driven by an unknown or high-impedance constant")
    valid = {b for b in valid_bits if isinstance(b, int)}
    ready = {b for b in ports[ready_name]["bits"] if isinstance(b, int)}
    primary_inputs = {bit for port in ports.values() if port.get("direction") == "input"
                      for bit in port.get("bits", []) if isinstance(bit, int)}
    drivers = defaultdict(list)
    for name, cell in module.get("cells", {}).items():
        directions = cell.get("port_directions", {})
        connections = cell.get("connections", {})
        if not directions:
            raise ValueError(f"cell {name} has no port directions; flatten and resolve black boxes")
        for pin, bits in connections.items():
            if directions.get(pin) in ("output", "inout"):
                for bit in bits:
                    if isinstance(bit, int):
                        drivers[bit].append((name, cell))
    visited = set(valid)
    queue = deque(valid)
    while queue:
        bit = queue.popleft()
        if bit in ready:
            return True
        if bit not in drivers and bit not in primary_inputs:
            raise ValueError(f"undriven net bit {bit} in valid cone")
        for name, cell in drivers.get(bit, []):
            cell_type = cell.get("type", "")
            if cell_type.startswith(SEQUENTIAL_PREFIXES):
                # A flop's D/clock are sequential boundaries; asynchronous
                # reset, load and set controls can change Q without an edge.
                for pin, bits in cell["connections"].items():
                    if pin not in ("ARST", "ALOAD", "SET", "CLR", "R", "S"):
                        continue
                    for source in bits:
                        if source in ("x", "z"):
                            raise ValueError(f"unknown constant on {name}.{pin}")
                        if isinstance(source, int) and source not in visited:
                            visited.add(source)
                            queue.append(source)
                continue
            if not is_combinational(cell_type):
                raise ValueError(f"unresolved cell {name} ({cell_type}); flatten and resolve black boxes")
            for pin, bits in cell["connections"].items():
                if cell["port_directions"].get(pin) not in ("input", "inout"):
                    continue
                for source in bits:
                    if source in ("x", "z"):
                        raise ValueError(f"unknown constant on {name}.{pin}")
                    if isinstance(source, int) and source not in visited:
                        visited.add(source)
                        queue.append(source)
    return False


def main():
    if not 3 <= len(sys.argv) <= 5:
        print(__doc__, file=sys.stderr)
        return 2
    path, module_name = sys.argv[1:3]
    valid_name = sys.argv[3] if len(sys.argv) > 3 else "sie_valid"
    ready_name = sys.argv[4] if len(sys.argv) > 4 else "sie_ready"
    try:
        with open(path, encoding="utf-8") as source:
            design = json.load(source)
        module = design["modules"][module_name]
        if check(module, valid_name, ready_name):
            print(f"FAIL: combinational path from {ready_name} to {valid_name}")
            return 1
        print(f"PASS: no combinational path from {ready_name} to {valid_name}")
        return 0
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"BLOCKED: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
