"""Arithmetic and rendering for /v-plan-test. Called through bin/plan-test.sh.

Subcommands (every path may be relative to the current directory):
  render   <run.toml> [--stage game|scenarios|round] [--out DIR]
                                    fill every prompt the stage needs (default round); exit 1 on an
                                    unresolved slot or a missing file
  precheck <run.toml>               list owner answer ids that no plan file cites; exit 1 if any
  count    <file.md>                count rows of the first table by its severity and verdict columns
  estimate <matched.md> --finders N [--json OUT]
                                    capture-recapture: jackknife Mh orders 1 and 2, Chapman per pair
  page     <run.toml>               build <run>/page/index.html from data.json and estimate.json

Exit codes: 0 ok, 1 the check found something, 2 usage or unreadable input.
"""
import itertools
import json
import math
import pathlib
import re
import sys

try:
    import tomllib
except ModuleNotFoundError:  # Python < 3.11
    tomllib = None

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROMPTS = ROOT / "prompts" / "plan-test"
PAGE_TEMPLATE = ROOT / "templates" / "plan-test" / "page.html"
SLOT = re.compile(r"\{\{\s*([a-zA-Z0-9_.]+)(?:\|(lines|inline))?\s*\}\}")
METHODS = ["model_checker", "stpa", "fmea", "assumptions", "red_team"]


def die(msg, code=2):
    print(msg, file=sys.stderr)
    sys.exit(code)


def load_toml(path):
    if tomllib is None:
        die("python 3.11 or newer is required (tomllib)")
    try:
        return tomllib.loads(pathlib.Path(path).read_text(encoding="utf-8"))
    except (OSError, tomllib.TOMLDecodeError) as e:
        die(f"cannot read {path}: {e}")


def find_project_config(run_path, run):
    if run.get("project_config"):
        p = pathlib.Path(run["project_config"]).expanduser()
        return p if p.is_absolute() else (run_path.parent / p).resolve()
    for d in run_path.resolve().parents:
        if (d / "plan-test.toml").is_file():
            return d / "plan-test.toml"
    die(f"no plan-test.toml above {run_path}; set project_config in the run file")


def vault_path(vault, p):
    p = pathlib.Path(str(p)).expanduser()
    return p if p.is_absolute() else vault / p


def load(run_file):
    run_path = pathlib.Path(run_file).resolve()
    run = load_toml(run_path)
    proj_path = find_project_config(run_path, run)
    proj = load_toml(proj_path)
    vault = pathlib.Path(proj.get("vault", proj_path.parent)).expanduser()
    return run_path, run, proj_path, proj, vault


def bullets(items):
    return "\n".join(f"- {i}" for i in items)


