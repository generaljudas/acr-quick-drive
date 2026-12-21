"""Generate a reviewable diff for the public ACR Splits client. Never edits its source."""
from pathlib import Path
import difflib
import json
import re
import sys

ROOT = Path(__file__).resolve().parent


def create(source):
    additions = json.loads((ROOT / 'catalog-additions.json').read_text(encoding='utf-8'))
    ids = [s['id'] for s in additions]
    if not ids or len(set(ids)) != len(ids) or not all(re.fullmatch(r'ContourLidar[a-f0-9]{12}FullForward', s) for s in ids):
        raise ValueError('Expected distinct, exact Contour Forward IDs')
    parts = []

    def change(name, update):
        filename = 'records/' + name
        before = (source / filename).read_text(encoding='utf-8')
        after = update(before)
        if before == after:
            return
        parts.append('diff --git a/' + filename + ' b/' + filename + '\n')
        parts.extend(difflib.unified_diff(before.splitlines(True), after.splitlines(True),
                                         'a/' + filename, 'b/' + filename, n=1))

    def add_catalog(text):
        existing = json.loads(text)
        new = []
        for item in additions:
            matches = [x for x in existing if any(x[k].casefold() == item[k].casefold() for k in ('id', 'slug'))]
            if not matches:
                new.append(item)
            elif matches != [item]:
                raise ValueError('Review existing stage ' + item['id'])
        if not new:
            return text
        if not text.rstrip().endswith(']') or not existing:
            raise ValueError('Unexpected catalogue')
        out = text.rstrip()[:-1].rstrip() + ',\n' + json.dumps(new, ensure_ascii=False, indent=2)[2:] + '\n'
        if json.loads(out) != existing + new:
            raise ValueError('Catalogue verification failed')
        return out

    def add_allowlist(text, marker, prefix, suffix):
        # Keep every existing check in place. Only extend the stage pattern.
        lines = [line for line in text.splitlines() if marker in line and 'Wrcg' in line]
        if len(lines) != 1 or lines[0].count(prefix) != 1:
            raise ValueError('Review updated upstream selector: ' + marker)
        line = lines[0]
        extra = [s for s in ids if s not in line]
        if not extra:
            return text
        if suffix:
            replacement = prefix + '(?:' + '|'.join(extra) + '|Wrcg[A-Za-z0-9_]{1,90})' + suffix
            anchor = prefix + 'Wrcg[A-Za-z0-9_]{1,90}' + suffix
            if anchor not in line:
                raise ValueError('Review desktop stage link')
        else:
            anchor = prefix
            replacement = prefix + '|'.join(extra) + '|'
        return text.replace(line, line.replace(anchor, replacement))

    def translate(text):
        if "'Estados Unidos':" in text:
            return text
        anchor = '  const pairs={\n'
        if text.count(anchor) != 1:
            raise ValueError('Review language map')
        return text.replace(anchor, anchor + "    'Estados Unidos':'United States',\n")

    change('stages.json', add_catalog)
    change('app.py', lambda text: add_allowlist(text, 're.fullmatch', 'r"(?:', ''))
    change('desktop/Program.cs', lambda text: add_allowlist(text, 'Regex.IsMatch(stage,', '@"^', '$"'))
    change('ui/i18n.js', translate)
    return ''.join(parts)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit('Usage: python client_patch.py PATH_TO_ACR_SPLITS OUTPUT.patch')
    patch = create(Path(sys.argv[1]))
    if not patch:
        raise SystemExit('Already integrated')
    with Path(sys.argv[2]).open('x', encoding='utf-8', newline='\n') as out:
        out.write(patch)
