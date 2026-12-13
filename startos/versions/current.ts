import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'
export const current = VersionInfo.of({
  version: '0.10.0:23',
  releaseNotes: {
    en_US:
      'Choose coins for on-chain payments and review change before sending. Compare maker fees, unlock Jars with Enter and set up your Lightning connection with guidance for CLN, LND and Tor.',
  },
  migrations: { up: async () => {}, down: IMPOSSIBLE },
})
