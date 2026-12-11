import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { describe, expect, it } from 'vitest'
import { AZAN_VOICES } from '../src/services/azan'

describe('azan voice list', () => {
  it('matches testdata/azan-voices.json (the same list on every app)', () => {
    const shared = JSON.parse(readFileSync(resolve(__dirname, '../../testdata/azan-voices.json'), 'utf8'))
    expect([...AZAN_VOICES]).toEqual(shared.voices.map((v: { id: string }) => v.id))
  })
})
