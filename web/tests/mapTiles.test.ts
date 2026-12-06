import { describe, expect, it } from 'vitest'
import { TILE_SOURCE } from '../src/core/mapTiles'

describe('map tile source', () => {
  it('uses https, has the tile placeholders and shows a credit', () => {
    expect(TILE_SOURCE.url.startsWith('https://')).toBe(true)
    for (const p of ['{z}', '{x}', '{y}']) expect(TILE_SOURCE.url).toContain(p)
    expect(TILE_SOURCE.attribution).toContain('OpenStreetMap')
    expect(TILE_SOURCE.attribution).toContain('/copyright')
  })
})
