import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'
export const current = VersionInfo.of({
  version: '0.10.0:22',
  releaseNotes: {
    en_US:
      'The on-chain balance opens on native SegWit. Switch to Taproot on the same card to access existing Taproot addresses and funds. Immature mining rewards show the remaining block wait and flag extended coinbase maturity (CBM). The accounts keep separate histories and switching never moves funds. Includes the first-run Tor folder fix.',
  },
  migrations: { up: async () => {}, down: IMPOSSIBLE },
})