def context(run_path, run, proj, vault):
    """Flatten both config files into the slot names the templates use."""
    own = proj.get("owner", {})
    sysd = proj.get("system", {})
    sev = proj.get("severity", {})
    rdy = proj.get("readiness", {})
    page = proj.get("page", {})
    meth = proj.get("methods", {})
    rd = run_path.parent
    raw = rd / "raw"
    ctx = {
        "owner.name": own.get("name"),
        "owner.rules_outrank": own.get("rules_outrank", "they outrank the plan; a plan line contradicting them is a defect"),
        "system.name": sysd.get("name"),
        "system.summary": sysd.get("summary"),
        "system.reference_files": bullets(f"`{vault_path(vault, f)}`" for f in sysd.get("reference_files", [])) or "- none",
        "run.dir": str(rd),
        "run.raw": str(raw),
        "run.brief": str(raw / "brief.md"),
        "run.topic": run.get("topic"),
        "run.end_state": run.get("end_state"),
        "run.plan_files": bullets(f"`{vault_path(vault, f)}`" for f in run.get("plan_files", [])) or None,
        "run.referenced_files": bullets(f"`{vault_path(vault, f)}`" for f in run.get("referenced_files", [])) or "- none",
        "run.scenarios_file": str(vault_path(vault, run["scenarios_file"])) if run.get("scenarios_file") else None,
        "run.scenarios": ", ".join(run.get("scenarios", [])) or None,
        "run.answer_prefix": run.get("answer_prefix"),
        "run.forbidden_reads": bullets(f"`{vault_path(vault, f)}`" for f in run.get("forbidden_reads", [])) or "- none",
        "finders.count": str(len(run.get("finders", []))),
        "severity.values": ", ".join(f"`{v['name']}`" for v in sev.get("values", [])) or None,
        "severity.list": bullets(f"`{v['name']}` — {v['means']}" for v in sev.get("values", [])) or None,
        "severity.majors": ", ".join(f"`{v['name']}`" for v in sev.get("values", [])[: sev.get("majors", 0)]) or None,
        "readiness.remaining_max": str(rdy.get("remaining_max", 3)),
        "readiness.upper_max": str(rdy.get("upper_max", 8)),
        "page.blank_means": page.get("blank_means", "agree"),
        "owner.dislikes": own.get("dislikes"),
    }
    rec = own.get("record", [])
    ctx["owner.record"] = bullets(f"`{r['key']}` = `{vault_path(vault, r['path'])}` — {r.get('what', '')}".rstrip(" —") for r in rec) or None
    ctx["owner.record_keys"] = ", ".join(r["key"] for r in rec) or None
    ans = own.get("answer_files", [])
    ctx["owner.answer_files"] = bullets(f"`{a['prefix']}` = `{vault_path(vault, a['path'])}`" for a in ans) or "- none yet"
    ctx["owner.search_commands"] = bullets(f"`{c}`" for c in own.get("search_commands", [])) or "- none"
    ctx["owner.persona_sources"] = bullets(f"`{vault_path(vault, p)}`" for p in own.get("persona_sources", [])) or None
    ctx["owner.tracker"] = own.get("tracker", "the owner's tracker")
    ctx["owner.past_failures"] = bullets(f"`{vault_path(vault, p)}`" for p in own.get("past_failures", [])) or "- none"
    ctx["methods.classes"] = ", ".join(meth.get("classes", ["owner-flow", "real-work", "interleaving", "stale-belief", "component-failure", "assumption", "misuse", "cost"]))
    mc = meth.get("model_checker", {})
    ctx["methods.model_checker.actions"] = mc.get("actions")
    ctx["methods.model_checker.invariants"] = bullets(mc.get("invariants", [])) or None
    st = meth.get("stpa", {})
    ctx["methods.stpa.losses"] = ", ".join(st.get("losses", [])) or None
    ctx["methods.stpa.controllers"] = ", ".join(st.get("controllers", [])) or None
    fm = meth.get("fmea", {})
    ctx["methods.fmea.components_hint"] = fm.get("components_hint", "every component the plan builds by its end state")
    ka = meth.get("assumptions", {})
    ctx["methods.assumptions.areas"] = ", ".join(ka.get("areas", [])) or None
    rt = meth.get("red_team", {})
    ctx["methods.red_team.cases"] = bullets(rt.get("cases", [])) or None
    ctx["methods.red_team.setting"] = rt.get("setting", "a one-person setup with a private tracker and a few public inputs")
    ctx["framework.research"] = str(ROOT / "vault" / "research" / "plan-testing-methods.md")
    sc = proj.get("scenarios", {})
    ctx["scenarios.count"] = str(sc.get("count", "12–16"))
    ctx["scenarios.persona_rules"] = str(sc.get("persona_rules", "15–20"))
    ctx["scenarios.span"] = sc.get("span", "the owner's next two weeks")
    ctx["scenarios.mix"] = ", ".join(sc.get("mix", [])) or None
    ctx["run.density_sections"] = ", ".join(run.get("density_sections", [])) or None
    return ctx


def fill(text, ctx, extra, where, missing):
    def sub(m):
        key, mode = m.group(1), m.group(2)
        val = extra.get(key, ctx.get(key))
        if val is None or val == "":
            missing.append(f"{where}: {{{{{key}}}}}")
            return m.group(0)
        if isinstance(val, list):
            val = bullets(val) if mode == "lines" else ", ".join(map(str, val))
        return str(val)
    # A slot value may name another slot (val.inputs names run.dir), so fill twice.
    return SLOT.sub(sub, SLOT.sub(sub, text))


