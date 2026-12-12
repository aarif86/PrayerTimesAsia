import { FUN_MODES, type FunMode } from '../core/funLines'
import { tr } from '../core/appWords'
import { store, useStore } from '../services/store'
import { SelectItem } from './common'

/** The name of each fun reminder style, as Settings and Alerts show it. */
export const funLabel = (m: FunMode) => {
  if (m === 'surprise') return tr('settings.funSurprise')
  if (m === 'plain') return tr('settings.funPlain')
  if (m === 'rhyme') return tr('settings.funRhyme')
  if (m === 'bulletin') return tr('settings.funBulletin')
  if (m === 'sun') return tr('settings.funSun')
  return m === 'barakah' ? tr('settings.funBarakah') : tr('settings.funArabic')
}

/** The fun reminders picker. It lives in Alerts and alarms, under Reminders. */
export function FunPicker() {
  const p = useStore().prefs
  return (
    <SelectItem label={tr('settings.funReminders')} value={p.funReminders}
      options={FUN_MODES.map((m) => ({ value: m, label: funLabel(m) }))}
      onChange={(v) => store.update((x) => { x.funReminders = v as FunMode })} />
  )
}
