#!/usr/bin/env bash
# This test owns only files under a hosted, one-job runner's fresh directory.
set -euo pipefail
umask 077
: "${GITHUB_ACTIONS:?Disposable hosted runner required}"
lab=$(mktemp -d "$RUNNER_TEMP/startos-recovery.XXXXXX")
cd "$lab"
cleanup() {
    if [ -f qemu.pid ]; then sudo kill "$(sudo cat qemu.pid)" 2>/dev/null || true; fi
}
trap cleanup EXIT
trap 'echo "Disposable trial stopped at script line $LINENO" >&2' ERR
test -c /dev/kvm
sudo kvm-ok >/dev/null 2>&1 || test -c /dev/kvm
image=startos-0.4.0.4-1191ccb_x86_64.iso
curl --fail --silent --show-error --retry 2 "https://startos-images.nyc3.cdn.digitaloceanspaces.com/v0.4.0.4/$image" -o "$image"
echo "74b26b75299c7683f517411041aab0a9ce32c97896e1be9f018e2847559939fe  $image" | sha256sum -c -
gh release download start-cli/v2.8.0 -R Start9Labs/start-technologies -p start-cli_x86_64-linux
tool="$lab/start-cli_x86_64-linux"
echo "05a9a1c00207fb83c5d36eeb801655d5e02272a5a01c34d3588982c39fbca689  $tool" | sha256sum -c -
chmod 700 "$tool"
qemu-img create -f qcow2 os.qcow2 64G
truncate -s 8G backup.raw
printf 'label: gpt
,,L
' | sfdisk backup.raw >/dev/null
loop=$(sudo losetup --find --show --partscan "$lab/backup.raw")
sudo mkfs.ext4 -q -L PCQA_BACKUP "${loop}p1"
sudo losetup -d "$loop"
cp /usr/share/OVMF/OVMF_VARS_4M.fd vars.fd
launch() {
sudo qemu-system-x86_64 -machine q35,accel=kvm -cpu host -m 4608 -smp 3 \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
    -drive if=pflash,format=raw,file=vars.fd \
    -drive file=os.qcow2,format=qcow2,if=none,id=osdisk -device virtio-blk-pci,drive=osdisk,serial=paperclip-test-os \
    -drive file=backup.raw,format=raw,cache=writeback,if=none,id=backupdisk -device virtio-blk-pci,drive=backupdisk,serial=paperclip-test-backup \
    "$@" -nic user,model=virtio-net-pci,restrict=on,hostfwd=tcp:127.0.0.1:18080-:80,hostfwd=tcp:127.0.0.1:18443-:443,hostfwd=tcp:127.0.0.1:12222-:22 \
    -display none -serial file:serial.log -monitor unix:control.sock,server,nowait -pidfile qemu.pid -daemonize
}
launch -boot order=c,once=d -drive file="$image",media=cdrom,id=installcd,readonly=on
setup() { "$tool" -H http://127.0.0.1:18080 setup "$@"; }
for attempt in $(seq 1 120); do
    if setup status --format json >status.json 2>/dev/null; then break; fi
    sleep 3
done
if ! jq -e . status.json >/dev/null; then
    echo 'Installer RPC did not start in the isolated guest.'
    sudo tail -15 serial.log
    exit 1
fi
echo 'Official installer responded.'
setup disk list --format json >disks.json
jq -c '[.[]|{logicalname,capacity,stablePath}]' disks.json
os_drive=$(jq -er '[.[]|select(.logicalname=="/dev/vda" and .capacity==68719476736)]|if length==1 then .[0].stablePath else error("Expected private 64 GiB guest disk") end' disks.json)
setup install-os "$os_drive" --data-drive "$os_drive" --wipe >installed.json
guid=$(jq -er .guid installed.json)
PASSWORD=$(openssl rand -hex 32)
export PASSWORD
setup execute --guid "$guid" --hostname pc-recovery-qa >/dev/null
for attempt in $(seq 1 180); do
    setup status --format json >status.json
    if jq -e '.status=="complete"' status.json >/dev/null; then break; fi
    sleep 3
done
jq -e '.status=="complete"' status.json >/dev/null
setup complete --format json >result.json
jq -er '.rootCa' result.json > synthetic-root.crt
echo 'Disposable StartOS 0.4.0.4 setup completed.'
# Boot the installed image from a cold start after the installer has cleanly
# unmounted it. Keep the installer available until the first VM powers off.
pid=$(sudo cat qemu.pid)
setup shutdown >/dev/null
for attempt in $(seq 1 60); do
    if ! sudo kill -0 "$pid" 2>/dev/null; then break; fi
    sleep 2
done
if sudo kill -0 "$pid" 2>/dev/null; then echo 'Installer failed to power off'; exit 1; fi
launch -boot order=c
sudo install -m 0644 synthetic-root.crt /usr/local/share/ca-certificates/pc-disposable-startos.crt
sudo update-ca-certificates >/dev/null 2>&1
echo '127.0.0.1 pc-recovery-qa.local' | sudo tee -a /etc/hosts >/dev/null
host='https://pc-recovery-qa.local:18443'
for attempt in $(seq 1 120); do
    if curl -fsS --max-time 3 "$host/" -o /dev/null 2>last-connection-error; then break; fi
    sleep 3
done
if ! curl -fsS --max-time 8 "$host/" -o /dev/null; then
    echo 'Installed boot failed to expose its verified HTTPS interface.'
    if curl -sS --max-time 4 http://127.0.0.1:18080/ -o http-response; then
        grep -oiE '<title>[^<]{1,60}' http-response || true
    fi
    setup status --format json 2>/dev/null | jq -c '{status}' || true
    sudo python3 - <<'PYSCREEN'
import socket,time
s=socket.socket(socket.AF_UNIX);s.connect('control.sock');s.sendall(b'screendump boot-screen.ppm\n');time.sleep(1)
PYSCREEN
    sudo tesseract boot-screen.ppm stdout 2>/dev/null | grep -iE 'error|boot|startos|grub|disk|setup|efi|kernel|install|mount|reboot|serial|fail|shell' | head -14 || true
    exit 1
fi
echo 'Verified HTTPS on the cold-booted installed guest.'
ssh-keyscan -T 8 -p 12222 -t ed25519 127.0.0.1 2>/dev/null >ssh-host
test -s ssh-host
guest() {
    SSHPASS="$PASSWORD" sshpass -e ssh -o PreferredAuthentications=password -o PubkeyAuthentication=no \
        -o UserKnownHostsFile="$lab/ssh-host" -o StrictHostKeyChecking=yes \
        -p 12222 start9@127.0.0.1 "$@"
}
guest 'sudo -n true'
echo 'Enrolled synthetic owner and verified guest access.'
# The host accepts HTTPS/SSH during initialization; package commands become
# available only when StartOS has switched to its operating RPC context.
for attempt in $(seq 1 60); do
    if guest 'sudo start-cli package list --format json' >guest-packages.json 2>guest-rpc-error; then break; fi
    sleep 2
done
if ! guest 'sudo start-cli package list --format json' >guest-packages.json; then
    guest 'systemctl --failed --no-legend | cut -d" " -f1 | head -10; sudo start-cli diagnostic error --format json 2>/dev/null | jq -c "if type==\"object\" then {keys:keys} else type end"; sudo start-cli setup status --format json 2>/dev/null | jq -c "{status}"' || true
    exit 1
fi
echo 'StartOS service management is ready.'
gh run download 46679198693 -R "$GITHUB_REPOSITORY" -n paperclip-test-x86_64 -D signed
archive="$lab/signed/paperclip-wallet_x86_64.s9pk"
echo "38fbddb882133251f17e4f74ce58c935ab0304797d323bce80c3e44a8efd7d94  $archive" | sha256sum -c -
"$tool" s9pk inspect "$archive" manifest | jq -e '.id=="paperclip-wallet" and .version=="0.10.0:17"' >/dev/null
guest 'umask 077; cat >/tmp/pc-qa.s9pk' <"$archive"
guest 'sudo start-cli package install --sideload /tmp/pc-qa.s9pk'
# Build an actual encrypted Jars wallet, bond registry and uncertain withdrawal
# using the signed Jam image and an isolated synthetic regtest chain.
for role in wallet jam; do
    "$tool" s9pk inspect "$archive" cat "images/x86_64/$role.squashfs" >root.squashfs
    sudo unsquashfs -no-progress -d rootfs root.squashfs >/dev/null
    sudo tar --numeric-owner -C rootfs -cf - . | docker import - "pc-qa-$role:test" >/dev/null
    sudo rm -rf -- "$lab/rootfs"
done
mkdir -m 700 fixture
# Create a real zero-balance Bark wallet using the signed CLI and the local
# regtest Esplora fixture. The mnemonic and owner token stay in the QA job.
docker run --rm --network none -v "$lab/fixture:/fixture" \
    -v "$GITHUB_WORKSPACE/wallet-tests/deployment:/tests:ro" pc-qa-wallet:test \
    python3 /tests/test_umbrel_restore.py create /fixture --wallet-binary /usr/local/bin/paperclip-wallet
run_jam() {
    local phase=$1
    docker run --rm --network none --security-opt no-new-privileges --tmpfs /tmp \
        -e "ARCHIVE_PHASE=$phase" -v "$lab/fixture:/fixture" \
        -v "$GITHUB_WORKSPACE/prior-trial/scripts/test-archived-jam.py:/tests/upgrade.py:ro" \
        -v "$GITHUB_WORKSPACE/wallet-tests/deployment/jam/test_runtime.py:/tests/test_runtime.py:ro" \
        pc-qa-jam:test /opt/venv/bin/python /tests/upgrade.py >"$lab/jam-$phase.log" 2>&1
}
run_jam old
# The SDK stores these four volumes under its package data directory.
root=/media/startos/data/package-data/volumes/paperclip-wallet/data
guest "sudo test -d '$root/main'"
guest 'sudo start-cli package stop paperclip-wallet'
sudo tar -C fixture/jam -cf - . | guest "sudo mkdir -p '$root/jam'; sudo tar -C '$root/jam' -xf -"
# Model the signed image's unprivileged wallet account. Retain any StartOS
# namespace offset already applied to the fresh service directory.
owner=$(guest "sudo stat -c '%u:%g' '$root/main/wallet' 2>/dev/null" || true)
sudo tar -C fixture/data -cf - wallet | guest "sudo tar -C '$root/main' -xf -"
if [[ "$owner" =~ ^[0-9]+:[0-9]+$ ]]; then
    guest "sudo chown -R '$owner' '$root/main/wallet'"
fi
guest "sudo mkdir -p '$root/jam-rpc' '$root/jam-public'"
guest "sudo cp -p '$root/jam/ssl/cert.pem' '$root/jam-public/cert.pem'; sudo sh -c 'umask 077; head -c 32 /dev/urandom > $root/jam-rpc/qa-secret'"
verify_tree() {
    guest "cd /tmp && sudo sh -c 'cd $root && find jam jam-rpc jam-public main/wallet -type f -print0 | sort -z | xargs -0 sha256sum && find jam jam-rpc jam-public main/wallet -type f -printf \"%p %m %U:%G\\n\" | sort'"
}
verify_tree >expected
target=$(guest 'sudo start-cli backup target list --format json' | jq -er 'to_entries|map(select(.value.label=="PCQA_BACKUP"))|if length==1 then .[0].key else error("Missing disposable backup volume") end')
test "$target" = disk-/dev/vdb1
# Transfer only the generated QA password over the guest's loopback SSH link.
printf '%s\n' "$PASSWORD" | guest "umask 077; cat >/tmp/pc-qa-pw; sudo start-cli backup create '$target' \"\$(cat /tmp/pc-qa-pw)\" --package-ids paperclip-wallet"
for attempt in $(seq 1 90); do
    if guest 'sudo start-cli backup target list --format json' >targets.json; then
        server=$(jq -r --arg t "$target" '.[$t].startOs|keys[0] // ""' targets.json)
        if [ -n "$server" ] && guest "sudo start-cli backup target info '$target' '$server' \"\$(cat /tmp/pc-qa-pw)\" --format json" >info.json 2>/dev/null && jq -e '.. | objects | has("paperclip-wallet") | select(.)' info.json >/dev/null; then break; fi
    fi
    sleep 3
done
jq -e '.. | objects | has("paperclip-wallet") | select(.)' info.json >/dev/null
# The wrong credential must fail to open this encrypted archive.
if guest "sudo start-cli backup target info '$target' '$server' wrong-unfunded-credential --format json" >/dev/null 2>&1; then exit 1; fi
echo 'StartOS created an encrypted backup including the signed package.'
guest 'sudo start-cli package uninstall paperclip-wallet'
for attempt in $(seq 1 45); do
    if guest "sudo test ! -e '$root/main/wallet/db.sqlite' && sudo test ! -e '$root/jam/wallets/fixture.jmdat'"; then break; fi
    sleep 2
done
guest "sudo test ! -e '$root/main/wallet/db.sqlite' && sudo test ! -e '$root/jam/wallets/fixture.jmdat'"
guest "sudo start-cli package backup restore '$target' \"\$(cat /tmp/pc-qa-pw)\" paperclip-wallet"
for attempt in $(seq 1 100); do
    if verify_tree >actual 2>/dev/null && cmp -s expected actual; then break; fi
    sleep 3
done
cmp -s expected actual
guest "sudo tar -C '$root/jam' -cf - ." >recovered.tar
sudo mv fixture/jam fixture/original
sudo mkdir fixture/jam
sudo tar -C fixture/jam -xf recovered.tar
run_jam candidate
# Open an independent copy of the restored SQLite database and compare its
# verified regtest identity with the original. Never log the identity or keys.
mkdir -m 700 fixture/restored-main
guest "sudo tar -C '$root/main' -cf - wallet" >restored-main.tar
sudo tar -C fixture/restored-main -xf restored-main.tar
docker run --rm -i --network none -v "$lab/fixture:/fixture:ro" \
    -v "$GITHUB_WORKSPACE/wallet-tests/deployment:/tests:ro" pc-qa-wallet:test python3 - <<'PYWALLET'
import os
from pathlib import Path
import shutil
import sys
import tempfile
sys.path.insert(0, '/tests')
from test_umbrel_restore import fingerprint
with tempfile.TemporaryDirectory() as tmp:
    identities = []
    for variant in ('data', 'restored-main'):
        data = Path(tmp,variant)
        shutil.copytree(Path('/fixture',variant), data)
        for file in ('db.sqlite','mnemonic','auth_token'):
            entry = data/'wallet'/file
            assert entry.stat().st_size and entry.stat().st_mode & 0o777 == 0o600
        identities.append(fingerprint(data))
    assert identities[0] == identities[1]
print('PASS real Bark wallet recovered with original SQLite fingerprint, regtest network, mnemonic and owner token; SQLite integrity and private modes verified.')
PYWALLET
echo 'PASS StartOS 0.4.0.4 offline backup, wrong-password rejection, uninstall and actual restore; four volumes retain byte content, mode and ownership; encrypted Jars unlocks, original bond recovers without another broadcast.'
