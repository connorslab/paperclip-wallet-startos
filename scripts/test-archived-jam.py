"""Create an uncertain withdrawal in the old signed Jam image and reopen it in the new one."""
import asyncio
import hashlib
import json
import os
from pathlib import Path
import shutil
from unittest.mock import AsyncMock, Mock, patch

from fastapi.testclient import TestClient
from jmcore.bitcoin import get_txid
from jmwallet.backends.base import Transaction
from jmwallet.wallet.bond_registry import load_registry
from jmwallet.wallet.service import WalletService
from jmwalletd.app import create_app
from jmwalletd.cli import _generate_self_signed_cert
from jmwalletd.deps import get_daemon_state
from jmwalletd.wallet_ops import _save_wallet_file
from loguru import logger
from mnemonic import Mnemonic
from test_runtime import RuntimeTest

state_dir = Path('/fixture/jam')
metadata = Path('/fixture/assertions.json')
password = 'unfunded-cross-version-test'
logger.remove()
os.umask(0o077)

def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()

def prepare():
    fixture = RuntimeTest()
    fixture.setUp()
    bond, _ = fixture.bond_withdrawal()
    fixture.backend.get_median_time_past.return_value = bond.locktime + 1
    wallet_file = fixture.state.wallets_dir / fixture.state.wallet_name
    _save_wallet_file(wallet_path=wallet_file, mnemonic=Mnemonic('english').to_mnemonic(bytes(32)),
                      password=password, wallet_type='sw-fb', creation_height=1, bip39_passphrase='')
    _generate_self_signed_cert(fixture.directory / 'ssl')
    paired = fixture.client.post(fixture.base.replace('/payments', '/pairing-session'), json={'scope': 'jars_pay_v1'})
    assert paired.status_code == 200
    review = fixture.prepare()
    target = fixture.base + '/' + fixture.body['id']
    fixture.backend.broadcast_transaction.side_effect = TimeoutError('Synthetic unknown outcome')
    assert fixture.client.post(target + '/commit', json={'approval': review['approval']}).status_code == 504
    fixture.backend.broadcast_transaction.assert_awaited_once()
    evidence = dict(target=target, old_pair=paired.json()['token'], owner_token=fixture.token,
                    approval=review['approval'], txid=review['quote']['txid'], outpoint=fixture.coin.outpoint,
                    signed=fixture.backend.broadcast_transaction.await_args.args[0], bond=bond.address,
                    locktime=bond.locktime, wallet=digest(wallet_file), certificate=digest(fixture.directory/'ssl'/'cert.pem'))
    assert get_txid(evidence['signed']) == evidence['txid']
    fixture.client.close()
    fixture.app.state.paperclip_payments.journal.close()
    asyncio.run(fixture.wallet.close())
    shutil.copytree(fixture.directory, state_dir)
    metadata.write_text(json.dumps(evidence))

def recover():
    evidence = json.loads(metadata.read_text())
    app = create_app(data_dir=state_dir)
    state = get_daemon_state()
    client = TestClient(app)
    target = evidence['target']
    backend = AsyncMock()
    backend.set_wallet_creation_height = Mock()
    for old_token in (evidence['old_pair'], evidence['owner_token']):
        assert client.get(target, headers={'Authorization':'Bearer ' + old_token}).status_code == 401
    with patch('jmwalletd._backend.get_backend', AsyncMock(return_value=backend)), \
         patch('jmwalletd.wallet_ops._get_network', return_value='regtest'), \
         patch('jmwalletd.routers.wallet._background_wallet_sync', AsyncMock()), \
         patch.object(WalletService, 'sync_with_registered_bonds', AsyncMock()), \
         patch.object(state,'start_tx_monitor'), \
         patch.object(state,'wait_tx_monitor_ready',AsyncMock(return_value=True)):
        opened = client.post('/api/v1/wallet/fixture.jmdat/unlock', json={'password':password})
        assert opened.status_code == 200
    recovered = state.wallet_service
    registry = load_registry(state_dir, recovered.wallet_fingerprint, allow_legacy_fallback=False)
    assert registry.get_bond_by_address(evidence['bond']).locktime == evidence['locktime']
    client.headers['Authorization'] = 'Bearer ' + opened.json()['token']
    body = {'approval':evidence['approval']}
    with patch('paperclip_jam.adapter.get_backend', AsyncMock(return_value=backend)):
        backend.get_transaction.return_value = None
        reviewed = client.get(target)
        assert reviewed.status_code == 200 and reviewed.json()['state'] == 'unknown'
        assert reviewed.json()['quote']['bond_outpoint'] == evidence['outpoint']
        assert client.post(target + '/commit', json=body).json()['state'] == 'unknown'
        assert client.post(target + '/cancel').status_code == 409
        backend.get_transaction.return_value = Transaction(evidence['txid'], evidence['signed'], 1)
        assert client.get(target).json()['state'] == 'submitted'
        assert client.post(target + '/commit', json=body).json()['state'] == 'submitted'
        backend.broadcast_transaction.assert_not_awaited()
    wallet_file = state_dir / 'wallets' / 'fixture.jmdat'
    assert digest(wallet_file) == evidence['wallet'] and wallet_file.stat().st_mode & 0o777 == 0o600
    assert digest(state_dir/'ssl'/'cert.pem') == evidence['certificate']
    assert (state_dir/'ssl'/'key.pem').stat().st_mode & 0o777 == 0o600

if os.environ['ARCHIVE_PHASE'] == 'old':
    prepare()
else:
    recover()
print('Encrypted Jars, bond withdrawal recovery and session checks passed for this phase.')
