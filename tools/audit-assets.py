"""Read-only asset/package audit. Optionally query ModKit sequentially with --live.
No imports, workspace edits, repairs, or packaging are performed.
"""
import argparse
import datetime as dt
import hashlib
import json
from pathlib import Path
import re
import urllib.request

PLUGIN = 'ZeroTrace_B5204066'
PROJECT = Path('C:/Games/inZOIModKit/inZOIModKit/Mods') / PLUGIN
INSTALLED = Path('H:/Documents/inZOI/Mods/Local') / PLUGIN
ROOT = Path(__file__).resolve().parents[1]


def read_json(path):
    raw = path.read_bytes()
    return json.loads(raw.decode('utf-16' if raw[:2] in (b'\xff\xfe', b'\xfe\xff') else 'utf-8-sig'))


def refs(value):
    if isinstance(value, dict):
        for v in value.values():
            yield from refs(v)
    elif isinstance(value, list):
        for v in value:
            yield from refs(v)
    elif isinstance(value, str):
        yield from re.findall('/' + PLUGIN + r'/[A-Za-z0-9_/]+(?:\.[A-Za-z0-9_]+)?', value)


class MCP:
    def __init__(self):
        self.headers = {'Accept': 'application/json, text/event-stream', 'Content-Type': 'application/json'}
        self.seq = 0
        self.rpc('initialize', {'protocolVersion': '2025-06-18', 'capabilities': {}, 'clientInfo': {'name': 'zt-readonly-audit', 'version': '1.0'}})
        self.rpc('notifications/initialized', {}, notification=True)

    def rpc(self, method, params, notification=False):
        self.seq += 1
        body = {'jsonrpc': '2.0', 'method': method, 'params': params}
        if not notification:
            body['id'] = self.seq
        request = urllib.request.Request('http://127.0.0.1:11213/mcp', json.dumps(body).encode(), self.headers)
        with urllib.request.urlopen(request, timeout=90) as response:
            sid = response.headers.get('Mcp-Session-Id')
            if sid:
                self.headers['Mcp-Session-Id'] = sid
            text = response.read().decode('utf-8-sig')
        if not text.strip():
            return None
        if text.startswith('event:') or text.startswith('data:'):
            text = ''.join(line[5:].strip() for line in text.splitlines() if line.startswith('data:'))
        data = json.loads(text)
        if 'error' in data:
            raise RuntimeError(data['error'])
        return data.get('result')

    def call(self, name, args):
        result = self.rpc('tools/call', {'name': name, 'arguments': args})
        text = '\n'.join(c.get('text', '') for c in result.get('content', []))
        try:
            value = json.loads(text)
        except ValueError:
            value = text
        return {'isError': result.get('isError', False), 'value': value}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--live', action='store_true')
    parser.add_argument('--output', type=Path, default=ROOT / 'docs/asset-audit.json')
    args = parser.parse_args()
    report = {'checked_at': dt.datetime.now().isoformat(), 'scope': 'Static consistency, not visual/game certification', 'workspaces': [], 'patches': [], 'issues': []}
    manifest = read_json(INSTALLED / 'mod_manifest.json')
    assets = set(manifest['Assets'])
    meta = read_json(PROJECT / 'Meta/HackerManye - Zero Trace.mod')
    utoc = next((INSTALLED / 'Content/Paks/Windows').glob('*.utoc')).read_bytes()
    report['package_files'] = [{'name': p.name, 'bytes': p.stat().st_size, 'modified': dt.datetime.fromtimestamp(p.stat().st_mtime).isoformat()} for p in sorted((INSTALLED / 'Content/Paks/Windows').glob('*'))]
    times = [p.stat().st_mtime for p in (INSTALLED / 'Content/Paks/Windows').glob('*')]
    newest = max((p for p in (PROJECT / 'Content').rglob('*') if p.is_file()), key=lambda p: p.stat().st_mtime)
    report['newest_source_asset'] = {'path': newest.relative_to(PROJECT).as_posix(), 'modified': dt.datetime.fromtimestamp(newest.stat().st_mtime).isoformat()}
    report['package_timestamps_consistent'] = max(times) - min(times) < 2
    report['package_newer_than_source'] = min(times) >= newest.stat().st_mtime
    for p in sorted((PROJECT / 'Content/JsonPatch').glob('*.json')):
        installed = INSTALLED / 'non_ufs/JsonPatch' / p.name
        same = installed.exists() and hashlib.sha256(p.read_bytes()).digest() == hashlib.sha256(installed.read_bytes()).digest()
        report['patches'].append({'name': p.name, 'installed_identical': same})
        if not same:
            report['issues'].append('Installed patch differs: ' + p.name)
    for w in meta['ModWorkspaces']:
        if w['Class'] in ('Script', 'UIMod'):
            continue
        p = PROJECT / 'Meta' / (w['Id'] + '.workspace')
        data = read_json(p)
        ownrefs = sorted(set(refs(data)))
        missing_source, missing_manifest, mesh_names_not_in_utoc = [], [], []
        for ref in ownrefs:
            package = ref.split('.')[0].removeprefix('/' + PLUGIN + '/')
            if not (PROJECT / 'Content' / (package + '.uasset')).exists():
                missing_source.append(ref)
            if package not in assets:
                missing_manifest.append(ref)
            name = package.split('/')[-1]
            if package.startswith('Mesh/') and name.encode() not in utoc:
                mesh_names_not_in_utoc.append(name)
        entry = {'id': w['Id'], 'class': w['Class'], 'missing_source': missing_source, 'missing_manifest': missing_manifest, 'mesh_name_not_in_utoc_heuristic': mesh_names_not_in_utoc, 'refs': ownrefs}
        report['workspaces'].append(entry)
        if missing_source or missing_manifest or mesh_names_not_in_utoc:
            report['issues'].append('Reference/package issue: ' + w['Id'])
    # Scan every exported data reference, not just workspace fields.
    patch_missing = set()
    for p in (INSTALLED / 'non_ufs/JsonPatch').glob('*.json'):
        for ref in refs(read_json(p)):
            package = ref.split('.')[0].removeprefix('/' + PLUGIN + '/')
            if package not in assets:
                patch_missing.add(package)
    report['patch_refs_missing_manifest'] = sorted(patch_missing)
    report['installed_bound_scripts_present'] = {p: (INSTALLED / 'lua' / p).exists() for p in ('B1/Zoi/ZeroTraceToast.lua', 'B2/Zoi/ZeroTraceRemote.lua')}
    if args.live:
        client = MCP()
        for w in report['workspaces']:
            print('Inspecting ' + w['id'], flush=True)
            common = {'plugin': PLUGIN, 'item': w['id']}
            w['live_meshes'] = client.call('modkit_list_meshes', common)
            if w['class'] not in ('BUILD', 'SkinnedAccessory'):
                w['validation'] = client.call('modkit_validate_workspace', {**common, 'repair': False})
            # Save incrementally so a blocked editor never loses completed checks.
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(json.dumps(report, indent=2), encoding='utf-8')
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps({k: v for k, v in report.items() if k not in ('workspaces', 'patches')}, indent=2))
    print(f'{len(report["workspaces"])} asset workspaces, {len(report["patches"])} patches; full report: {args.output}')


if __name__ == '__main__':
    main()
