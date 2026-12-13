import { sdk } from './sdk'
import { storeJson } from './fileModels/store.json'

export const setDependencies = sdk.setupDependencies(async ({ effects }) => {
  const backend = await storeJson.read((s) => s.backend).const(effects)
  const bundledJam =
    (await storeJson.read((s) => s.bundledJam).const(effects)) ?? true
  const required = { kind: 'running' as const, versionRange: '*', healthChecks: [] }
  return {
    ...(backend && backend !== 'manual' && backend !== 'knots-blake2b'
      ? { [backend]: required }
      : {}),
    ...(backend === 'knots-blake2b' || bundledJam
      ? { 'knots-blake2b': { ...required, versionRange: '>=1.0.0' } }
      : {}),
  }
})