def enabled_methods(run, proj):
    want = run.get("methods", METHODS)
    out = [m for m in want if m in METHODS]
    if "red_team" in out and not proj.get("methods", {}).get("red_team", {}).get("public_inputs", False):
        out.remove("red_team")
    return out


GAME_PASSES = [
    {"id": "flows", "prefix": "T", "name": "the owner's flows",
     "walk": "every flow the owner runs, end to end, from the first input to done."},
    {"id": "failures", "prefix": "F", "name": "failures mid-flow",
     "walk": "each flow again, with one failure injected at each step: a crash, an outage, a limit, a bad input."},
    {"id": "operations", "prefix": "O", "name": "operations at any time",
     "walk": "what the owner does at any moment: pause, resume, cancel, reboot, fix a bug in the system, change config."},
]
GAME_CRITICS = [
    {"id": "owner", "name": "owner", "checks": "each line against the owner's rules and answers: contradictions, missing answers, added protection, a second ask."},
    {"id": "dependency", "name": "dependency and real run", "checks": "each proof uses only parts built by then; no proof can pass without the new part; every proof names its trigger, place, pass and rollback."},
    {"id": "engine", "name": "engine expert", "checks": "each build item that the engine or service the plan depends on already provides; designs that fight it; its limits the plan ignores. Read the reference files."},
    {"id": "journeys", "name": "operator journeys", "checks": "replay every game item against the revised plan, step by step; a step with no handler is a finding."},
    {"id": "estimator", "name": "blind estimator", "checks": "estimate cost and duration from the plan's scope and the owner's real session and git history, without reading the plan's own estimate; give P50 and P80."},
]


def jobs(run, proj, stage="round"):
    """(template, output name, extra slots) for every prompt one stage sends."""
    out = [("brief.md", "brief.md", {})]
    if stage == "scenarios":
        return [("scenario-writer.md", "scenario-writer.md", {})]
    if stage == "game":
        game = proj.get("game", {})
        for gp in game.get("passes", GAME_PASSES):
            out.append(("game-pass.md", f"game-{gp['id']}.md", {f"pass.{k}": v for k, v in gp.items()}))
        ids = [gp["id"] for gp in game.get("passes", GAME_PASSES)]
        out.append(("false-positive.md", "false-positive-game.md", {
            "fp.inputs": ", ".join(f"`game-{i}.md`" for i in ids), "fp.out": "verified-game.md", "fp.kind": "game"}))
        out.append(("validation.md", "validation-game.md", {
            "val.inputs": "`{{run.dir}}/verified-game.md`",
            "val.items": "every confirmed item", "val.out": "validated-game.md"}))
        for c in game.get("critics", GAME_CRITICS):
            out.append(("game-critic.md", f"critic-{c['id']}.md", {f"critic.{k}": v for k, v in c.items()}))
        return out
    for i, f in enumerate(run.get("finders", []), 1):
        out.append(("finder.md", f"finder-{i}.md", {
            "finder.n": str(i), "finder.model": f.get("model"), "finder.role": f.get("role"),
            "finder.verb": f.get("verb"), "finder.focus": f.get("focus")}))
    files = {"model_checker": ["model-checker.md"], "stpa": ["stpa.md"], "fmea": ["fmea.md"],
             "assumptions": ["assumptions-author.md", "assumptions-tagger.md"],
             "red_team": ["red-team.md", "blue-team.md"]}
    for m in enabled_methods(run, proj):
        for t in files[m]:
            out.append((t, t, {}))
    n = len(run.get("finders", []))
    out.append(("false-positive.md", "false-positive-finders.md", {
        "fp.inputs": ", ".join(f"`finder-{i}.md`" for i in range(1, n + 1)), "fp.out": "verified-finders.md",
        "fp.kind": "finder"}))
    mfiles = {"model_checker": "method-model-checker.md", "stpa": "method-stpa.md", "fmea": "method-fmea.md",
              "assumptions": "method-assumptions.md", "red_team": "method-redteam.md"}
    em = enabled_methods(run, proj)
    if em:
        out.append(("false-positive.md", "false-positive-methods.md", {
            "fp.inputs": ", ".join(f"`{mfiles[m]}`" for m in em), "fp.out": "verified-methods.md",
            "fp.kind": "method"}))
    if run.get("density_sections"):
        out.append(("density.md", "density.md", {}))
    out += [("matcher.md", "matcher.md", {}), ("validation.md", "validation.md", {
        "val.inputs": "`{{run.dir}}/matched.md`, and `{{run.dir}}/matched-methods.md` when it exists",
        "val.items": "every cluster and every confirmed non-major finding", "val.out": "validated.md"}),
            ("page-writer.md", "page-writer.md", {})]
    if em:
        out.insert(-2, ("mapper.md", "mapper.md", {}))
    return out


