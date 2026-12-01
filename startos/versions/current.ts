import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'
export const current = VersionInfo.of({
  version: '0.10.0:19',
  releaseNotes: {
    en_US:
      'Jars checks available maker liquidity before setup and shows whether your offer appears in the order book.',
  },
  migrations: { up: async () => {}, down: IMPOSSIBLE },
})
