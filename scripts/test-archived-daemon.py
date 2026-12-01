"""Verify the signed wallet image through its StartOS entry point on loopback."""
import json
import os
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, urlopen

root = Path('/data/wallet')
token_file = root / 'auth_token'
token = token_file.read_text().strip()
assert token and token_file.stat().st_mode & 0o777 == 0o600
assert token_file.stat().st_uid == 1000
assert root.stat().st_mode & 0o777 == 0o700
assert not (root / 'mnemonic').exists()
origin = 'http://127.0.0.1:3000'

def fetch(path, authenticated=False):
    headers = {'Authorization': 'Bearer ' + token} if authenticated else {}
    with urlopen(Request(origin + path, headers=headers), timeout=4) as response:
        assert response.status == 200
        return response.read()

try:
    fetch('/api/v1/wallet')
except HTTPError as error:
    assert error.code == 401, error.code
else:
    raise AssertionError('Unauthenticated wallet lookup succeeded')
assert json.loads(fetch('/api/ui-platform')) == {'platform': 'startos'}
assert json.loads(fetch('/api/v1/wallet', True)) == {'fingerprint': None}
assert b'id="create-wallet"' in fetch('/')
assert b"api('wallet')" in fetch('/app.js')
# Only the synthetic, unfunded volume is shared between the old and new daemon.
proof = root / 'prior-startos-token'
if os.environ['ARCHIVE_PHASE'] == 'old':
    proof.write_bytes(token_file.read_bytes())
    proof.chmod(0o600)
else:
    assert proof.read_bytes() == token_file.read_bytes(), 'Update changed the owner access token'
print('StartOS first-run UI, authenticated state and storage checks passed.')
