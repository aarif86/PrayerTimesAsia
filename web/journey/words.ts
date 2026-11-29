/**
 * Words for the Journey Prayer Planner page. English first, Malay and Indonesian after.
 * {a} {b} {c} are filled in by the page. Public copy rule kept: plain sentences, no colons or dashes.
 * The Malay and Indonesian lines are drafts that need a native read.
 * The travel prayer card (travelH, travelP) is neutral on purpose and needs the ustaz to check it.
 */
export type JLang = 'en' | 'ms' | 'id'

export interface JWords {
  locale: string
  clock24: boolean
  names: Record<'fajr' | 'sunrise' | 'dhuhr' | 'asr' | 'maghrib' | 'isha', string>
  /** The page */
  title: string; desc: string; eyebrow: string; h1: string; lead: string; steps: string; footFollow: string
  home: string; crumb: string; open: string; theme: string; about: string; sources: string; privacy: string; nasar: string
  /** The form */
  flight: string; from: string; to: string; takesOff: string; lands: string; localHint: string; cityHint: string
  cityPlaceholder: string; noCity: string; addFlight: string; removeFlight: string; example: string; clear: string; show: string
  connecting: string
  /** Problems */
  errCity: string; errTimes: string; errTooLong: string; errLayover: string; errWhen: string; errStop: string; noscript: string
  /** Results */
  summary: string; picH: string; picNote: string; rowWhere: string; rowPrayer: string; air: string; ground: string; layover: string
  prayersH: string; noFard: string; begins: string; ends: string; badgeAir: string; badgePart: string; badgeGround: string
  pBefore: string; pAir: string; pLayover: string; pAfter: string; afterTakeoff: string; beforeLanding: string
  qibla: string; qiblaNote: string; startedEarlier: string; continues: string;
  estimateH: string; estimateP: string; travelH: string; travelP: string; appH: string; appP: string; appBtn: string
  print: string; copy: string; copied: string; hours: string; minutes: string
  compass: string[]
  /** Version 2 words. Hero, action line, countdown, map, first screen. */
  nextH: string; stepsH: string; cdBegins: string; cdEnds: string; cdStarted: string; days: string
  schoolH: string; schoolJamak: string; schoolHanafi: string; startH: string; startAirport: string; leaveAt: string; leaveHint: string; startTakeoff: string
  pairT: string; prayT: string; pairIn: string; untilLine: string; winLine: string; fromLine: string; rk: string; rakaatH: string
  notFar: string; earlierNote: string; noJoinHanafi: string; settleNote: string; planNote: string; noStep: string; flying: string
  mapH: string; mapNote: string; mapAria: string; pinAirport: string; pinStop: string; mapLoading: string; mapFail: string
  how1H: string; how1P: string; how2H: string; how2P: string; how3H: string; how3P: string; privacyNote: string; startMine: string
}