def cmd_render(args):
    if not args:
        die("usage: plan-test.sh render <run.toml> [--stage game|scenarios|round] [--out DIR]")
    run_path, run, proj_path, proj, vault = load(args[0])
    stage = args[args.index("--stage") + 1] if "--stage" in args else "round"
    if stage not in ("game", "scenarios", "round"):
        die(f"unknown stage {stage}")
    out = pathlib.Path(args[args.index("--out") + 1]) if "--out" in args else run_path.parent / "raw" / "prompts"
    ctx = context(run_path, run, proj, vault)
    missing, written = [], []
    for tmpl, name, extra in jobs(run, proj, stage):
        src = PROMPTS / tmpl
        if not src.is_file():
            die(f"missing template {src}")
        text = fill(src.read_text(encoding="utf-8"), ctx, extra, name, missing)
        written.append((name, text))
    for f in run.get("plan_files", []) + run.get("referenced_files", []):
        if not vault_path(vault, f).exists():
            missing.append(f"run file: {vault_path(vault, f)} does not exist")
    for r in proj.get("owner", {}).get("record", []):
        if not vault_path(vault, r["path"]).exists():
            missing.append(f"owner record {r['key']}: {vault_path(vault, r['path'])} does not exist")
    if missing:
        print("unresolved:")
        print("\n".join(f"  {m}" for m in dict.fromkeys(missing)))
        sys.exit(1)
    out.mkdir(parents=True, exist_ok=True)
    for name, text in written:
        (out / name).write_text(text, encoding="utf-8")
    print(f"rendered {len(written)} prompts for stage {stage} to {out}")
    if "brief.md" in dict(written) and "--out" not in args:
        brief = run_path.parent / "raw" / "brief.md"
        brief.write_text(dict(written)["brief.md"], encoding="utf-8")
        print(f"brief: {brief}")
    if stage == "round":
        print("methods: " + (", ".join(enabled_methods(run, proj)) or "none"))


def cmd_precheck(args):
    if not args:
        die("usage: plan-test.sh precheck <run.toml>")
    run_path, run, proj_path, proj, vault = load(args[0])
    plan_text = ""
    for f in run.get("plan_files", []):
        p = vault_path(vault, f)
        try:
            plan_text += p.read_text(encoding="utf-8") + "\n"
        except OSError as e:
            die(f"cannot read plan file {p}: {e}")
    total, unreached = 0, []
    for a in proj.get("owner", {}).get("answer_files", []):
        p = vault_path(vault, a["path"])
        try:
            lines = p.read_text(encoding="utf-8").splitlines()
        except OSError as e:
            die(f"cannot read answer file {p}: {e}")
        idre = re.compile(a.get("id_pattern", r"(?=\S*[A-Za-z])(?=\S*\d)[A-Za-z0-9][A-Za-z0-9_.-]*"))
        skip = [s.lower() for s in a.get("no_change_when", [])]
        seen = set()
        for ln in lines:
            if not ln.startswith("|"):
                continue
            cells = [c.strip() for c in ln.strip().strip("|").split("|")]
            first = cells[0].replace(a["prefix"], "").strip()
            m = idre.fullmatch(first.split(" ")[0]) if first else None
            if not m or m.group(0) in seen:
                continue
            ident = m.group(0)
            seen.add(ident)
            total += 1
            low = ln.lower()
            if any(s in low for s in skip):
                continue
            cite = re.compile(rf"\b{re.escape(a['prefix'])}\s+(?:[A-Z0-9-]+,\s*)*{re.escape(ident)}\b")
            if not cite.search(plan_text):
                unreached.append((a["prefix"], ident, ln[:140]))
    print(f"answer ids read: {total}; not cited by any plan file: {len(unreached)}")
    for pre, ident, ln in unreached:
        print(f"  {pre} {ident}: {ln}")
    sys.exit(1 if unreached else 0)


