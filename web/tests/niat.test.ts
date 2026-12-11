import { describe, expect, it } from 'vitest'
import { niatDelay, niatPrayers, pairOf } from '../src/core/niat'

describe('niat for joined prayers', () => {
  it('early Zohor and Asar use jam taqdim', () => {
    const [z, a] = niatPrayers('zuhr', 'early')
    expect(z.arabic).toBe('أُصَلِّي فَرْضَ الظُّهْرِ رَكْعَتَيْنِ جَمْعَ تَقْدِيمٍ لِلّٰهِ تَعَالَى')
    expect(a.arabic).toContain('الْعَصْرِ')
    expect(a.rumi).toBe("Usolli fardhal 'asri rak'ataini jam'a taqdimin lillahi ta'ala")
  })
  it('later uses jam takhir and Maghrib is three rakaat', () => {
    const [m, i] = niatPrayers('maghrib', 'later')
    expect(m.rakaat).toBe(3)
    expect(i.rakaat).toBe(2)
    expect(m.arabic).toContain('جَمْعَ تَأْخِيرٍ')
  })
  it('delay niat', () => {
    expect(niatDelay('zuhr').arabic).toBe('نَوَيْتُ تَأْخِيرَ الظُّهْرِ إِلَى الْعَصْرِ لِلّٰهِ تَعَالَى')
    expect(pairOf('isha')).toBe('maghrib')
    expect(pairOf('fajr')).toBeNull()
  })
})
