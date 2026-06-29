#!/usr/bin/env python3

"""
Render a per-sample MitoSAlt config_human.txt file.

The input config is treated as a template. Only assay-dependent keys are
modified. All other user-defined MitoSAlt settings are preserved.
"""

import argparse
from pathlib import Path


ASSAY_SETTINGS = {
    "wgs": {
        "enriched": "no",
        "nu_mt": "yes",
        "o_mt": "yes",
    },
    "mt_enriched": {
        "enriched": "yes",
        "nu_mt": "no",
        "o_mt": "yes",
    },
    "mt_only": {
        "enriched": "yes",
        "nu_mt": "no",
        "o_mt": "yes",
    },
}


def update_config(template_path: Path, output_path: Path, assay_type: str) -> None:
    assay_type = assay_type.strip().lower()

    if assay_type not in ASSAY_SETTINGS:
        allowed = ", ".join(sorted(ASSAY_SETTINGS))
        raise ValueError(
            f"Unsupported assay_type for MitoSAlt: '{assay_type}'. "
            f"Allowed values: {allowed}"
        )

    updates = ASSAY_SETTINGS[assay_type]
    seen = set()
    output_lines = []

    for line in template_path.read_text().splitlines():
        stripped = line.strip()

        if "=" in stripped and not stripped.startswith("#"):
            key = stripped.split("=", 1)[0].strip()

            if key in updates:
                output_lines.append(f"{key} = {updates[key]}")
                seen.add(key)
                continue

        output_lines.append(line)

    for key, value in updates.items():
        if key not in seen:
            output_lines.append(f"{key} = {value}")

    output_path.write_text("\n".join(output_lines) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Render per-sample MitoSAlt config_human.txt."
    )
    parser.add_argument("--template", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--assay-type", required=True)

    args = parser.parse_args()

    update_config(
        template_path=args.template,
        output_path=args.output,
        assay_type=args.assay_type,
    )


if __name__ == "__main__":
    main()