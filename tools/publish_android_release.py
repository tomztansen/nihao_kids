"""Upload signed Android artifacts before promoting the versioned GitHub release."""

import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys


def read_app_version(pubspec=None):
    if pubspec is None:
        pubspec = Path('pubspec.yaml').read_text(encoding='utf-8')
    match = re.search(r'^version:[ \t]*(\d+\.\d+\.\d+)\+(\d+)[ \t]*$', pubspec, re.MULTILINE)
    if not match:
        raise SystemExit('Expected version: MAJOR.MINOR.PATCH+BUILD in pubspec.yaml')
    return match.group(1), int(match.group(2))


def gh(*args, missing_release_ok=False):
    result = subprocess.run(['gh', *args], text=True, capture_output=True, encoding='utf-8')
    if result.returncode:
        if missing_release_ok and result.stderr.strip() == 'release not found':
            return None
        raise SystemExit(result.stderr.strip() or f'gh {args[0]} failed')
    return result.stdout.strip()


def release(tag=None):
    ref = [tag] if tag else []
    data = gh('release', 'view', *ref, '--json', 'assets,isDraft,tagName,targetCommitish',
              missing_release_ok=True)
    return json.loads(data) if data else None


def version_key(tag):
    match = re.fullmatch(r'v(\d+)\.(\d+)\.(\d+)', tag)
    return tuple(map(int, match.groups())) if match else ()


def check_assets(github_release, files, *, check_digest=False):
    uploaded = {asset['name']: asset for asset in github_release['assets']
                if asset['state'] == 'uploaded' and asset['size'] > 0}
    for path in files:
        asset = uploaded.get(path.name)
        if not asset:
            raise SystemExit(f'{github_release["tagName"]} is missing {path.name}')
        if check_digest:
            with path.open('rb') as handle:
                digest = hashlib.file_digest(handle, 'sha256').hexdigest()
            if asset.get('digest') != f'sha256:{digest}':
                raise SystemExit(f'GitHub digest does not match {path.name}')


def publish(apk, aab):
    version, build = read_app_version()
    tag = f'v{version}'
    files = (apk, aab)
    if [path.name for path in files] != ['app-release.apk', 'app-release.aab']:
        raise SystemExit('Use the standard app-release.apk and app-release.aab file names')
    latest = release()
    if latest and version_key(latest['tagName']) > version_key(tag):
        print(f'{tag} is older than {latest["tagName"]}. Kept the current release.')
        return False

    metadata = json.loads(Path('version.json').read_text(encoding='utf-8'))
    published_build = int(metadata['latest_build_number'])
    if build < published_build or (build == published_build and version != metadata['latest_version']):
        raise SystemExit('Increase the Android build number in pubspec.yaml for a new version')

    existing = release(tag)
    if existing and not existing['isDraft']:
        tagged_pubspec = gh('api', '-H', 'Accept: application/vnd.github.raw+json',
                            f'repos/{{owner}}/{{repo}}/contents/pubspec.yaml?ref={tag}')
        if read_app_version(tagged_pubspec) != (version, build):
            raise SystemExit(f'{tag} already has a different Android build. Increase the app version in pubspec.yaml.')
        check_assets(existing, files)
        if not latest or latest['tagName'] != tag:
            gh('release', 'edit', tag, '--latest')
    else:
        commit = os.environ['GITHUB_SHA']
        if existing:
            if existing['targetCommitish'] != commit:
                raise SystemExit(f'Draft {tag} targets a different commit')
        else:
            gh('release', 'create', tag, '--draft', '--target', commit,
               '--title', f'NiHao Kids {version}',
               '--notes', 'Unduh app-release.apk untuk memasang pembaruan di HP Android.')

        gh('release', 'upload', tag, f'{apk}#APK Android', f'{aab}#Android App Bundle', '--clobber')
        check_assets(release(tag), files, check_digest=True)
        gh('release', 'edit', tag, '--draft=false', '--latest')

    latest = release()
    if not latest or latest['tagName'] != tag or latest['isDraft']:
        raise SystemExit(f'GitHub did not mark {tag} as the latest release')
    check_assets(latest, files)
    print(f'{tag} is available from the latest APK download link.')
    return True


if __name__ == '__main__':
    ready = publish(*map(Path, sys.argv[1:]))
    if output := os.environ.get('GITHUB_OUTPUT'):
        with open(output, 'a', encoding='utf-8') as handle:
            handle.write(f'ready={str(ready).lower()}\n')
