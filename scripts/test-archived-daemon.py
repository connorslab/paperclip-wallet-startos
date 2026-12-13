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
proof = root.parent / 'prior-startos-token'
if os.environ['ARCHIVE_PHASE'] == 'old':
    tor = root / 'tor' if (root / 'tor').is_dir() else root.parent / 'wallet-tor'
    (tor / 'upgrade-test').write_bytes(b'keep')
    proof.write_bytes(token_file.read_bytes())
    proof.chmod(0o600)
else:
    assert b'id="coin-picker"' in fetch('/')
    assert b'Verify' in fetch('/remote-node.js') or b'Verify' in fetch('/')
    assert b'chooseCoins' in fetch('/ledger.js')
    assert not (root / 'tor').exists()
    assert (root.parent / 'wallet-tor/upgrade-test').read_bytes() == b'keep'
    assert proof.read_bytes() == token_file.read_bytes(), 'Update changed the owner access token'
    # Exercise the new Rust dispatcher without a wallet or external service.
    request = Request(origin + '/api/v1/joinblaket/request',
        headers={'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json'},
        data=json.dumps({'operation': 'maker_capacity', 'wallet': 'fixture.jmdat',
                         'minimum_sat': 100000, 'fee_sat': 100}).encode())
    try:
        urlopen(request, timeout=8)
    except HTTPError as error:
        assert error.code == 400 and 'message' in json.load(error)
    else:
        raise AssertionError('Maker capacity unexpectedly available without an authorized Jam session')
print('StartOS first-run UI, authenticated state and storage checks passed.')
