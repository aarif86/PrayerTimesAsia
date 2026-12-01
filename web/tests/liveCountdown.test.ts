import { describe, expect, it } from 'vitest'
import { short } from '../src/ui/common'
import { shortLeft } from '../src/screen/model'

describe('last 5 minutes count live in m:ss', () => {
  it('web app', () => {
    expect(short(299_000)).toBe('4:59')
    expect(short(300_000)).toBe('5:00')
    expect(short(23_000)).toBe('0:23')
    expect(short(301_000)).toBe('6m')
    expect(short(3_600_000)).toBe('1h 0m')
  })
  it('mosque screen', () => {
    expect(shortLeft(240_000)).toBe('4:00')
    expect(shortLeft(40 * 60_000)).toBe('40m')
  })
})