const EN: JWords = {
  locale: 'en-GB', clock24: false,
  names: { fajr: 'Fajr', sunrise: 'Sunrise', dhuhr: 'Dhuhr', asr: 'Asr', maghrib: 'Maghrib', isha: 'Isha' },
  title: 'Journey Prayer Planner | Prayer Times Asia',
  desc: 'Free planner for flights. Enter your cities and flight times and see which prayer times fall in the air, at the airport or on the ground. Always follow your local religious authority.',
  eyebrow: 'Free tool', h1: 'Journey Prayer Planner',
  lead: 'Flying soon? Enter your cities and flight times and see which prayer times fall before takeoff, in the air, during a stopover and after landing.',
  steps: 'Use the local time of each city, the same as printed on your ticket.',
  footFollow: 'Always follow your local religious authority.',
  home: 'Home', crumb: 'Journey Prayer Planner', open: 'Open the app', theme: 'Switch between light and dark',
  about: 'How we work out the times', sources: 'Where our times come from', privacy: 'Privacy', nasar: 'Built fisabilillah in Singapore by',
  flight: 'Flight {a}', from: 'From', to: 'To', takesOff: 'Takes off', lands: 'Lands', localHint: 'Local time in {a}', cityHint: 'Start typing a city',
  cityPlaceholder: 'Type a city', noCity: 'No city found. Try a bigger city nearby.', addFlight: 'Add a connecting flight', removeFlight: 'Remove this flight',
  example: 'Try an example', clear: 'Start again', show: 'Show my prayer times', connecting: 'Connecting from {a}',
  errCity: 'Please choose a city from the list for every flight.', errTimes: 'Please fill in the takeoff and landing times.',
  errTooLong: 'That flight looks longer than 30 hours. Please check the times.', errLayover: 'The next flight must take off after the one before lands.',
  errWhen: 'Landing must be after takeoff. Please check the times and cities.',
  errStop: 'A stopover can be up to 3 days and a whole trip up to 10 days. Please check the dates.',
  noscript: 'JavaScript is needed for this planner. It runs on your device and sends nothing anywhere.',
  summary: '{a} in the air · {b} from takeoff to landing',
  picH: 'Your journey at a glance', picNote: 'Times along the bar are in your first city. The bar shows where you are and which prayer time is in force.',
  rowWhere: 'Where you are', rowPrayer: 'Prayer time in force', air: 'In the air', ground: 'On the ground', layover: 'Stopover',
  prayersH: 'Your prayers on this journey', noFard: 'No obligatory prayer in this period.',
  begins: 'Time begins', ends: 'Time ends', badgeAir: 'Starts and ends in the air', badgePart: 'Includes time in the air', badgeGround: 'On the ground',
  pBefore: 'On the ground in {a} from {b} until takeoff at {c}', pAir: 'In the air from {a} to {b}', pLayover: 'During your stopover in {a}, from {b} to {c}',
  pAfter: 'On the ground in {a} from landing at {b} until {c}', afterTakeoff: '{a} after takeoff', beforeLanding: '{a} before landing',
  qibla: 'Qibla at that point is about {a} degrees from true north, {b}.', qiblaNote: 'Use the flight map on the seat screen or ask the cabin crew for the direction.',
  startedEarlier: 'Began before you left', continues: 'Carries on after you land',
  estimateH: 'About these times', estimateP: 'Times are worked out by calculation for each city, with the same method the app uses there. In the air the plane is placed on a straight path between the two cities, and the method of the nearer city is used, so those times are an estimate and may be a few minutes off. They can also differ by a minute or two from your local timetable.',
  travelH: 'Prayer while travelling', travelP: 'Scholars explain the details differently, including how to treat prayer times in the air and when a traveller starts to count. Please ask your own ustaz and follow your local religious authority.',
  appH: 'Take it with you', appP: 'The Prayer Times Asia app is free, with no ads. It has a Journey screen that lists what changes for each prayer when you travel.', appBtn: 'Open the web app',
  print: 'Print or save as PDF', copy: 'Copy a link to this plan', copied: 'Link copied', hours: '{a} h', minutes: '{a} min',
  compass: ['north', 'north east', 'east', 'south east', 'south', 'south west', 'west', 'north west'],
  nextH: 'Your next step', stepsH: 'Your plan in order', cdBegins: 'begins in {a}', cdEnds: 'ends in {a}', cdStarted: 'Your journey is under way', days: '{a} days',
  schoolH: 'Your school of thought', schoolJamak: 'Shafi\'i, Maliki or Hanbali (shorten and combine)', schoolHanafi: 'Hanafi (shorten only)',
  startH: 'You count as a traveller', startAirport: 'From when I leave my town', leaveAt: 'I leave my town at ({a} time)', leaveHint: 'Leave blank to use 3 hours before takeoff.', startTakeoff: 'From takeoff',
  pairT: 'Pray {a} and {b} together', prayT: 'Pray {a}', pairIn: 'Together in {a} time', untilLine: 'Until {a}', winLine: 'From {a} until {b}', fromLine: 'From {a}', rk: '{a} {b} rakaat', rakaatH: 'Rakaat when shortened',
  earlierNote: 'Prayers whose time ends before you count as a traveller are not listed. Pray those as usual.',
  notFar: 'This trip is shorter than {a} km, so the travel options may not apply. Pray as you usually do.',
  noJoinHanafi: 'In the Hanafi school a traveller shortens but does not combine, so each prayer is prayed in its own time.',
  settleNote: 'You stay a traveller for a stay of up to {a} days in one place.',
  planNote: 'These options follow the usual travel rules and are here for your ustaz to confirm. To delay a prayer to the second time, the intention is made while the first time is still in force. Fajr is never combined.',
  noStep: 'No prayer time falls on this journey. Your prayer cards are below.', flying: 'Flying',
  mapH: 'Your route', mapNote: 'Dots show where each prayer time begins. The path is a straight line between your cities, so it is an estimate. The map pictures come from OpenStreetMap, which sees the area shown. The times you type are not sent.',
  mapAria: 'Map of your route with a dot where each prayer time begins', pinAirport: 'Pray before takeoff', pinStop: 'Stopover', mapLoading: 'Loading the map', mapFail: 'The map could not load. Your plan is still below.',
  how1H: 'Pick your cities', how1P: 'Where you fly from and to, and any stopovers.',
  how2H: 'Add the flight times', how2P: 'Use the local times printed on your ticket.',
  how3H: 'See every prayer on the way', how3P: 'Before takeoff, in the air, at stopovers and after landing.',
  startMine: 'Enter my flight',
  privacyNote: 'Runs on your device. Your times and flight details are not sent anywhere. Only the map pictures come from OpenStreetMap.',
}

