#!/usr/bin/env python3
"""Agent usage: token figures for the coding agents on this machine, plus everything else Omarchy records.

Pi writes no usage record anywhere but its session transcripts, and Omarchy's
own collectors only count a Pi session when it ran on an Anthropic provider
(their point is "did this burn my Claude subscription"). This reads the same
session files and counts all of them.

It plays both roles Omarchy's Agents panel is built around:

  collector  it writes one usage record, in Omarchy's own contract, to
             ~/.local/state/omarchy/agents/usage/pi.json, so Omarchy's panel
             gains a "Pi" tab without either side knowing about the other.
  display    with --print it merges every record in that directory - Pi's and
             the ones `omarchy agent usage update` writes for Claude, Codex,
             and Fireworks - into one line of JSON on stdout, reduced to what
             the island draws. That line is the addon's whole data contract.

The figures come off the transcripts, so the tab is local, instant, and needs
no login. Claude Code used to be counted the same way until it left this
machine (2026-11-04), and its entry came out of LOCAL_AGENTS with it; the
dialect it wrote (`type: "assistant"`, snake_case usage) is still accepted
below, because taking a shape in costs one tuple entry and any transcript that
shape should still add up.

Costs in the transcripts are US dollars, what the endpoints bill in; --rate
carries a USD->CNY figure into the `costCny` fields the island draws, so the
panel can show the money in yuan.

The records keep their byProvider and byProject breakdowns, because that is
Omarchy's own contract and its panel draws them; the island stopped drawing
them (the endpoint and the folder behind a token count is not something its
one screen has room for), so --print drops both before the view ever sees them.

With --others it also runs `omarchy agent usage update` and keeps its records:
that asks Anthropic and Codex for their rate limits over the network; off by
default because those round trips are slow and this machine has neither signed
in.

Every figure here comes from what the CLIs already wrote to disk; nothing is
posted anywhere. Session format: one JSON object per line, and the ones that
carry usage are
Pi:     {"type":"message","timestamp":"...","message":{"role":"assistant",
 "provider":"...","model":"...","usage":{"input":N,"output":N,
 "cacheRead":N,"cacheWrite":N,"totalTokens":N,"cost":{"total":N}}}}
Claude Code wrote {"type":"assistant","timestamp":"...","cwd":"...","uuid":"...",
 "message":{"role":"assistant","model":"...","usage":{"input_tokens":N,
 "output_tokens":N,"cache_read_input_tokens":N,
 "cache_creation_input_tokens":N}}}
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Any

# Session roots: Pi's, and omp's, which writes the same format (Omarchy's own
# collectors read these two together).
SESSION_ROOTS = ["~/.pi/agent/sessions", "~/.omp/agent/sessions"]
RECENT_DAYS = 7


def home() -> Path:
  return Path(os.path.expanduser("~"))


def usage_dir() -> Path:
  root = Path(os.environ.get("XDG_STATE_HOME") or home() / ".local" / "state")
  path = root / "omarchy" / "agents" / "usage"
  path.mkdir(parents=True, exist_ok=True)
  return path


def day_string(day: dt.date) -> str:
  return day.strftime("%Y-%m-%d")


def local_day_of(raw: Any) -> str:
  """Local calendar day of a transcript timestamp ("...Z" is UTC)."""
  text = str(raw or "").strip()
  if not text:
    return day_string(dt.datetime.now().date())
  try:
    if text.endswith("Z"):
      text = text[:-1] + "+00:00"
    moment = dt.datetime.fromisoformat(text)
    if moment.tzinfo is not None:
      moment = moment.astimezone().replace(tzinfo=None)
    return day_string(moment.date())
  except ValueError:
    return day_string(dt.datetime.now().date())


def pick(source: dict, *keys: str) -> Any:
  """The first key present in a usage block.

  Pi spells these `input`, Claude Code spelled them `input_tokens`, and older
  transcripts `inputTokens`; one lookup covers all three instead of a chain of
  defaults.
  """
  for key in keys:
    if source.get(key) is not None:
      return source[key]
  return 0


def turn_cost(entry: dict, message: dict, usage: dict) -> float:
  """What one turn cost, however that transcript records it.

  Pi nests it (`usage.cost.total`), Claude Code put `costUSD` beside the
  message. Not every build of either writes it, and `totalCostUSD` is a running
  session figure rather than a turn's, so it is deliberately not read here.
  """
  block = usage.get("cost")
  if isinstance(block, dict) and block.get("total") is not None:
    return money(block["total"])
  for source in (entry, message):
    if source.get("costUSD") is not None:
      return money(source["costUSD"])
  return 0.0


def number(value: Any) -> int:
  try:
    return int(float(value))
  except (TypeError, ValueError):
    return 0


def money(value: Any) -> float:
  try:
    return float(value)
  except (TypeError, ValueError):
    return 0.0


def project_label(cwd: str, path: Path) -> str:
  """Where a session ran, short: its folder name, or the directory itself.

  Only Omarchy's own panel draws this breakdown any more; the island shows one
  total per agent, because which folder spent a token is not the interesting
  half of it.
  """
  cwd = str(cwd or "").rstrip("/")
  if cwd:
    return cwd.rsplit("/", 1)[-1] or cwd
  # "--home-user-projects-app--" decodes back to a path.
  folder = path.parent.name.strip("-")
  return folder.replace("--", "/").rsplit("/", 1)[-1] or folder or "other"


def scan_sessions(roots: list[str]) -> dict[str, Any]:
  """Every assistant turn with a usage block under `roots`.

  Pi and omp write `type: "message"` with `message.role` and camelCase usage;
  Claude Code wrote `type: "assistant"` with snake_case usage and repeated the
  cwd on every line. Both dialects are read here, so a session counts the same
  way whichever one wrote it (see LOCAL_AGENTS for who is actually looked for).
  """
  today = day_string(dt.datetime.now().date())
  recent_dates = [
    day_string(dt.datetime.now().date() - dt.timedelta(days=offset))
    for offset in range(RECENT_DAYS - 1, -1, -1)
  ]
  recent = {day: {"date": day, "messageCount": 0} for day in recent_dates}
  models: dict[str, dict[str, int]] = {}
  today_models: dict[str, int] = {}
  costs: dict[str, float] = {}
  providers: dict[str, dict[str, Any]] = {}
  projects: dict[str, dict[str, Any]] = {}
  seen: set[str] = set()
  sessions: set[str] = set()
  today_sessions: set[str] = set()
  active_days: set[str] = set()
  prompts = 0
  today_prompts = 0
  today_tokens = 0
  cost_total = 0.0
  today_cost = 0.0
  files = 0

  for raw_root in roots:
    root = Path(os.path.expanduser(raw_root))
    if not root.is_dir():
      continue
    for path in sorted(root.rglob("*.jsonl")):
      files += 1
      cwd = ""
      try:
        handle = path.open("r", encoding="utf-8", errors="replace")
      except OSError:
        continue
      with handle:
        for line_number, line in enumerate(handle, 1):
          if line.lstrip().startswith('{"type":"session"'):
            try:
              cwd = str(json.loads(line).get("cwd") or "")
            except ValueError:
              pass
            continue
          if '"usage"' not in line or '"assistant"' not in line:
            continue
          try:
            entry = json.loads(line)
          except ValueError:
            continue
          message = entry.get("message") if isinstance(entry.get("message"), dict) else {}
          if entry.get("type") not in ("message", "assistant"):
            continue
          if message.get("role") != "assistant":
            continue
          # Some CLIs name the folder once in the session header, some repeat
          # it on every line; whichever the line carries is used.
          if entry.get("cwd"):
            cwd = str(entry["cwd"])
          usage = message.get("usage") if isinstance(message.get("usage"), dict) else {}
          key = "%s:%s" % (path, entry.get("id") or entry.get("uuid") or line_number)
          if key in seen:
            continue
          input_tokens = number(pick(usage, "input", "inputTokens", "input_tokens"))
          output_tokens = number(pick(usage, "output", "outputTokens", "output_tokens"))
          cache_read = number(pick(usage, "cacheRead", "cache_read_input_tokens"))
          cache_write = number(pick(usage, "cacheWrite", "cache_creation_input_tokens"))
          total = input_tokens + output_tokens + cache_read + cache_write
          if total <= 0:
            total = number(usage.get("totalTokens"))
            if total <= 0:
              continue
            input_tokens = total
          seen.add(key)
          model = str(message.get("model") or "unknown")
          provider = str(message.get("provider") or "unknown")
          day = local_day_of(entry.get("timestamp") or message.get("timestamp"))
          cost = turn_cost(entry, message, usage)

          bucket = models.setdefault(
            model,
            {
              "inputTokens": 0,
              "outputTokens": 0,
              "cacheReadInputTokens": 0,
              "cacheCreationInputTokens": 0,
            },
          )
          bucket["inputTokens"] += input_tokens
          bucket["outputTokens"] += output_tokens
          bucket["cacheReadInputTokens"] += cache_read
          bucket["cacheCreationInputTokens"] += cache_write
          costs[model] = costs.get(model, 0.0) + cost

          for table, name in ((providers, provider), (projects, project_label(cwd, path))):
            row = table.setdefault(
              name, {"tokens": 0, "prompts": 0, "cost": 0.0, "sessions": set()}
            )
            row["tokens"] += total
            row["prompts"] += 1
            row["cost"] += cost
            row["sessions"].add(str(path))

          sessions.add(str(path))
          active_days.add(day)
          prompts += 1
          cost_total += cost
          if day in recent:
            # recentDays.messageCount is a token total despite the legacy
            # name, the same way Omarchy's own records spell it.
            recent[day]["messageCount"] += total
          if day == today:
            today_prompts += 1
            today_tokens += total
            today_cost += cost
            today_sessions.add(str(path))
            today_models[model] = today_models.get(model, 0) + total

  return {
    "todayPrompts": today_prompts,
    "todaySessions": len(today_sessions),
    "todayTotalTokens": today_tokens,
    "todayTokensByModel": today_models,
    "recentDays": [recent[day] for day in recent_dates],
    "modelUsage": models,
    "totalPrompts": prompts,
    "totalSessions": len(sessions),
    "activeDays": len(active_days),
    "activeDates": sorted(active_days),
    "todayCostUsd": round(today_cost, 6),
    "totalCostUsd": round(cost_total, 6),
    "costByModel": {model: round(value, 6) for model, value in costs.items()},
    "byProvider": sorted(
      (
        {
          "name": name,
          "tokens": row["tokens"],
          "prompts": row["prompts"],
          "sessions": len(row["sessions"]),
          "costUsd": round(row["cost"], 6),
        }
        for name, row in providers.items()
      ),
      key=lambda row: -row["tokens"],
    ),
    "byProject": sorted(
      (
        {
          "name": name,
          "tokens": row["tokens"],
          "prompts": row["prompts"],
          "sessions": len(row["sessions"]),
          "costUsd": round(row["cost"], 6),
        }
        for name, row in projects.items()
      ),
      key=lambda row: -row["tokens"],
    )[:12],
    "sessionFiles": files,
  }


# The agents whose tokens we count ourselves, off their own transcripts, so
# they need no login and no network. `write` marks the ones whose record is
# handed to Omarchy's panel as well (pi.json is ours to add; claude.json was
# `omarchy agent usage update`'s to write). This list doubles as the panel's
# allow list: without --others only these ids survive the merge, because every
# other record in that directory is somebody else's subscription. Claude Code
# came out on 2026-11-04, when it left this machine - its transcript dialect is
# still read above, so putting the entry back would count what is on disk.
LOCAL_AGENTS = [
  {"id": "pi", "name": "Pi", "roots": SESSION_ROOTS, "write": True},
]


def yuan(stats: dict[str, Any], rate: float) -> dict[str, Any]:
  """Add the yuan fields the island draws to a stats dict, in place.

  The transcripts speak dollars because that is what the endpoints bill in, and
  one rate converts the lot (--rate, adjustable in Settings > Addons > Agent
  usage).
  """
  stats["todayCostCny"] = round(stats["todayCostUsd"] * rate, 4)
  stats["totalCostCny"] = round(stats["totalCostUsd"] * rate, 4)
  stats["costByModelCny"] = {
    model: round(value * rate, 4) for model, value in (stats.get("costByModel") or {}).items()
  }
  for table in ("byProvider", "byProject"):
    for row in stats.get(table) or []:
      row["costCny"] = round(row["costUsd"] * rate, 4)
  return stats


def transcript_record(spec: dict[str, Any], stats: dict[str, Any]) -> dict[str, Any]:
  """A usage record in Omarchy's contract, from what the transcripts say."""
  return {
    "schemaVersion": 1,
    "id": spec["id"],
    "name": spec["name"],
    "updatedAt": dt.datetime.now(dt.timezone.utc).isoformat(),
    "ready": stats["totalPrompts"] > 0,
    "hasLocalStats": True,
    "scope": "cli",
    "tierLabel": "local sessions",
    "limits": [],
    "usageStatusText": "" if stats["totalPrompts"] else "No %s sessions yet" % spec["name"],
    "authHelpText": "",
    **stats,
  }


