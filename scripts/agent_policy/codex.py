"""Deterministic native Codex agent-file rendering from the canonical policy."""

import json

from .policy import resolve


# One agent per policy role. A role is a tier with a permission, not a persona: the
# dispatch prompt names the skill to run or the brief file to follow.
_BRIEF = ("Do the job your prompt describes. When it names a skill or a brief file, "
          "read that first and follow it.")
_READ_ONLY = " Do not modify files: report what you find."


def instructions(permission: str) -> str:
    return _BRIEF + ("" if permission == "workspace-write" else _READ_ONLY)


def render_agent(policy: dict, name: str, marker: str, lane: str | None = None) -> str:
    """Render one route; Ceiling omits both model fields for inheritance."""
    route = resolve(policy, lane=lane) if lane else resolve(policy, role=name)
    role = next(entry for entry in policy["roles"] if entry["name"] == route["role"])
    lane_entry = next((entry for entry in policy["lanes"] if entry["name"] == lane), {}) if lane else {}
    fields = {"name": name, "description": lane_entry.get("description", role["description"]),
              "developer_instructions": instructions(route["permission"])}
    if route["tier"] != "Ceiling":
        fields["model"] = route["model"]
        fields["model_reasoning_effort"] = route["effort"]
    if route["permission"] != "mcp-read":
        fields["sandbox_mode"] = route["permission"]
    return marker + "\n" + "".join(
        f"{key} = {json.dumps(value, ensure_ascii=False)}\n" for key, value in fields.items()
    )