const MS: JWords = {
  locale: 'ms-MY', clock24: false,
  names: { fajr: 'Subuh', sunrise: 'Syuruk', dhuhr: 'Zohor', asr: 'Asar', maghrib: 'Maghrib', isha: 'Isyak' },
  title: 'Perancang Solat Perjalanan | Prayer Times Asia',
  desc: 'Perancang percuma untuk penerbangan. Masukkan bandar dan masa penerbangan anda, dan lihat waktu solat yang jatuh di udara, di lapangan terbang atau di darat. Sentiasa ikut pihak berkuasa agama tempatan anda.',
  eyebrow: 'Alat percuma', h1: 'Perancang Solat Perjalanan',
  lead: 'Akan terbang tidak lama lagi? Masukkan bandar dan masa penerbangan anda, dan lihat waktu solat yang jatuh sebelum berlepas, di udara, semasa transit dan selepas mendarat.',
  steps: 'Gunakan waktu tempatan setiap bandar, sama seperti yang tercetak pada tiket anda.',
  footFollow: 'Sentiasa ikut pihak berkuasa agama tempatan anda.',
  home: 'Utama', crumb: 'Perancang Solat Perjalanan', open: 'Buka aplikasi', theme: 'Tukar antara cerah dan gelap',
  about: 'Cara kami mengira waktu', sources: 'Sumber waktu kami', privacy: 'Privasi', nasar: 'Dibina fisabilillah di Singapura oleh',
  flight: 'Penerbangan {a}', from: 'Dari', to: 'Ke', takesOff: 'Berlepas', lands: 'Mendarat', localHint: 'Waktu tempatan di {a}', cityHint: 'Mula menaip nama bandar',
  cityPlaceholder: 'Taip nama bandar', noCity: 'Bandar tidak ditemui. Cuba bandar yang lebih besar berdekatan.', addFlight: 'Tambah penerbangan sambungan', removeFlight: 'Buang penerbangan ini',
  example: 'Cuba satu contoh', clear: 'Mula semula', show: 'Tunjukkan waktu solat saya', connecting: 'Sambungan dari {a}',
  errCity: 'Sila pilih bandar daripada senarai untuk setiap penerbangan.', errTimes: 'Sila isi masa berlepas dan masa mendarat.',
  errTooLong: 'Penerbangan itu nampaknya lebih 30 jam. Sila semak masa.', errLayover: 'Penerbangan seterusnya mesti berlepas selepas penerbangan sebelumnya mendarat.',
  errWhen: 'Masa mendarat mesti selepas masa berlepas. Sila semak masa dan bandar.',
  errStop: 'Transit boleh sehingga 3 hari dan seluruh perjalanan sehingga 10 hari. Sila semak tarikh.',
  noscript: 'JavaScript diperlukan untuk perancang ini. Ia berjalan pada peranti anda dan tidak menghantar apa-apa ke mana-mana.',
  summary: '{a} di udara · {b} dari berlepas hingga mendarat',
  picH: 'Perjalanan anda sekilas pandang', picNote: 'Masa pada bar ialah waktu di bandar pertama anda. Bar menunjukkan di mana anda berada dan waktu solat yang sedang berjalan.',
  rowWhere: 'Anda berada di', rowPrayer: 'Waktu solat sedang berjalan', air: 'Di udara', ground: 'Di darat', layover: 'Transit',
  prayersH: 'Solat anda sepanjang perjalanan', noFard: 'Tiada solat fardu dalam tempoh ini.',
  begins: 'Waktu bermula', ends: 'Waktu tamat', badgeAir: 'Bermula dan tamat di udara', badgePart: 'Termasuk masa di udara', badgeGround: 'Di darat',
  pBefore: 'Di darat di {a} dari {b} hingga berlepas pada {c}', pAir: 'Di udara dari {a} hingga {b}', pLayover: 'Semasa transit di {a}, dari {b} hingga {c}',
  pAfter: 'Di darat di {a} dari mendarat pada {b} hingga {c}', afterTakeoff: '{a} selepas berlepas', beforeLanding: '{a} sebelum mendarat',
  qibla: 'Kiblat pada titik itu kira-kira {a} darjah dari utara sebenar, {b}.', qiblaNote: 'Gunakan peta penerbangan pada skrin tempat duduk atau tanya anak kapal untuk arahnya.',
  startedEarlier: 'Bermula sebelum anda bertolak', continues: 'Berterusan selepas anda mendarat', 
  estimateH: 'Tentang waktu ini', estimateP: 'Waktu dikira untuk setiap bandar, dengan kaedah yang sama seperti aplikasi di sana. Di udara, pesawat diletakkan pada laluan lurus antara dua bandar, dan kaedah bandar yang lebih dekat digunakan, jadi waktu itu hanya anggaran dan mungkin berbeza beberapa minit. Ia juga boleh berbeza seminit dua daripada jadual tempatan anda.',
  travelH: 'Solat semasa bermusafir', travelP: 'Para ulama menjelaskan perinciannya dengan cara yang berbeza, termasuk cara menilai waktu solat di udara dan bila seorang musafir mula dikira. Sila tanya ustaz anda dan ikut pihak berkuasa agama tempatan anda.',
  appH: 'Bawa bersama anda', appP: 'Aplikasi Prayer Times Asia percuma, tanpa iklan. Ada skrin Perjalanan yang menyenaraikan apa yang berubah bagi setiap solat apabila anda bermusafir.', appBtn: 'Buka aplikasi web',
  print: 'Cetak atau simpan sebagai PDF', copy: 'Salin pautan rancangan ini', copied: 'Pautan disalin', hours: '{a} j', minutes: '{a} min',
  compass: ['utara', 'timur laut', 'timur', 'tenggara', 'selatan', 'barat daya', 'barat', 'barat laut'],
  nextH: 'Langkah seterusnya', stepsH: 'Rancangan anda mengikut turutan', cdBegins: 'bermula dalam {a}', cdEnds: 'tamat dalam {a}', cdStarted: 'Perjalanan anda sedang berlangsung', days: '{a} hari',
  schoolH: 'Mazhab anda', schoolJamak: 'Syafie, Maliki atau Hanbali (qasar dan jamak)', schoolHanafi: 'Hanafi (qasar sahaja)',
  startH: 'Anda dikira musafir', startAirport: 'Dari saya keluar dari bandar saya', leaveAt: 'Saya keluar dari bandar pada (waktu {a})', leaveHint: 'Biarkan kosong untuk guna 3 jam sebelum berlepas.', startTakeoff: 'Dari berlepas',
  pairT: 'Solat {a} dan {b} bersama', prayT: 'Solat {a}', pairIn: 'Bersama dalam waktu {a}', untilLine: 'Hingga {a}', winLine: 'Dari {a} hingga {b}', fromLine: 'Dari {a}', rk: '{a} {b} rakaat', rakaatH: 'Rakaat apabila diqasarkan',
  earlierNote: 'Solat yang waktunya tamat sebelum anda dikira musafir tidak disenaraikan. Tunaikan solat itu seperti biasa.',
  notFar: 'Perjalanan ini kurang daripada {a} km, jadi pilihan musafir mungkin tidak terpakai. Solat seperti biasa.',
  noJoinHanafi: 'Dalam mazhab Hanafi seorang musafir mengqasarkan tetapi tidak menjamakkan, jadi setiap solat dilakukan dalam waktunya sendiri.',
  settleNote: 'Anda kekal musafir bagi penginapan sehingga {a} hari di satu tempat.',
  planNote: 'Pilihan ini mengikut peraturan musafir yang lazim dan untuk disahkan oleh ustaz anda. Untuk melewatkan solat ke waktu kedua, niat dibuat semasa waktu pertama masih ada. Subuh tidak pernah dijamakkan.',
  noStep: 'Tiada waktu solat jatuh dalam perjalanan ini. Kad solat anda ada di bawah.', flying: 'Terbang',
  mapH: 'Laluan anda', mapNote: 'Titik menunjukkan di mana setiap waktu solat bermula. Laluan ialah garis lurus antara bandar anda, jadi ia hanya anggaran. Gambar peta datang daripada OpenStreetMap, yang melihat kawasan yang dipaparkan. Masa yang anda taip tidak dihantar.',
  mapAria: 'Peta laluan anda dengan satu titik di mana setiap waktu solat bermula', pinAirport: 'Solat sebelum berlepas', pinStop: 'Transit', mapLoading: 'Memuatkan peta', mapFail: 'Peta tidak dapat dimuatkan. Rancangan anda masih ada di bawah.',
  how1H: 'Pilih bandar anda', how1P: 'Dari mana dan ke mana anda terbang, dan sebarang transit.',
  how2H: 'Isi masa penerbangan', how2P: 'Guna waktu tempatan yang tercetak pada tiket anda.',
  how3H: 'Lihat setiap solat sepanjang jalan', how3P: 'Sebelum berlepas, di udara, semasa transit dan selepas mendarat.',
  startMine: 'Masukkan penerbangan saya',
  privacyNote: 'Berjalan pada peranti anda. Masa dan butiran penerbangan anda tidak dihantar ke mana-mana. Hanya gambar peta datang daripada OpenStreetMap.',
}