def first_table(path):
    rows, header = [], None
    for ln in pathlib.Path(path).read_text(encoding="utf-8").splitlines():
        if not ln.startswith("|"):
            if header is not None and rows:
                break
            continue
        cells = [c.strip() for c in ln.strip().strip("|").split("|")]
        if header is None:
            header = [c.lower() for c in cells]
        elif all(set(c) <= set("-: ") for c in cells):
            continue
        else:
            rows.append(cells)
    return header or [], rows


def cmd_count(args):
    if not args:
        die("usage: plan-test.sh count <file.md>")
    try:
        header, rows = first_table(args[0])
    except OSError as e:
        die(f"cannot read {args[0]}: {e}")
    print(f"rows: {len(rows)}")
    for col in ("verdict", "severity", "drop reason", "weak"):
        idx = next((i for i, h in enumerate(header) if h.startswith(col)), None)
        if idx is None:
            continue
        counts = {}
        for r in rows:
            v = r[idx] if idx < len(r) else ""
            counts[v or "(blank)"] = counts.get(v or "(blank)", 0) + 1
        print(f"{col}: " + "; ".join(f"{k} {v}" for k, v in sorted(counts.items())))


def estimate(rows, t):
    S = len(rows)
    f = {j: sum(1 for s in rows if len(s) == j) for j in range(1, t + 1)}
    n = {i: sum(1 for s in rows if i in s) for i in range(1, t + 1)}
    unique = {i: sum(1 for s in rows if s == {i}) for i in range(1, t + 1)}
    N1 = S + f[1] * (t - 1) / t
    g = {}
    for i in range(1, t + 1):
        g[unique[i]] = g.get(unique[i], 0) + 1
    var1 = (t - 1) / t * (sum(j * j * c for j, c in g.items()) - f[1] ** 2 / t)
    N2 = S + f[1] * (2 * t - 3) / t - (f[2] * (t - 2) ** 2 / (t * (t - 1)) if t > 1 else 0)
    T = N1 - S
    if T <= 0 or var1 <= 0:
        lo, hi = S, N1
    else:
        C = math.exp(1.96 * math.sqrt(math.log(1 + var1 / T ** 2)))
        lo, hi = S + T / C, S + T * C
    pairs = []
    for a, b in itertools.combinations(range(1, t + 1), 2):
        k = sum(1 for s in rows if a in s and b in s)
        Nc = (n[a] + 1) * (n[b] + 1) / (k + 1) - 1
        var = (n[a] + 1) * (n[b] + 1) * (n[a] - k) * (n[b] - k) / ((k + 1) ** 2 * (k + 2))
        pairs.append({"pair": f"{a}-{b}", "n1": n[a], "n2": n[b], "k": k, "N": round(Nc, 1),
                      "remaining": round(Nc - S, 1), "se": round(math.sqrt(max(var, 0)), 1)})
    return {"S": S, "t": t, "caught_by": [f[j] for j in range(1, t + 1)], "per_finder": n, "unique": unique,
            "N1": round(N1, 1), "remaining": round(N1 - S, 1), "se": round(math.sqrt(max(var1, 0)), 1),
            "lo": round(lo - S, 1), "hi": round(hi - S, 1), "N2": round(N2, 1), "remaining2": round(N2 - S, 1),
            "pairs": pairs}


