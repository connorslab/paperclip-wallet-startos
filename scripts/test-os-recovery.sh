#!/usr/bin/env bash
# This test owns only files under a hosted, one-job runner's fresh directory.
set -euo pipefail
umask 077
: "${GITHUB_ACTIONS:?Disposable hosted runner required}"
lab=$(mktemp -d "$RUNNER_TEMP/startos-recovery.XXXXXX")
cd "$lab"
cleanup() {
    if [ -f qemu.pid ]; then sudo kill "$(cat qemu.pid)" 2>/dev/null || true; fi
}
trap cleanup EXIT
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
qemu-img create -f qcow2 backup.qcow2 8G
cp /usr/share/OVMF/OVMF_VARS_4M.fd vars.fd
sudo qemu-system-x86_64 -machine q35,accel=kvm -cpu host -m 4608 -smp 3 \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
    -drive if=pflash,format=raw,file=vars.fd \
    -drive file="$image",media=cdrom,id=installcd,readonly=on \
    -drive file=os.qcow2,format=qcow2,if=none,id=osdisk -device virtio-blk-pci,drive=osdisk,serial=paperclip-test-os \
    -drive file=backup.qcow2,format=qcow2,if=none,id=backupdisk -device virtio-blk-pci,drive=backupdisk,serial=paperclip-test-backup \
    -boot order=c,once=d -nic user,model=virtio-net-pci,restrict=on,hostfwd=tcp:127.0.0.1:18080-:80,hostfwd=tcp:127.0.0.1:18443-:443,hostfwd=tcp:127.0.0.1:12222-:22 \
    -display none -serial file:serial.log -monitor unix:control.sock,server,nowait -pidfile qemu.pid -daemonize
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