const ID: JWords = {
  locale: 'id-ID', clock24: true,
  names: { fajr: 'Subuh', sunrise: 'Terbit', dhuhr: 'Dzuhur', asr: 'Ashar', maghrib: 'Maghrib', isha: 'Isya' },
  title: 'Perencana Salat Perjalanan | Prayer Times Asia',
  desc: 'Perencana gratis untuk penerbangan. Masukkan kota dan jam penerbangan Anda, lalu lihat waktu salat yang jatuh di udara, di bandara, atau di darat. Selalu ikuti otoritas agama setempat Anda.',
  eyebrow: 'Alat gratis', h1: 'Perencana Salat Perjalanan',
  lead: 'Akan terbang? Masukkan kota dan jam penerbangan Anda, lalu lihat waktu salat yang jatuh sebelum lepas landas, di udara, saat transit, dan setelah mendarat.',
  steps: 'Gunakan jam setempat tiap kota, sama seperti yang tertera pada tiket Anda.',
  footFollow: 'Selalu ikuti otoritas agama setempat Anda.',
  home: 'Beranda', crumb: 'Perencana Salat Perjalanan', open: 'Buka aplikasi', theme: 'Ganti antara terang dan gelap',
  about: 'Cara kami menghitung waktu', sources: 'Sumber waktu kami', privacy: 'Privasi', nasar: 'Dibuat fisabilillah di Singapura oleh',
  flight: 'Penerbangan {a}', from: 'Dari', to: 'Ke', takesOff: 'Lepas landas', lands: 'Mendarat', localHint: 'Jam setempat di {a}', cityHint: 'Mulai ketik nama kota',
  cityPlaceholder: 'Ketik nama kota', noCity: 'Kota tidak ditemukan. Coba kota yang lebih besar di dekatnya.', addFlight: 'Tambah penerbangan lanjutan', removeFlight: 'Hapus penerbangan ini',
  example: 'Coba contoh', clear: 'Mulai lagi', show: 'Tampilkan waktu salat saya', connecting: 'Lanjutan dari {a}',
  errCity: 'Silakan pilih kota dari daftar untuk setiap penerbangan.', errTimes: 'Silakan isi jam lepas landas dan jam mendarat.',
  errTooLong: 'Penerbangan itu tampaknya lebih dari 30 jam. Silakan periksa jamnya.', errLayover: 'Penerbangan berikutnya harus lepas landas setelah penerbangan sebelumnya mendarat.',
  errWhen: 'Jam mendarat harus setelah jam lepas landas. Silakan periksa jam dan kotanya.',
  errStop: 'Transit bisa sampai 3 hari dan seluruh perjalanan sampai 10 hari. Silakan periksa tanggalnya.',
  noscript: 'JavaScript diperlukan untuk perencana ini. Perencana ini berjalan di perangkat Anda dan tidak mengirim apa pun ke mana pun.',
  summary: '{a} di udara · {b} dari lepas landas sampai mendarat',
  picH: 'Perjalanan Anda sekilas', picNote: 'Jam pada bilah adalah jam di kota pertama Anda. Bilah menunjukkan di mana Anda berada dan waktu salat yang sedang berjalan.',
  rowWhere: 'Posisi Anda', rowPrayer: 'Waktu salat yang berjalan', air: 'Di udara', ground: 'Di darat', layover: 'Transit',
  prayersH: 'Salat Anda selama perjalanan', noFard: 'Tidak ada salat wajib pada periode ini.',
  begins: 'Waktu mulai', ends: 'Waktu berakhir', badgeAir: 'Mulai dan berakhir di udara', badgePart: 'Termasuk waktu di udara', badgeGround: 'Di darat',
  pBefore: 'Di darat di {a} dari {b} sampai lepas landas pukul {c}', pAir: 'Di udara dari {a} sampai {b}', pLayover: 'Saat transit di {a}, dari {b} sampai {c}',
  pAfter: 'Di darat di {a} sejak mendarat pukul {b} sampai {c}', afterTakeoff: '{a} setelah lepas landas', beforeLanding: '{a} sebelum mendarat',
  qibla: 'Kiblat di titik itu sekitar {a} derajat dari utara sejati, {b}.', qiblaNote: 'Gunakan peta penerbangan di layar kursi atau tanyakan arahnya kepada awak kabin.',
  startedEarlier: 'Mulai sebelum Anda berangkat', continues: 'Berlanjut setelah Anda mendarat',
  estimateH: 'Tentang waktu ini', estimateP: 'Waktu dihitung untuk setiap kota, dengan metode yang sama seperti aplikasi di sana. Di udara, pesawat diletakkan pada jalur lurus antara dua kota, dan metode kota yang lebih dekat dipakai, jadi waktunya hanya perkiraan dan bisa selisih beberapa menit. Waktunya juga bisa selisih satu dua menit dari jadwal setempat Anda.',
  travelH: 'Salat saat bepergian', travelP: 'Para ulama menjelaskan rinciannya secara berbeda, termasuk cara menilai waktu salat di udara dan kapan seorang musafir mulai dihitung. Silakan tanya ustaz Anda dan ikuti otoritas agama setempat Anda.',
  appH: 'Bawa bersama Anda', appP: 'Aplikasi Prayer Times Asia gratis, tanpa iklan. Ada layar Perjalanan yang mencantumkan apa yang berubah untuk setiap salat saat Anda bepergian.', appBtn: 'Buka aplikasi web',
  print: 'Cetak atau simpan sebagai PDF', copy: 'Salin tautan rencana ini', copied: 'Tautan disalin', hours: '{a} j', minutes: '{a} mnt',
  compass: ['utara', 'timur laut', 'timur', 'tenggara', 'selatan', 'barat daya', 'barat', 'barat laut'],
  nextH: 'Langkah berikutnya', stepsH: 'Rencana Anda berurutan', cdBegins: 'dimulai dalam {a}', cdEnds: 'berakhir dalam {a}', cdStarted: 'Perjalanan Anda sedang berlangsung', days: '{a} hari',
  schoolH: 'Mazhab Anda', schoolJamak: 'Syafi\'i, Maliki atau Hanbali (qasar dan jamak)', schoolHanafi: 'Hanafi (qasar saja)',
  startH: 'Anda dihitung musafir', startAirport: 'Dari saya keluar dari kota saya', leaveAt: 'Saya keluar dari kota pada (jam {a})', leaveHint: 'Kosongkan untuk memakai 3 jam sebelum lepas landas.', startTakeoff: 'Dari lepas landas',
  pairT: 'Salat {a} dan {b} bersama', prayT: 'Salat {a}', pairIn: 'Bersama dalam waktu {a}', untilLine: 'Sampai {a}', winLine: 'Dari {a} sampai {b}', fromLine: 'Dari {a}', rk: '{a} {b} rakaat', rakaatH: 'Rakaat saat diqasar',
  earlierNote: 'Salat yang waktunya berakhir sebelum Anda dihitung musafir tidak dicantumkan. Tunaikan salat itu seperti biasa.',
  notFar: 'Perjalanan ini kurang dari {a} km, jadi pilihan musafir mungkin tidak berlaku. Salat seperti biasa.',
  noJoinHanafi: 'Dalam mazhab Hanafi seorang musafir mengqasar tetapi tidak menjamak, jadi setiap salat dilakukan pada waktunya sendiri.',
  settleNote: 'Anda tetap musafir untuk tinggal sampai {a} hari di satu tempat.',
  planNote: 'Pilihan ini mengikuti aturan musafir yang lazim dan untuk dipastikan oleh ustaz Anda. Untuk mengakhirkan salat ke waktu kedua, niat dibuat saat waktu pertama masih ada. Subuh tidak pernah dijamak.',
  noStep: 'Tidak ada waktu salat yang jatuh pada perjalanan ini. Kartu salat Anda ada di bawah.', flying: 'Terbang',
  mapH: 'Rute Anda', mapNote: 'Titik menunjukkan di mana setiap waktu salat dimulai. Jalurnya garis lurus antara kota Anda, jadi hanya perkiraan. Gambar peta berasal dari OpenStreetMap, yang melihat area yang ditampilkan. Jam yang Anda ketik tidak dikirim.',
  mapAria: 'Peta rute Anda dengan satu titik di mana setiap waktu salat dimulai', pinAirport: 'Salat sebelum lepas landas', pinStop: 'Transit', mapLoading: 'Memuat peta', mapFail: 'Peta tidak dapat dimuat. Rencana Anda masih ada di bawah.',
  how1H: 'Pilih kota Anda', how1P: 'Dari mana dan ke mana Anda terbang, dan transit jika ada.',
  how2H: 'Isi jam penerbangan', how2P: 'Pakai jam setempat yang tertera pada tiket Anda.',
  how3H: 'Lihat setiap salat di perjalanan', how3P: 'Sebelum lepas landas, di udara, saat transit, dan setelah mendarat.',
  startMine: 'Masukkan penerbangan saya',
  privacyNote: 'Berjalan di perangkat Anda. Jam dan rincian penerbangan Anda tidak dikirim ke mana pun. Hanya gambar peta yang berasal dari OpenStreetMap.',
}

export const JOURNEY_WORDS: Record<JLang, JWords> = { en: EN, ms: MS, id: ID }
export const JOURNEY_DIR: Record<JLang, string> = { en: 'journey-planner', ms: 'ms/perancang-perjalanan', id: 'id/perencana-perjalanan' }
