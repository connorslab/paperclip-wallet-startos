'use strict'

const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const crypto = require('node:crypto')
const { execFileSync } = require('node:child_process')
const ts = require('typescript')

const root = '/media/startos'
const volumes = path.join(root, 'volumes')
const backup = path.join(root, 'backup')
const { join } = path
const version = '0.10.0:13'

// Refuse to touch an installed server or a directory containing existing data.
function requireEmptyScratchMount() {
  assert.equal(process.env.PAPERCLIP_DISPOSABLE_BACKUP_TEST, '1')
  assert.equal(process.platform, 'linux')
  const mounts = fs.readFileSync('/proc/self/mountinfo', 'utf8').trim().split('\n')
  assert(mounts.some(line => line.split(' ')[4] === root && line.split(' - ')[1].startsWith('tmpfs ')))
  assert.deepEqual(fs.readdirSync(root), [])
}

// Load the package's actual TypeScript module and pinned SDK. Only the StartOS
// progress and data-version effects are supplied by this fixture.
require.extensions['.ts'] = (module, filename) => {
  const source = fs.readFileSync(filename, 'utf8')
  const output = ts.transpileModule(source, {
    compilerOptions: { target: ts.ScriptTarget.ES2022, module: ts.ModuleKind.CommonJS },
  })
  module._compile(output.outputText, filename)
}

function buildFixture() {
  const files = new Map([
    ['main/wallet/db.sqlite', 0o600],
    ['jam/wallets/fixture.jmdat', 0o600],
    ['jam-rpc/fixture.state', 0o600],
    ['jam-public/cert.pem', 0o644],
  ])
  for (const [file, mode] of files) {
    const location = join(volumes, file)
    fs.mkdirSync(path.dirname(location), { recursive: true, mode: 0o700 })
    if (file.endsWith('.sqlite')) {
      execFileSync('python3', ['-c', [
        'import sqlite3,sys',
        'with sqlite3.connect(sys.argv[1]) as db:',
        ' db.execute("pragma journal_mode=wal")',
        ' db.execute("create table receipt(id integer primary key,state text)")',
        ' db.execute("insert into receipt values(1,?)", ("unconfirmed",))',
        'db.close()',
      ].join('\n'), location])
    } else {
      fs.writeFileSync(location, crypto.randomBytes(57))
    }
    fs.chmodSync(location, mode)
    fs.chownSync(location, 1000, 1000)
  }
  fs.mkdirSync(join(volumes, 'outside'), { mode: 0o700 })
  fs.writeFileSync(join(volumes, 'outside', 'unrelated'), 'must not be copied')
  fs.linkSync(join(volumes, 'jam', 'wallets', 'fixture.jmdat'), join(volumes, 'jam', 'wallets', 'hardlink'))
  fs.symlinkSync('cert.pem', join(volumes, 'jam-public', 'cert-link'))
  return files
}

function snapshot(base, files) {
  return Array.from(files.keys()).map(file => {
    const location = join(base, file)
    const stat = fs.statSync(location)
    return [file, stat.mode & 0o777, stat.uid, stat.gid, crypto.createHash('sha256').update(fs.readFileSync(location)).digest('hex')]
  })
}

async function run() {
  requireEmptyScratchMount()
  const { createBackup, restoreInit } = require('../startos/backups.ts')
  const { manifest } = require('../startos/manifest/index.ts')
  assert.deepEqual([...manifest.volumes].sort(), ['jam', 'jam-public', 'jam-rpc', 'main'])
  const files = buildFixture()
  const expected = snapshot(volumes, files)
  let restoredVersion
  const effects = {
    getDataVersion: async () => version,
    setDataVersion: async ({ version }) => { restoredVersion = version },
    setInitProgress: async () => {},
    setBackupProgress: async () => {},
  }
  await createBackup({ effects })
  const savedVolumes = join(backup, 'volumes')
  assert.deepEqual(fs.readdirSync(savedVolumes).sort(), [...manifest.volumes].sort())
  assert.deepEqual(snapshot(savedVolumes, files), expected)
  assert.equal(fs.readFileSync(join(backup, 'dataVersion.txt'), 'utf8'), version)
  fs.renameSync(volumes, join(root, 'original-synthetic-volumes'))
  fs.mkdirSync(join(volumes, 'main'), { recursive: true })
  fs.writeFileSync(join(volumes, 'main/stale'), 'stale destination')
  await restoreInit.init(effects, 'install')
  assert.equal(fs.existsSync(join(volumes, 'main/wallet/db.sqlite')), false)
  await restoreInit.init(effects, 'restore')
  assert.equal(restoredVersion, version)
  assert.deepEqual(snapshot(volumes, files), expected)
  assert.equal(fs.existsSync(join(volumes, 'main/stale')), false)
  assert.equal(fs.existsSync(join(volumes, 'outside')), false)
  const wallet = join(volumes, 'jam/wallets/fixture.jmdat')
  assert.equal(fs.statSync(wallet).ino, fs.statSync(join(volumes, 'jam/wallets/hardlink')).ino)
  assert.equal(fs.readlinkSync(join(volumes, 'jam-public/cert-link')), 'cert.pem')
  execFileSync('python3', ['-c', [
    'import sqlite3,sys',
    'db=sqlite3.connect("file:"+sys.argv[1]+"?mode=ro", uri=True)',
    'assert db.execute("pragma integrity_check").fetchone()==("ok",)',
    'assert db.execute("select id,state from receipt").fetchall()==[(1,"unconfirmed")]',
  ].join('\n'), join(volumes, 'main/wallet/db.sqlite')])
  console.log('Verified four complete synthetic volumes, hashes, ownership, modes, links, prior data version, excluded volume, and unresolved SQLite receipt through the package backup/restore callbacks.')
}

run().catch(error => { console.error(error); process.exitCode = 1 })
