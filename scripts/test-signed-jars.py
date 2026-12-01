"""Test the hosted wallet and restricted Jam service using a disposable real node."""
import datetime as dt
import json
from pathlib import Path
import secrets
import sys
import time
from urllib.error import HTTPError
from urllib.request import Request, urlopen

sys.path.insert(0, '/usr/local/lib/paperclip')
from pruned_rpc import Node

node = Node('http://127.0.0.1:18443', Path('/node/.cookie'))
def rpc(method, *args):
    return node.call(method, args)

def wait(predicate, timeout=150):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        result = predicate()
        if result:
            return result
        time.sleep(1)
    raise AssertionError('Timed out waiting for the regtest wallet to sync')

def mine(count, address):
    return rpc('generatetoaddress', count, address)

def request(operation, **fields):
    token = Path('/wallet/auth_token').read_text()
    request = Request('http://127.0.0.1:3000/api/v1/joinblaket/request',
            headers={'Authorization':'Bearer '+token, 'Content-Type':'application/json'},
            data=json.dumps({'operation': operation, **fields}).encode())
    try:
        with urlopen(request, timeout=120) as response:
            return json.load(response)
    except HTTPError as error:
        # The response can include sensitive data and is never logged.
        raise RuntimeError(f'{operation} returned HTTP {error.code}') from None

def main():
    assert rpc('getblockchaininfo')['chain'] == 'regtest'
    assert rpc('getdeploymentinfo')['blake2b']['active']
    name = 'disposable.jmdat'
    session = request('create_wallet', wallet=name, password=secrets.token_urlsafe(32))['token']
    def act(operation, **fields):
        return request(operation, wallet=name, token=session, **fields)
    address = act('address', jar=0)['address']
    assert address.startswith('bcrt1')
    print('Hosted wallet created; regtest Jars deposit address verified', flush=True)
    miner = Node('http://127.0.0.1:18443/wallet/isolated-miner', Path('/node/.cookie'))
    destination = miner.call('getnewaddress', ('', 'bech32'))
    block = mine(1,address)[0]
    mine(101,destination)
    paid = rpc('getblock',block,2)['tx'][0]
    output = next(out for out in paid['vout'] if out['scriptPubKey'].get('address')==address)
    point = f"{paid['txid']}:{output['n']}"
    coin = wait(lambda:next((c for c in act('coins')['utxos'] if c['utxo']==point and c['confirmations']>=100),None))
    date = (dt.datetime.now(dt.timezone.utc).replace(day=1,hour=0,minute=0,second=0,microsecond=0)+dt.timedelta(days=40)).replace(day=1)
    locktime = int(date.timestamp())
    bond = act('bond_address',lock_month=date.strftime('%Y-%m'))['address']
    def send(terms):
        payment=secrets.token_hex(32)
        review=act('prepare_payment',payment_id=payment,send=terms)
        assert rpc('getrawmempool')==[] and review['state']=='prepared'
        result=act('commit_payment',payment_id=payment,wallet_identity=review['quote']['wallet_identity'],approval=review['approval'])
        txid=review['quote']['txid']
        assert txid in rpc('getrawmempool') and result['state']=='submitted'
        block=mine(1,destination)[0]
        return review['quote'], next(tx for tx in rpc('getblock',block,2)['tx'] if tx['txid']==txid)
    common=dict(jar=0,fee_rate_millisat_vb=2000,max_fee_sat=5000,coinjoin=False,bond_locktime=locktime)
    quote,tx=send(dict(**common,destination=bond,amount_sat=coin['value'],funding_inputs=[point]))
    assert [(x['txid'],x['vout']) for x in tx['vin']]==[(paid['txid'],output['n'])]
    transfer=next(v for v in tx['vout'] if v['scriptPubKey'].get('address')==bond)
    value=round(transfer['value']*100_000_000)
    assert value+quote['fee_sat']==coin['value']
    withdraw=dict(**common,destination=destination,amount_sat=value,bond_outpoint=f"{tx['txid']}:{transfer['n']}")
    try:
        act('prepare_payment',payment_id=secrets.token_hex(32),send=withdraw)
    except RuntimeError:
        pass
    else:
        raise AssertionError('Immature bond withdrawal was accepted')
    rpc('setmocktime',locktime+86400)
    mine(12,destination)
    assert rpc('getblockchaininfo')['mediantime']>locktime
    quote,withdrawn=send(withdraw)
    assert [(x['txid'],x['vout']) for x in withdrawn['vin']]==[(tx['txid'],transfer['n'])]
    assert len(withdrawn['vout'])==1
    received=withdrawn['vout'][0]
    assert received['scriptPubKey']['address']==destination and round(received['value']*100_000_000)+quote['fee_sat']==value
    print('PASS single selected jar input funded a fixed bond, early withdrawal refused, and the exact matured withdrawal confirmed on XBT Knots regtest')

if __name__=='__main__':
    main()
