import Foundation

/// Janazah prayer texts: Arabic and rumi. Same in every language. Mirror of web/src/core/janazahText.ts.
enum JanazahText {
    struct Line { let ar: String, ru: String }
    enum Gender { case group, man, woman }

    static let fatihah = Line(
        ar: "بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ. الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ. الرَّحْمَنِ الرَّحِيمِ. مَالِكِ يَوْمِ الدِّينِ. إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ. اهْدِنَا الصِّرَاطَ الْمُسْتَقِيمَ. صِرَاطَ الَّذِينَ أَنْعَمْتَ عَلَيْهِمْ غَيْرِ الْمَغْضُوبِ عَلَيْهِمْ وَلَا الضَّالِّينَ",
        ru: "Bismillahir rahmanir rahim. Alhamdu lillahi rabbil alamin. Ar-rahmanir rahim. Maliki yawmid din. Iyyaka na'budu wa iyyaka nasta'in. Ihdinas siratal mustaqim. Siratal ladhina an'amta alayhim, ghayril maghdubi alayhim wa lad-dallin.")
    static let selawat = Line(
        ar: "اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ كَمَا صَلَّيْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ إِنَّكَ حَمِيدٌ مَجِيدٌ. اللَّهُمَّ بَارِكْ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ كَمَا بَارَكْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ إِنَّكَ حَمِيدٌ مَجِيدٌ",
        ru: "Allahumma salli ala Muhammad wa ala ali Muhammad, kama sallayta ala Ibrahim wa ala ali Ibrahim, innaka hamidun majid. Allahumma barik ala Muhammad wa ala ali Muhammad, kama barakta ala Ibrahim wa ala ali Ibrahim, innaka hamidun majid.")
    /// Said with the first takbir. Wording from muslim.sg. The niat itself is in the heart.
    static func niat(_ g: Gender) -> Line {
        switch g {
        case .group: return Line(ar: "أُصَلِّي عَلَى هَؤُلَاءِ الْأَمْوَاتِ أَرْبَعَ تَكْبِيرَاتٍ فَرْضَ كِفَايَةٍ لِلَّهِ تَعَالَى", ru: "Usalli 'ala ha'ula'il amwat arba'a takbiratin fardha kifayah lillahi ta'ala.")
        case .man: return Line(ar: "أُصَلِّي عَلَى هَذَا الْمَيِّتِ أَرْبَعَ تَكْبِيرَاتٍ فَرْضَ كِفَايَةٍ لِلَّهِ تَعَالَى", ru: "Usalli 'ala hadzal mayyiti arba'a takbiratin fardha kifayah lillahi ta'ala.")
        case .woman: return Line(ar: "أُصَلِّي عَلَى هَذِهِ الْمَيِّتَةِ أَرْبَعَ تَكْبِيرَاتٍ فَرْضَ كِفَايَةٍ لِلَّهِ تَعَالَى", ru: "Usalli 'ala hadzihil mayyitah arba'a takbiratin fardha kifayah lillahi ta'ala.")
        }
    }
    static func deceased(_ g: Gender) -> Line {
        switch g {
        case .group: return Line(
            ar: "اللَّهُمَّ اغْفِرْ لَهُمْ وَارْحَمْهُمْ وَعَافِهِمْ وَاعْفُ عَنْهُمْ وَأَكْرِمْ نُزُلَهُمْ وَوَسِّعْ مُدْخَلَهُمْ وَاغْسِلْهُمْ بِالْمَاءِ وَالثَّلْجِ وَالْبَرَدِ وَنَقِّهِمْ مِنَ الْخَطَايَا كَمَا نَقَّيْتَ الثَّوْبَ الأَبْيَضَ مِنَ الدَّنَسِ وَأَبْدِلْهُمْ دَارًا خَيْرًا مِنْ دَارِهِمْ وَأَهْلًا خَيْرًا مِنْ أَهْلِهِمْ وَأَزْوَاجًا خَيْرًا مِنْ أَزْوَاجِهِمْ وَأَدْخِلْهُمُ الْجَنَّةَ وَأَعِذْهُمْ مِنْ عَذَابِ الْقَبْرِ وَعَذَابِ النَّارِ",
            ru: "Allahummaghfir lahum warhamhum wa 'afihim wa'fu 'anhum, wa akrim nuzulahum wa wassi' mudkhalahum, waghsilhum bil-ma'i wath-thalji wal-barad, wa naqqihim minal khataya kama naqqaytath-thawbal abyada minad-danas, wa abdilhum daran khayran min darihim, wa ahlan khayran min ahlihim, wa azwajan khayran min azwajihim, wa adkhilhumul jannata, wa a'idhhum min 'adhabil qabri wa 'adhabin nar.")
        case .man: return Line(
            ar: "اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ وَعَافِهِ وَاعْفُ عَنْهُ وَأَكْرِمْ نُزُلَهُ وَوَسِّعْ مُدْخَلَهُ وَاغْسِلْهُ بِالْمَاءِ وَالثَّلْجِ وَالْبَرَدِ وَنَقِّهِ مِنَ الْخَطَايَا كَمَا نَقَّيْتَ الثَّوْبَ الأَبْيَضَ مِنَ الدَّنَسِ وَأَبْدِلْهُ دَارًا خَيْرًا مِنْ دَارِهِ وَأَهْلًا خَيْرًا مِنْ أَهْلِهِ وَزَوْجًا خَيْرًا مِنْ زَوْجِهِ وَأَدْخِلْهُ الْجَنَّةَ وَأَعِذْهُ مِنْ عَذَابِ الْقَبْرِ وَعَذَابِ النَّارِ",
            ru: "Allahummaghfir lahu warhamhu wa 'afihi wa'fu 'anhu, wa akrim nuzulahu wa wassi' mudkhalahu, waghsilhu bil-ma'i wath-thalji wal-barad, wa naqqihi minal khataya kama naqqaytath-thawbal abyada minad-danas, wa abdilhu daran khayran min darihi, wa ahlan khayran min ahlihi, wa zawjan khayran min zawjihi, wa adkhilhul jannata, wa a'idhhu min 'adhabil qabri wa 'adhabin nar.")
        case .woman: return Line(
            ar: "اللَّهُمَّ اغْفِرْ لَهَا وَارْحَمْهَا وَعَافِهَا وَاعْفُ عَنْهَا وَأَكْرِمْ نُزُلَهَا وَوَسِّعْ مُدْخَلَهَا وَاغْسِلْهَا بِالْمَاءِ وَالثَّلْجِ وَالْبَرَدِ وَنَقِّهَا مِنَ الْخَطَايَا كَمَا نَقَّيْتَ الثَّوْبَ الأَبْيَضَ مِنَ الدَّنَسِ وَأَبْدِلْهَا دَارًا خَيْرًا مِنْ دَارِهَا وَأَهْلًا خَيْرًا مِنْ أَهْلِهَا وَزَوْجًا خَيْرًا مِنْ زَوْجِهَا وَأَدْخِلْهَا الْجَنَّةَ وَأَعِذْهَا مِنْ عَذَابِ الْقَبْرِ وَعَذَابِ النَّارِ",
            ru: "Allahummaghfir laha warhamha wa 'afiha wa'fu 'anha, wa akrim nuzulaha wa wassi' mudkhalaha, waghsilha bil-ma'i wath-thalji wal-barad, wa naqqiha minal khataya kama naqqaytath-thawbal abyada minad-danas, wa abdilha daran khayran min dariha, wa ahlan khayran min ahliha, wa zawjan khayran min zawjiha, wa adkhilhal jannata, wa a'idhha min 'adhabil qabri wa 'adhabin nar.")
        }
    }
    /// Short dua for the one who passed, as muslim.sg teaches it. The start of the full one.
    static func short(_ g: Gender) -> Line {
        switch g {
        case .group: return Line(ar: "اللَّهُمَّ اغْفِرْ لَهُمْ وَارْحَمْهُمْ وَعَافِهِمْ وَاعْفُ عَنْهُمْ", ru: "Allahummaghfir lahum warhamhum, wa 'afihim wa'fu 'anhum.")
        case .man: return Line(ar: "اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ وَعَافِهِ وَاعْفُ عَنْهُ", ru: "Allahummaghfir lahu warhamhu, wa 'afihi wa'fu 'anhu.")
        case .woman: return Line(ar: "اللَّهُمَّ اغْفِرْ لَهَا وَارْحَمْهَا وَعَافِهَا وَاعْفُ عَنْهَا", ru: "Allahummaghfir laha warhamha, wa 'afiha wa'fu 'anha.")
        }
    }
    static func all(_ g: Gender) -> Line {
        switch g {
        case .group: return Line(ar: "اللَّهُمَّ لَا تَحْرِمْنَا أَجْرَهُمْ وَلَا تَفْتِنَّا بَعْدَهُمْ وَاغْفِرْ لَنَا وَلَهُمْ", ru: "Allahumma la tahrimna ajrahum wa la taftinna ba'dahum, waghfir lana wa lahum.")
        case .man: return Line(ar: "اللَّهُمَّ لَا تَحْرِمْنَا أَجْرَهُ وَلَا تَفْتِنَّا بَعْدَهُ وَاغْفِرْ لَنَا وَلَهُ", ru: "Allahumma la tahrimna ajrahu wa la taftinna ba'dahu, waghfir lana wa lahu.")
        case .woman: return Line(ar: "اللَّهُمَّ لَا تَحْرِمْنَا أَجْرَهَا وَلَا تَفْتِنَّا بَعْدَهَا وَاغْفِرْ لَنَا وَلَهَا", ru: "Allahumma la tahrimna ajraha wa la taftinna ba'daha, waghfir lana wa laha.")
        }
    }
    static let salam = Line(ar: "السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللَّهِ", ru: "Assalamu alaikum wa rahmatullah")
    static let alt = Line(ar: "رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ", ru: "Rabbana atina fid-dunya hasanah, wa fil-akhirati hasanah, wa qina adhaban-nar.")
}
