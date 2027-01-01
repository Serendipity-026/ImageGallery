"""Reproducible Swift inventory. Lexical candidates require review, not automatic removal."""
import argparse
import hashlib
from collections import Counter, defaultdict
from datetime import date
from pathlib import Path
import re
import json
import sys

ROOT = Path(__file__).resolve().parents[1]
DECL = re.compile(r'^(?:(?:final|public|private|internal|nonisolated|indirect|fileprivate|open)\s+)*(?:class|actor|struct|protocol|enum|extension)\s+([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*)', re.M)
FUNC = re.compile(r'\bfunc\s+(\w+)\s*(?:<[^>]+>)?\(')
COMMENTS = re.compile(r'//[^\n]*|/\*.*?\*/|""".*?"""|"(?:\\.|[^"\\])*"', re.S)


# Guard lower layers against new references to orchestration and view types.
# Existing exceptions are inventoried separately, never inferred at check time.
GUARDED = {
    "Core": {"App", "Features", "Presentation", "Scenes", "UI"},
    "Data": {"App", "Features", "Presentation", "Scenes", "UI"},
    "Domain": {"App", "Features", "Presentation", "Scenes", "Services", "UI"},
    "Presentation": {"App", "Features", "Scenes", "UI"},
    "Services": {"App", "Features", "Presentation", "Scenes", "UI"},
    "UI": {"App", "Features", "Presentation", "Scenes", "Services"},
}
STRICT = {"Core -> Presentation", "Services -> Presentation", "UI -> Presentation"}
EXCEPTIONS = Path(__file__).with_name("layer-exceptions.json")
EXCEPTION_METADATA = Path(__file__).with_name("layer-exception-metadata.json")


def boundary_changes(edges, allowed):
    guarded = {f"{layer} -> {target}" for layer, targets in GUARDED.items() for target in targets}
    if set(allowed) - (guarded - STRICT):
        raise ValueError("invalid layer exception, check strict and unguarded edges")
    current = {(edge, name) for edge in guarded for name in edges.get(edge, [])}
    known = {(edge, name) for edge, names in allowed.items() for name in names}
    return sorted(current - known), sorted(known - current)


def check_exception_metadata(allowed, metadata, today=None):
    """Every exception edge must name an owner, a reason and a future review date."""
    today = today or date.today()
    failures = []
    for edge in sorted(allowed):
        entry = metadata.get(edge)
        if not isinstance(entry, dict):
            failures.append(f"missing exception metadata: {edge}")
            continue
        for field in ("owner", "reason"):
            if not isinstance(entry.get(field), str) or not entry[field].strip():
                failures.append(f"exception metadata missing {field}: {edge}")
        review_by = entry.get("reviewBy")
        try:
            review_date = date.fromisoformat(review_by)
        except (TypeError, ValueError):
            failures.append(f"exception metadata has invalid reviewBy: {edge}")
            continue
        if review_date < today:
            failures.append(f"exception review overdue ({review_by}): {edge}")
    for edge in sorted(set(metadata) - set(allowed)):
        failures.append(f"stale exception metadata: {edge}")
    return failures


