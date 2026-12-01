#!/usr/bin/env bash
set -euo pipefail
: "${GITHUB_ACTIONS:?ephemeral runner only}"
umask 077
work=$(mktemp -d)
cd "$work"
finish() {
    docker rm -f qa-jar qa-rpc qa-node qa-host >/dev/null 2>&1 || true
    sudo rm -rf -- "$work"
}
trap finish EXIT
trap 'echo "Isolated test stopped at line $LINENO" >&2' ERR
gh run download 46679198693 -R "$GITHUB_REPOSITORY" -n paperclip-test-x86_64 -D signed
archive=signed/paperclip-wallet_x86_64.s9pk
echo "38fbddb882133251f17e4f74ce58c935ab0304797d323bce80c3e44a8efd7d94  $archive" | sha256sum -c -
gh release download start-cli/v2.8.0 -R Start9Labs/start-technologies -p start-cli_x86_64-linux
echo '05a9a1c00207fb83c5d36eeb801655d5e02272a5a01c34d3588982c39fbca689  start-cli_x86_64-linux' | sha256sum -c -
chmod 700 start-cli_x86_64-linux
for role in wallet jam; do
    ./start-cli_x86_64-linux s9pk inspect "$archive" cat "images/x86_64/$role.squashfs" >root.sq
    ./start-cli_x86_64-linux s9pk inspect "$archive" cat "images/x86_64/$role.env" >"$role.env"
    sudo unsquashfs -no-progress -d rootfs root.sq >/dev/null
    sudo tar --numeric-owner -C rootfs -cf - . | docker import - "qa-$role:test" >/dev/null
    sudo rm -rf -- "$work/rootfs"
done
binary=bitcoin-29.4.3.knots20260508-x86_64-linux-gnu.tar.gz
gh release download v29.4.3.knots20260508 -R bitcoinknots/bitcoin -p "$binary"
echo "4c67f1139b668fc3b98e339dd16112c636b2c0f42c2294b98fb92d1d27943e24  $binary" | sha256sum -c -
mkdir knots node data jam public rpc
tar -xf "$binary" -C knots --strip-components=1
sudo chown 1000:1000 jam public
sudo chmod 755 public
docker run -d --name qa-host --network none --env-file wallet.env -v "$work/data:/data" \
    -v "$work/public:/run/paperclip-jam-public:ro" -e BARKD_JOINBLAKET_URL=https://localhost:28183 \
    -e BARKD_JOINBLAKET_CA_FILE=/run/paperclip-jam-public/cert.pem \
    qa-wallet:test /usr/bin/tini -- python3 /usr/local/lib/paperclip/startos-entrypoint.py >/dev/null
docker run -d --name qa-node --network container:qa-host -v "$work/node:/node" -v "$work/knots:/knots:ro" qa-wallet:test \
    /knots/bin/bitcoind -regtest -server -listen=0 -connect=0 -dnsseed=0 -fixedseeds=0 -discover=0 \
    -datadir=/node -txindex=1 -rpcbind=127.0.0.1 -rpcallowip=127.0.0.1 -rpcport=18443 -testactivationheight=blake2b@1 \
    '-blake2b_headline=Paperclip isolated hosted Jars acceptance' "-rdtsexpiry=$(( $(date +%s) + 365*86400 ))" >/dev/null
node_cli() { docker exec qa-node /knots/bin/bitcoin-cli -regtest -datadir=/node -rpcport=18443 "$@"; }
node_cli -rpcwait -rpcwaittimeout=45 createwallet isolated-miner >/dev/null
node_cli generatetoaddress 2 "$(node_cli getnewaddress)" >/dev/null
node_cli getdeploymentinfo | jq -e '.blake2b.active==true' >/dev/null
docker run -d --name qa-rpc --network container:qa-host --env-file jam.env \
    -v "$work/node/regtest:/mnt/xbt-node:ro" -v "$work/rpc:/rpc-filter" -e PAPERCLIP_NODE_RPC_URL=http://127.0.0.1:18443 \
    qa-jam:test /opt/venv/bin/python /usr/local/lib/jm-xbt/paperclip-startos-rpc-entry.py >/dev/null
docker run -d --name qa-jar --network container:qa-host --user 1000:1000 --workdir /data --env-file jam.env \
    -v "$work/jam:/data" -v "$work/rpc:/run/jm-xbt-rpc:ro" -v "$work/public:/run/paperclip-jam-public" \
    -e JMWALLETD_HOST=127.0.0.1 -e JM_XBT_RPC_FILTER=external -e BITCOIN_RPC_URL=http://127.0.0.1:28187 \
    -e BITCOIN_RPC_COOKIE=/run/jm-xbt-rpc/client.cookie -e PAPERCLIP_JAM_PUBLIC_CERT_FILE=/run/paperclip-jam-public/cert.pem \
    -e NETWORK_CONFIG__NETWORK=regtest -e NETWORK_CONFIG__BITCOIN_NETWORK=regtest -e BITCOIN_NETWORK=regtest \
    qa-jam:test tini -g -- jm-xbt-entrypoint >/dev/null
for i in $(seq 1 80); do
    if docker exec qa-host python3 -c 'import socket;socket.create_connection(("127.0.0.1",28183),1).close()' 2>/dev/null && sudo test -r "$work/public/cert.pem"; then break; fi
    if [ "$(docker inspect -f '{{.State.Running}}' qa-jar)" != true ]; then break; fi
    sleep 2
done
if ! sudo test -r "$work/public/cert.pem"; then
    docker logs qa-jar 2>&1 | grep -E '^\[jm-xbt\] (checking the node|starting |this node|a process exited|no RPC|Tor SOCKS)|preflight: (WRONG|node not reachable)' | cut -c1-180 || true
    exit 1
fi
docker exec qa-host python3 /usr/local/lib/paperclip/health.py
docker run --rm --network container:qa-host -v "$work/node/regtest:/node:ro" -v "$work/data/wallet:/wallet:ro" \
    -v "$GITHUB_WORKSPACE/scripts/test-signed-jars.py:/test.py:ro" qa-wallet:test python3 /test.py
