# Tracker sync between your devices (iPhone, iPad, Mac)

Owner decision 6 Dec 2026: the tracker is the person's own data, so it may sync through THEIR iCloud. We keep nothing and have no server.

How: a second iCloud Keychain item `tracker.v1` (kSecAttrSynchronizable, same way as the settings copy in SettingsBackup.swift). End-to-end encrypted by Apple. No sign in, no new capability or provisioning change. If iCloud Keychain is off, the copy stays on the device.

What travels (Core/TrackerMerge.swift): prayed, made up, sunnah ticks, woven threads kept (the larger number wins), Ramadan rugs earned.
What never travels: place, home, location, alerts, language, look, the usage-counts switch, rest days (haid, nifas, illness), the tracker pause and the Ramadan fast record (private to each device).

Opening the app merges (adds) what other devices ticked; threads never go down; a missed prayer never unweaves. Every settings save writes this device's tracker to the shared copy once it has read it, so an untick sticks here. Side effect: an untick is undone if another device still has the tick when it opens the app.
Clear my data removes the shared copy, but another device that still holds the data can share it again. Delete on every device to remove it fully.
Android: no cloud sync without an account; Auto Backup still restores settings and tracker on a new phone. Not changed here.
Not verified on a real pair of devices yet (needs two iPhones or an iPhone and a Mac on one Apple ID, iCloud Keychain on).
Privacy forms: Apple label stays "Data not collected" (we cannot read it); keep the line in the privacy page that the tracker can sync through your own iCloud.

Known limits (bug review 6 Dec 2026): two devices that each trimmed different old history keep the larger woven number, not the sum; a device that saves while another device's newer tick has not been read yet can hide it from a third device until that device saves again; threads from days older than a device's kept year are ignored when merging so they are not counted twice; a failed keychain read (phone locked) is retried at the next open.