def main() -> int:
  parser = argparse.ArgumentParser()
  parser.add_argument("--print", dest="print_merged", action="store_true")
  parser.add_argument("--others", action="store_true")
  parser.add_argument("--rate", type=float, default=6.69)
  args = parser.parse_args()
  rate = args.rate if args.rate > 0 else 6.69

  scanned: dict[str, dict[str, Any]] = {}
  written: dict[str, Any] = {}
  for spec in LOCAL_AGENTS:
    stats = yuan(scan_sessions(spec["roots"]), rate)
    scanned[spec["id"]] = stats
    if not spec["write"]:
      continue
    # Omarchy's own contract, so its Agents panel gains the tab without either
    # side knowing about the other.
    written = transcript_record(spec, stats)
    target = usage_dir() / ("%s.json" % spec["id"])
    tmp = target.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(written, separators=(",", ":")), encoding="utf-8")
    tmp.replace(target)

  if not args.print_merged:
    print(json.dumps(written, separators=(",", ":")))
    return 0

  if args.others:
    # Omarchy's own collectors, so Claude, Codex, and Fireworks show up too.
    # Their limits come over the network, so this is off unless asked for, and
    # never gets to hang the view.
    try:
      subprocess.run(
        ["omarchy", "agent", "usage", "update"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=25,
        check=False,
      )
    except (OSError, subprocess.SubprocessError):
      pass

  # Omarchy's records first, keyed by agent id, then the transcript figures
  # laid over them: the session files are authoritative about tokens, the
  # collector output about rate limits and subscription state.
  found: dict[str, dict[str, Any]] = {}
  for path in sorted(usage_dir().glob("*.json")):
    try:
      data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
      continue
    if not isinstance(data, dict) or not data.get("id"):
      continue
    found[str(data["id"])] = data

  for spec in LOCAL_AGENTS:
    stats = scanned[spec["id"]]
    merged = dict(found.get(spec["id"]) or {})
    merged.setdefault("id", spec["id"])
    merged.setdefault("name", spec["name"])
    merged.update(stats)
    merged["updatedAt"] = dt.datetime.now(dt.timezone.utc).isoformat()
    if stats["totalPrompts"]:
      # Sessions on disk beat "Waiting for auth": Claude's subscription figures
      # need a login, its token counts do not.
      merged["ready"] = True
      merged["usageStatusText"] = ""
      if not merged.get("tierLabel"):
        merged["tierLabel"] = "local sessions"
    found[spec["id"]] = merged

  records = []
  for data in found.values():
    usage = data.get("modelUsage") or {}
    all_time = 0
    for bucket in usage.values():
      if not isinstance(bucket, dict):
        continue
      total = sum(number(bucket.get(key)) for key in (
        "inputTokens", "outputTokens", "cacheReadInputTokens", "cacheCreationInputTokens"))
      all_time += total or number(bucket.get("totalTokens"))
    if not all_time:
      all_time = sum(number(day.get("messageCount")) for day in data.get("recentDays") or [])
    records.append(
      {
        "id": str(data.get("id")),
        "name": str(data.get("name") or data.get("id")),
        "ready": bool(data.get("ready")),
        "tierLabel": str(data.get("tierLabel") or ""),
        "usageStatusText": str(data.get("usageStatusText") or ""),
        "authHelpText": str(data.get("authHelpText") or ""),
        "updatedAt": str(data.get("updatedAt") or ""),
        "todayPrompts": number(data.get("todayPrompts")),
        "todaySessions": number(data.get("todaySessions")),
        "todayTotalTokens": number(data.get("todayTotalTokens")),
        "todayCostUsd": money(data.get("todayCostUsd")),
        "totalCostUsd": money(data.get("totalCostUsd")),
        "todayCostCny": money(data.get("todayCostCny")),
        "totalCostCny": money(data.get("totalCostCny")),
        "recentDays": [
          {"date": str(day.get("date") or ""), "tokens": number(day.get("messageCount"))}
          for day in data.get("recentDays") or []
          if isinstance(day, dict)
        ],
        "models": sorted(
          (
            {
              "name": str(model),
              "tokens": sum(number(bucket.get(key)) for key in (
                "inputTokens", "outputTokens", "cacheReadInputTokens",
                "cacheCreationInputTokens")) or number(bucket.get("totalTokens")),
              "inputTokens": number(bucket.get("inputTokens")),
              "outputTokens": number(bucket.get("outputTokens")),
              "cacheReadTokens": number(bucket.get("cacheReadInputTokens")),
              "cacheWriteTokens": number(bucket.get("cacheCreationInputTokens")),
              "costUsd": money((data.get("costByModel") or {}).get(model)),
              "costCny": money((data.get("costByModelCny") or {}).get(model)),
            }
            for model, bucket in usage.items()
            if isinstance(bucket, dict)
          ),
          key=lambda row: -row["tokens"],
        )[:10],
        # No byProvider / byProject here on purpose: the view draws one total
        # per agent, so the endpoint and the folder would be two more rows to
        # read for nothing. They stay in the records Omarchy's panel uses.
        "limits": [
          {
            "label": str(limit.get("label") or "Limit"),
            "percent": money(limit.get("percent")),
            "resetsAt": str(limit.get("resetsAt") or ""),
          }
          for limit in data.get("limits") or []
          if isinstance(limit, dict)
        ],
        "totalPrompts": number(data.get("totalPrompts")),
        "totalSessions": number(data.get("totalSessions")),
        "activeDays": number(data.get("activeDays")),
        "allTimeTokens": all_time,
      }
    )
  if not args.others:
    # Pi is the only one whose tokens we can count from its own transcripts.
    # Everything else is another tool's subscription, and its collector only
    # speaks for itself: with nothing signed in, those tabs are empty noise.
    # --others brings them back.
    counted = {str(spec["id"]) for spec in LOCAL_AGENTS}
    records = [own for own in records if own["id"] in counted]
  records.sort(key=lambda row: (-row["allTimeTokens"], row["name"]))
  print(json.dumps({"generatedAt": dt.datetime.now().isoformat(), "agents": records},
                   separators=(",", ":")))
  return 0


if __name__ == "__main__":
  sys.exit(main())
