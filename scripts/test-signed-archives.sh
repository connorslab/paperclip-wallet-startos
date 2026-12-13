#!/usr/bin/env bash
# Run the actual signed images with disposable volumes and no external network.
set -euo pipefail
arch=$(uname -m)
case "$arch" in
    x86_64) digest=05a9a1c00207fb83c5d36eeb801655d5e02272a5a01c34d3588982c39fbca689 ;;
    aarch64) digest=9ad5b64283dc5d77cdc691738d86a78205442b09026841fe51a487974a197b63 ;;
    *) exit 2 ;;
esac
directory=$(mktemp -d)
chmod 700 "$directory"
data_volume="paperclip-test-$GITHUB_RUN_ID-$arch"
name="$data_volume-daemon"
cleanup() {
    docker rm -f "$name" >/dev/null 2>&1 || true
    docker volume rm "$data_volume" >/dev/null 2>&1 || true
    sudo rm -rf -- "$directory"
}
trap cleanup EXIT
gh release download start-cli/v2.8.0 -R Start9Labs/start-technologies -p "start-cli_${arch}-linux" -D "$directory"
tool="$directory/start-cli_${arch}-linux"
echo "$digest  $tool" | sha256sum -c -
chmod 700 "$tool"
docker volume create "$data_volume" >/dev/null
import_image() {
    phase=$1
    role=$2
    root="$directory/$phase-$role"
    "$tool" s9pk inspect "$archive" cat "images/$arch/$role.squashfs" > "$directory/image.squashfs"
    sudo unsquashfs -no-progress -d "$root" "$directory/image.squashfs" >/dev/null
    sudo tar --numeric-owner -C "$root" -cf - . | docker import - "archive-$phase-$role:test" >/dev/null
    sudo rm -rf -- "$root"
}
for phase in old candidate; do
    if [ "$phase" = old ]; then
        case "$PREVIOUS_REVISION" in
            20) run=49070352005 ;;
            22) run=49086251052 ;;
            *) exit 2 ;;
        esac
        version="0.10.0:$PREVIOUS_REVISION"
    else
        run=$CANDIDATE_RUN
        version=$CANDIDATE_VERSION
    fi
    target="$directory/$phase"
    if [ "$phase" = candidate ]; then
        # The other architecture can finish later. Verify each signed artifact
        # as soon as its native packaging job has uploaded it.
        for attempt in $(seq 1 36); do
            count=$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$run/artifacts" --jq ".artifacts | map(select(.name == \"paperclip-test-$arch\" and .expired == false)) | length")
            if [ "$count" = 1 ]; then break; fi
            sleep 20
        done
    fi
    gh run download "$run" -R "$GITHUB_REPOSITORY" -n "paperclip-test-$arch" -D "$target"
    archive="$target/paperclip-wallet_$arch.s9pk"
    (cd "$target" && sha256sum -c "paperclip-wallet_$arch.s9pk.sha256")
    python3 - "$archive" <<'PY'
import pathlib,sys
with pathlib.Path(sys.argv[1]).open('rb') as file:
    assert file.read(3) == bytes.fromhex('3b3b02')
    assert file.read(32).hex() == 'c6ae45ddbc7fd95c7ae252fc3f196006d01f2de34caf150858141ee10a707e2e'
PY
    "$tool" s9pk inspect "$archive" manifest | jq -e --arg v "$version" '.id=="paperclip-wallet" and .version==$v' >/dev/null
    import_image "$phase" wallet
    docker run -d --name "$name" --network none --security-opt no-new-privileges --read-only \
        --tmpfs /run --tmpfs /tmp -v "$data_volume:/data" -v "$PWD/scripts/test-archived-daemon.py:/test.py:ro" \
        -e "ARCHIVE_PHASE=$phase" "archive-$phase-wallet:test" \
        /usr/bin/tini -- python3 /usr/local/lib/paperclip/startos-entrypoint.py >/dev/null
    for wait in $(seq 1 45); do
        if docker exec "$name" python3 /usr/local/lib/paperclip/health.py >/dev/null 2>&1; then break; fi
        sleep 1
    done
    docker exec "$name" python3 /usr/local/lib/paperclip/health.py
    docker exec --user 1000:1000 "$name" python3 /test.py
    if [ "$phase" = candidate ]; then
        docker cp "$name:/usr/local/bin/paperclip-walletd" "$directory/paperclip-walletd"
        python3 tests/scripts/test-server-setup.py "$directory/paperclip-walletd"
    fi
    docker stop -t 30 "$name" >/dev/null
    docker inspect --format '{{.State.ExitCode}}' "$name" | grep -qx '0'
    docker rm "$name" >/dev/null
    import_image "$phase" jam
    mkdir -p "$directory/cross-version"
    if ! docker run --rm --network none --security-opt no-new-privileges --tmpfs /tmp \
        -v "$directory/cross-version:/fixture" -e "ARCHIVE_PHASE=$phase" \
        -v "$PWD/tests/deployment/jam/test_runtime.py:/tests/test_runtime.py:ro" \
        -v "$PWD/scripts/test-archived-jam.py:/tests/upgrade.py:ro" \
        "archive-$phase-jam:test" /opt/venv/bin/python /tests/upgrade.py \
        >"$directory/cross.log" 2>&1; then
        # Keep the synthetic signed transaction and local delegation out of CI logs.
        grep -E '^  File "/tests|^\w+(Error|Exception):$' "$directory/cross.log" || true
        exit 1
    fi
    grep -F 'Encrypted Jars, bond withdrawal recovery and session checks passed' "$directory/cross.log"
done
# Mount just the test module so Python must import the signed, installed code.
# The wallet and chain in this suite are deterministic unfunded regtest fixtures.
if ! docker run --rm --network none --security-opt no-new-privileges --tmpfs /tmp \
        -v "$PWD/tests/deployment/jam/test_runtime.py:/tests/test_runtime.py:ro" -w /tests \
        archive-candidate-jam:test /opt/venv/bin/python -m unittest -v test_runtime \
        >"$directory/runtime.log" 2>&1; then
    grep -E '^(FAIL:|ERROR:|Ran [0-9]+ tests|FAILED|ModuleNotFoundError|ImportError)' "$directory/runtime.log" || true
    exit 1
fi
grep -E '^Ran [1-9][0-9]+ tests|^OK$' "$directory/runtime.log"