def cmd_estimate(args):
    if not args or "--finders" not in args:
        die("usage: plan-test.sh estimate <matched.md> --finders N [--json OUT]")
    t = int(args[args.index("--finders") + 1])
    if t < 2:
        die("capture-recapture needs at least 2 finders on the same scope")
    rows = []
    try:
        header, table = first_table(args[0])
    except OSError as e:
        die(f"cannot read {args[0]}: {e}")
    col = next((i for i, h in enumerate(header) if h.startswith("finders")), None)
    if col is None:
        die(f"{args[0]}: the first table has no 'finders' column")
    for r in table:
        found = frozenset(int(x) for x in re.findall(r"\d+", r[col]) if 1 <= int(x) <= t)
        if found:
            rows.append(found)
    e = estimate(rows, t)
    print(f"clusters found S={e['S']}; caught by exactly 1..{t} finders: {e['caught_by']}")
    print(f"per finder n: {e['per_finder']}; unique per finder: {e['unique']}")
    print(f"jackknife Mh order 1: N={e['N1']}, remaining={e['remaining']}, SE={e['se']}, 95% range remaining {e['lo']}-{e['hi']}")
    print(f"jackknife Mh order 2: N={e['N2']}, remaining={e['remaining2']}")
    for p in e["pairs"]:
        print(f"  Chapman {p['pair']}: n1={p['n1']} n2={p['n2']} k={p['k']} N={p['N']} remaining={p['remaining']} SE={p['se']}")
    if t < 4:
        print("warning: fewer than 4 finders; published estimators fall too low")
    if "--json" in args:
        pathlib.Path(args[args.index("--json") + 1]).write_text(json.dumps(e, indent=1), encoding="utf-8")


def cmd_page(args):
    if not args:
        die("usage: plan-test.sh page <run.toml>")
    run_path, run, proj_path, proj, vault = load(args[0])
    pdir = run_path.parent / "page"
    try:
        data = json.loads((pdir / "data.json").read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as e:
        die(f"cannot read {pdir / 'data.json'}: {e}")
    head = data.setdefault("head", {})
    for k in ("title", "lead", "how"):
        if not head.get(k):
            die(f"data.json head.{k} is empty; the page writer fills it")
    rdy = proj.get("readiness", {})
    rmax, umax = rdy.get("remaining_max", 3), rdy.get("upper_max", 8)
    est_file = run_path.parent / "raw" / "estimate.json"
    if est_file.is_file():
        e = json.loads(est_file.read_text(encoding="utf-8"))
        head.setdefault("est", [
            {"v": str(e["S"]), "l": "serious defects the finders found and confirmed"},
            {"v": f"≈{e['remaining']:g}", "l": f"still hidden after the finders (range {e['lo']:g}–{e['hi']:g})", "r": True},
            {"v": f"≤{rmax}", "l": "the level at which the plan counts as ready"}])
        head.setdefault("meter", {"max": max(e["hi"], umax) * 1.1, "rows": [
            {"l": "Still hidden (estimate)", "lo": e["lo"], "hi": e["hi"], "c": "#e8251a", "t": f"{e['lo']:g}–{e['hi']:g}"},
            {"l": "Ready when", "lo": 0, "hi": umax, "c": "#4ccf86", "t": f"≤{rmax}, at most {umax}"}]})
    head.setdefault("est", [])
    head.setdefault("meter", {"max": 1, "rows": []})
    head.setdefault("note", "")
    sev = [v["name"] for v in proj.get("severity", {}).get("values", [])]
    data["sev"] = sev
    data["groups"] = proj.get("page", {}).get("groups", ["To decide", "Already decided by you", "Dropped"])
    bad = [i.get("id") for i in data.get("items", []) if i.get("sev") and i["sev"] not in sev]
    if bad:
        die(f"items with a severity outside the scale: {', '.join(map(str, bad))}", 1)
    html = PAGE_TEMPLATE.read_text(encoding="utf-8")
    blob = json.dumps(data, ensure_ascii=False).replace("<", "\\u003c")
    html = html.replace("__DATA__", blob).replace("__TITLE__", head["title"].replace("<", "&lt;"))
    (pdir / "index.html").write_text(html, encoding="utf-8")
    items = data.get("items", [])
    c = {s: sum(1 for i in items if i.get("status") == s) for s in ("confirmed", "decided", "dropped")}
    print(f"wrote {pdir / 'index.html'}: items {len(items)}: confirmed {c['confirmed']}, decided {c['decided']}, dropped {c['dropped']}")


def main():
    if len(sys.argv) < 2:
        die(__doc__)
    cmd, args = sys.argv[1], sys.argv[2:]
    fn = {"render": cmd_render, "precheck": cmd_precheck, "count": cmd_count,
          "estimate": cmd_estimate, "page": cmd_page}.get(cmd)
    if fn is None:
        die(__doc__)
    fn(args)


if __name__ == "__main__":
    main()
