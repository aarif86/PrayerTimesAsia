import { describe, expect, it } from 'vitest'
import { customAngles, customMethodID, methodWithId } from '../src/core/methods'

describe('my own angles', () => {
  it('round trips the angles through the method id', () => {
    expect(customMethodID(12, 17.5)).toBe('custom-12-17.5')
    expect(customAngles('custom-12-17.5')).toEqual([12, 17.5])
    const m = methodWithId('custom-15-14')
    expect(m?.fajrAngle).toBe(15)
    expect(m?.ishaAngle).toBe(14)
  })
  it('refuses nonsense', () => {
    expect(customAngles('custom-5-17')).toBeNull()
    expect(customAngles('custom-18-99')).toBeNull()
    expect(customAngles('custom-18.3-17')).toBeNull()
    expect(methodWithId('custom-x-y')).toBeUndefined()
  })
})