def measure(root, top_types=25):
    app = root / 'ImageGallery'
    sources = {}
    declarations = defaultdict(set)
    types = defaultdict(Counter)
    functions = []
    blocks = defaultdict(set)
    for path in sorted(app.rglob('*.swift')):
        name = str(path.relative_to(app))
        text = path.read_text()
        code = COMMENTS.sub(lambda m: '\n' * m[0].count('\n'), text)
        lines = code.splitlines()
        sources[name] = (code, len(text.splitlines()))
        layer = name.split('/')[0]
        matches = list(DECL.finditer(code))
        for i, match in enumerate(matches):
            symbol = match[1]
            if not re.search(r'\bextension\s', match[0]):
                declarations[symbol].add(layer)
            part = code[match.start():matches[i+1].start() if i+1 < len(matches) else len(code)]
            types[symbol].update(lines=len(part.splitlines()), parts=1,
                                 functions=len(FUNC.findall(part)),
                                 variables=len(re.findall(r'^    (?=\S)(?:[^\n{]*? )?(?:var|let) \w+', part, re.M)),
                                 declared=not re.search(r'\bextension\s', match[0]))
        normalized = [(i+1, line.strip()) for i, line in enumerate(lines) if len(line.strip()) > 2]
        for i in range(len(normalized)-7):
            block = tuple(t for _, t in normalized[i:i+8])
            if sum(map(len, block)) >= 220:
                blocks[block].add((name, normalized[i][0]))
        for i, line in enumerate(lines):
            m = FUNC.search(line)
            if not m:
                continue
            depth = nesting = branches = 0
            for j in range(i, len(lines)):
                if j > i and depth == 0 and FUNC.search(lines[j]):
                    break
                depth += lines[j].count('{') - lines[j].count('}')
                nesting = max(nesting, depth)
                branches += len(re.findall(r'\b(?:if|guard|case|for|while|catch)\b', lines[j]))
                if nesting and depth <= 0:
                    signature = ' '.join(lines[i:j+1]).split('{', 1)[0]
                    parameters = len(re.findall(r'\b\w+\s*:', signature))
                    functions.append(dict(parameters=parameters, path=name, method=m[1], line=i+1, lines=j-i+1,
                                          branches=branches, depth=nesting))
                    break
                if depth < 0 or (not nesting and j-i > 8):
                    break
    edges = defaultdict(set)
    for name, (code, _) in sources.items():
        layer = name.split('/')[0]
        for word in set(re.findall(r'\b[A-Z]\w+\b',code)):
            owners = declarations.get(word, set())
            if len(owners) == 1 and layer not in owners:
                edges[layer+' -> '+next(iter(owners))].add(word)
    duplicate = {
        hashlib.sha256("\n".join(block).encode()).hexdigest(): sorted(locations)
        for block, locations in blocks.items() if len({name for name, _ in locations}) > 1
    }
    return dict(files=len(sources), lines=sum(n for _,n in sources.values()),
                layers=Counter(p.split('/')[0] for p in sources),
                over400={p:n for p,(_,n) in sources.items() if n>400},
                types=dict(sorted(types.items(), key=lambda x: -x[1]['lines'])[
                    :top_types if top_types is not None else None]),
                edges={k:sorted(v) for k,v in sorted(edges.items())},
                functions=sorted([f for f in functions if f['lines']>60 or f['depth']>4 or f['branches']>10 or f['parameters']>6],
                                 key=lambda f:-f['branches']),
                duplicate_windows=list(duplicate.values()), duplicate_ids=list(duplicate))


def compare(before, after):
    """Identify candidates by content or location independent of line offsets."""
    def summary(data):
        return dict(files=data["files"], lines=data["lines"], over400=len(data["over400"]),
                    functions=len(data["functions"]), duplicate_windows=len(data["duplicate_windows"]))

    def difference(old, new):
        def candidates(data):
            return Counter((f["path"], f["method"], f["lines"], f["branches"], f["depth"], f["parameters"])
                           for f in data["functions"])
        return dict(
            functions=sorted((candidates(new) - candidates(old)).elements()),
            over400=sorted(set(new["over400"]) - set(old["over400"])),
            duplicate_windows=[locations for key, locations in zip(new["duplicate_ids"], new["duplicate_windows"])
                               if key not in old["duplicate_ids"]],
        )

    if not before["files"] or not after["files"]:
        raise ValueError("comparison requires two nonempty application source trees")
    return dict(before=summary(before), after=summary(after),
                added=difference(before, after), removed=difference(after, before))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--check', action='store_true', help='guard reviewed layer boundaries')
    mode.add_argument('--compare-root', type=Path, help='compare with an independent baseline checkout')
    args = parser.parse_args()
    data = measure(args.root)
    if args.compare_root:
        baseline = measure(args.compare_root)
        if not baseline["files"] or not data["files"]:
            parser.error("comparison requires two nonempty application source trees")
        print(json.dumps(compare(baseline, data), ensure_ascii=False, indent=2))
    elif args.check:
        allowed = json.loads(EXCEPTIONS.read_text())
        added, retired = boundary_changes(data["edges"], allowed)
        for edge, symbol in added:
            print(f"new dependency: {edge}: {symbol}", file=sys.stderr)
        for edge, symbol in retired:
            print(f"remove stale exception: {edge}: {symbol}", file=sys.stderr)
        metadata_failures = check_exception_metadata(allowed, json.loads(EXCEPTION_METADATA.read_text()))
        for message in metadata_failures:
            print(message, file=sys.stderr)
        if not data["files"] or added or retired or metadata_failures:
            sys.exit(1)
        symbols = sum(len(names) for names in allowed.values())
        reviews = [entry["reviewBy"] for entry in json.loads(EXCEPTION_METADATA.read_text()).values()]
        review_note = f"next review {min(reviews)}" if reviews else "none registered"
        print(f"Layer boundary check passed for {data['files']} files "
              f"(exceptions: {len(allowed)} edges / {symbols} symbols, {review_note})")
    else:
        print(json.dumps(data, ensure_ascii=False, indent=2))
