"""Reproducible Swift inventory. Lexical candidates require review, not automatic removal."""
import argparse
from collections import Counter, defaultdict
from pathlib import Path
import re
import json
import sys

ROOT = Path(__file__).resolve().parents[1]
DECL = re.compile(r'^(?:(?:final|public|private|internal|nonisolated|indirect|fileprivate|open)\s+)*(?:class|actor|struct|protocol|enum|extension)\s+([A-Za-z_]\w*)', re.M)
FUNC = re.compile(r'\bfunc\s+(\w+)\s*(?:<[^>]+>)?\(')
COMMENTS = re.compile(r'//[^\n]*|/\*.*?\*/|""".*?"""|"(?:\\.|[^"\\])*"', re.S)


def measure(root):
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
                                 variables=len(re.findall(r'^    (?=\S)(?:[^\n{]*? )?(?:var|let) \w+', part, re.M)))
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
    duplicate = [sorted(v) for v in blocks.values() if len({name for name,_ in v})>1]
    return dict(files=len(sources), lines=sum(n for _,n in sources.values()),
                layers=Counter(p.split('/')[0] for p in sources),
                over400={p:n for p,(_,n) in sources.items() if n>400},
                types=dict(sorted(types.items(),key=lambda x:-x[1]['lines'])[:25]),
                edges={k:sorted(v) for k,v in sorted(edges.items())},
                functions=sorted([f for f in functions if f['lines']>60 or f['depth']>4 or f['branches']>10 or f['parameters']>6],
                                 key=lambda f:-f['branches']),
                duplicate_windows=duplicate)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--check', action='store_true', help='guard reviewed Presentation boundaries')
    args = parser.parse_args()
    data = measure(args.root)
    if not args.check:
        print(json.dumps(data, ensure_ascii=False, indent=2))
    else:
        violations = {k: v for k, v in data["edges"].items() if k in {
            "Core -> Presentation", "Services -> Presentation", "UI -> Presentation"
        }}
        if not data["files"] or violations:
            print(f"Review Swift inventory and layer references: {violations}", file=sys.stderr)
            sys.exit(1)
        print(f"Presentation boundary check passed for {data['files']} files")
