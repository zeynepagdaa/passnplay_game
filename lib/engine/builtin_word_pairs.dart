final Map<String, List<List<String>>> microCategories = {
  // --- DOĞA VE COĞRAFYA ---
  "Su Kütleleri": [
    ["Deniz", "Göl"], ["Nehir", "Dere"], ["Okyanus", "Körfez"], ["Şelale", "Gayzer"],
    ["Ege", "Akdeniz"], ["Karadeniz", "Marmara"], ["Atlantik", "Pasifik"], ["Nil", "Amazon"], ["Boğaz", "Haliç"]
  ],
  "Yeryüzü Şekilleri": [
    ["Dağ", "Vadi"], ["Ada", "Yarımada"], ["Volkan", "Mağara"], ["Buzul", "Çığ"], 
    ["Kum", "Çakıl"], ["Sahra", "Gobi"], ["Everest", "Alpler"], ["Kapadokya", "Pamukkale"], 
    ["Dağ", "Tepe"], ["Çöl", "Bozkır"], ["Orman", "Çöl"]
  ],
  "Hava Olayları": [
    ["Gökyüzü", "Bulut"], ["Yağmur", "Kar"], ["Şimşek", "Gök gürültüsü"], ["Fırtına", "Hortum"], 
    ["Sis", "Çiğ"], ["Rüzgar", "Sağanak"], ["Gökkuşağı", "Kutup ışığı"], ["Dolu", "Çiseleme"], 
    ["Şafak", "Alacakaranlık"], ["Gün batımı", "Dolunay"]
  ],
  "Uzay ve Astronomi": [
    ["Güneş", "Ay"], ["Yıldız", "Gezegen"], ["Dünya", "Mars"], ["Jüpiter", "Satürn"], 
    ["Galaksi", "Karadelik"], ["Uydu", "Roket"], ["Astronot", "Uzaylı"], ["Teleskop", "Mikroskop"], 
    ["Meteor", "Kuyruklu yıldız"], ["Ay", "Yıldız"], ["Güneş", "Ateş"]
  ],
  "Doğal Afetler": [
    ["Deprem", "Sel"], ["Heyelan", "Tsunami"], ["Kuraklık", "Don"]
  ],
  "Kıtalar ve Bölgeler": [
    ["Kuzey Kutbu", "Ekvator"], ["Avrupa", "Asya"], ["Afrika", "Antarktika"], ["Kuzey", "Güney"], 
    ["Doğu", "Batı"], ["Harita", "Küre"], ["Saat", "Pusula"], ["Kıta", "Ülke"]
  ],

  // --- BİTKİLER VE HAYVANLAR ---
  "Çiçekler": [
    ["Gül", "Lale"], ["Papatya", "Ayçiçeği"], ["Menekşe", "Sümbül"], ["Orkide", "Zambak"], 
    ["Lavanta", "Yasemin"], ["Nergis", "Kardelen"], ["Çiçek", "Buket"]
  ],
  "Ağaçlar": [
    ["Çam", "Selvi"], ["Meşe", "Kayın"], ["Çınar", "Kavak"], ["Palmiye", "Bambu"], 
    ["Fidan", "Tohum"], ["Yaprak", "Dal"], ["Kök", "Gövde"]
  ],
  "Süs Bitkileri ve Diğer": [
    ["Kaktüs", "Sukulent"], ["Çimen", "Yosun"], ["Sarmaşık", "Asma"], ["Saksı", "Vazo"]
  ],
  "Vahşi Doğa": [
    ["Aslan", "Kaplan"], ["Fil", "Gergedan"], ["Zürafa", "Deve"], ["Maymun", "Goril"], 
    ["Ayı", "Panda"], ["Zebra", "At"], ["Kanguru", "Koala"], ["Puma", "Leopar"], 
    ["Çita", "Jaguar"], ["Domuz", "Manda"], ["Dinozor", "Mamut"], ["Vaşak", "Pars"], 
    ["Lemur", "Vombat"], ["Antilop", "Bizon"], ["Sansar", "Gelincik"], ["Bukalemun", "Gecko"], 
    ["Piton", "Kobra"], ["Yılan", "Kertenkele"], ["Kurbağa", "Semender"], ["Tilki", "Çakal"], 
    ["Geyik", "Ceylan"], ["Sincap", "Fare"], ["Kirpi", "Köstebek"], ["Yarasa", "Kırlangıç"], 
    ["Su aygırı", "Mors"], ["Rakun", "Porsuk"], ["Kedi", "Aslan"]
  ],
  "Evcil Hayvanlar": [
    ["Kedi", "Tavşan"], ["Köpek", "Kurt"], ["Eşek", "Katır"], ["İnek", "Keçi"], 
    ["Koyun", "Lama"], ["Hamster", "Kobay"]
  ],
  "Kuş Türleri": [
    ["Horoz", "Ördek"], ["Kaz", "Kuğu"], ["Güvercin", "Martı"], ["Kartal", "Şahin"], 
    ["Baykuş", "Kuzgun"], ["Papağan", "Tukan"], ["Serçe", "Karga"], ["Leylek", "Flamingo"], 
    ["Penguen", "Fok"], ["Bıldırcın", "Keklik"], ["Pelikan", "Karabatak"], ["Sülün", "Tavus kuşu"], 
    ["Yalıçapkını", "Ağaçkakan"], ["Saka", "Bülbül"], ["Kumru", "Kanarya"], ["Çalıkuşu", "İbibik"], 
    ["Kuş", "Yarasa"]
  ],
  "Deniz Canlıları": [
    ["Yunus", "Balina"], ["Pirana", "Vatoz"], ["Kaplumbağa", "Timsah"], ["Denizanası", "Denizyıldızı"], 
    ["Yengeç", "Istakoz"], ["Sazan", "Alabalık"], ["Kılıç balığı", "Uskumru"], ["Mercan", "İstiridye"], 
    ["Balık", "Yunus"]
  ],
  "Böcekler ve Eklembacaklılar": [
    ["Kelebek", "Arı"], ["Karınca", "Cırcır böceği"], ["Örümcek", "Akrep"], ["Sivrisinek", "Kene"], 
    ["Salyangoz", "Solucan"], ["Kelebek", "Güve"], ["Karınca", "Termit"], ["Arı", "Eşek arısı"]
  ],

  // --- LOKASYONLAR VE YAPILAR ---
  "Türkiye'deki Şehirler": [
    ["İstanbul", "Ankara"], ["İzmir", "Antalya"], ["Bursa", "Manisa"], ["Trabzon", "Rize"], 
    ["Adana", "Mersin"], ["Eskişehir", "Kayseri"], ["Samsun", "Sinop"], ["Edirne", "Çanakkale"], 
    ["Van", "Erzurum"], ["Gaziantep", "Hatay"], ["Marmaris", "Fethiye"], ["Alanya", "Bodrum"], 
    ["Bolu", "Düzce"], ["Mardin", "Şanlıurfa"], ["Diyarbakır", "Malatya"]
  ],
  "Dünya Şehirleri": [
    ["Paris", "Roma"], ["Londra", "Berlin"], ["Tokyo", "Pekin"], ["New York", "Los Angeles"], 
    ["Venedik", "Floransa"], ["Barselona", "Madrid"], ["Viyana", "Prag"], ["Atina", "Selanik"], 
    ["Moskova", "Varşova"], ["Dubai", "Kahire"], ["Bangkok", "Singapur"], ["Sidney", "Melbourne"]
  ],
  "Ülkeler": [
    ["Türkiye", "Yunanistan"], ["Almanya", "Fransa"], ["İtalya", "İspanya"], ["Japonya", "Çin"], 
    ["Hindistan", "Pakistan"], ["Brezilya", "Arjantin"], ["Kenya", "Nijerya"], ["Rusya", "Ukrayna"], 
    ["Kanada", "Meksika"], ["İngiltere", "İrlanda"], ["İsveç", "Norveç"], ["Hollanda", "Belçika"], 
    ["Portekiz", "Polonya"], ["Avustralya", "Yeni Zelanda"]
  ],
  "Yerleşim Yerleri": [
    ["Şehir", "Köy"], ["Mahalle", "Sokak"], ["Cadde", "Bulvar"], ["Meydan", "Park"], ["Kasaba", "Metropol"]
  ],
  "Binalar ve Yapılar": [
    ["Ayasofya", "Sultanahmet"], ["Köprü", "Viyadük"], ["Kule", "Minare"], ["Cami", "Kilise"], 
    ["Müze", "Galeri"], ["Kütüphane", "Arşiv"], ["Hastane", "Klinik"], ["Eczane", "Market"], 
    ["Otel", "Pansiyon"], ["Restoran", "Kafe"], ["Sinema", "Tiyatro"], ["Stadyum", "Spor salonu"], 
    ["Havalimanı", "Liman"], ["İstasyon", "Durak"], ["Okul", "Kurs"], ["Üniversite", "Akademi"], 
    ["Fabrika", "Atölye"], ["Ofis", "Büro"], ["Banka", "Vezne"], ["Çatı", "Bodrum"], 
    ["Bahçe", "Balkon"], ["Çit", "Korkuluk"], ["Mutfak", "Banyo"], ["Salon", "Çalışma odası"], 
    ["Merdiven", "Asansör"], ["Merdiven", "İskele"], ["Otopark", "Benzinlik"]
  ],

  // --- GÜNLÜK YAŞAM VE EŞYALAR ---
  "Mobilyalar": [
    ["Masa", "Sehpa"], ["Sandalye", "Koltuk"], ["Yatak", "Kanepe"], ["Dolap", "Vitrin"], 
    ["Halı", "Kilim"], ["Perde", "Jaluzi"], ["Lamba", "Avize"], ["Gardırop", "Komodin"], 
    ["Raf", "Askılık"], ["Yastık", "Yorgan"], ["Ayna", "Pencere"], ["Kapı", "Duvar"]
  ],
  "Beyaz Eşya ve Elektronik": [
    ["Buzdolabı", "Fırın"], ["Mikrodalga", "Ocak"], ["Klima", "Vantilatör"], ["Radyatör", "Kombi"], 
    ["Ampul", "Fener"], ["Çamaşır makinesi", "Bulaşık makinesi"], ["Süpürge", "Elektrikli süpürge"], 
    ["Televizyon", "Projeksiyon"], ["Bilgisayar", "Tablet"], ["Cep telefonu", "Akıllı saat"], 
    ["Kulaklık", "Hoparlör"], ["Kamera", "Fotoğraf makinesi"], ["Radyo", "Walkie-talkie"], 
    ["Yazıcı", "Tarayıcı"], ["Klavye", "Fare"], ["Buzdolabı", "Derin dondurucu"]
  ],
  "Ev İçi ve Isınma": [
    ["Mum", "Kibrit"], ["Şömine", "Soba"], ["Battaniye", "Şilte"], ["Ütü", "Çamaşır sepeti"]
  ],
  "Mutfak Gereçleri": [
    ["Tencere", "Tava"], ["Bıçak", "Makas"], ["Kaşık", "Çatal"], ["Tabak", "Kase"], 
    ["Bardak", "Fincan"], ["Termos", "Matara"], ["Çaydanlık", "Cezve"], ["Rende", "Süzgeç"], 
    ["Şişe", "Kavanoz"], ["Kutu", "Poşet"]
  ],
  "Alet Edevat": [
    ["Çekiç", "Tornavida"], ["Testere", "Matkap"], ["Pense", "İngiliz anahtarı"], ["Kürek", "Tırmık"], 
    ["Balta", "Keser"], ["Çivi", "Vida"], ["Zımpara", "Eğe"], ["Boya", "Vernik"], ["Rulo", "Spatula"], 
    ["Metre", "Cetvel"], ["Hortum", "Kova"], ["Halat", "Zincir"], ["İp", "Tel"], ["Büyüteç", "Dürbün"], 
    ["Mıknatıs", "Cımbız"], ["Anahtar", "Kilit"], ["Pil", "Şarj aleti"], ["Pil", "Şarj cihazı"]
  ],
  "Temizlik ve Hijyen": [
    ["Süpürge", "Paspas"], ["Çöp kutusu", "Sepet"], ["Deterjan", "Yumuşatıcı"], ["Sünger", "Bez"], 
    ["Peçete", "Tuvalet kağıdı"]
  ],
  "Kişisel Bakım ve Kozmetik": [
    ["Sabun", "Şampuan"], ["Diş macunu", "Diş ipi"], ["Tarak", "Saç fırçası"], ["Havlu", "Bornoz"], 
    ["Ruj", "Rimel"], ["Parfüm", "Deodorant"], ["Oje", "Kına"], ["Krem", "Fondöten"], 
    ["Jilet", "Tıraş köpüğü"]
  ],
  "Giyim Eşyaları": [
    ["Gömlek", "Tişört"], ["Pantolon", "Şort"], ["Etek", "Elbise"], ["Ceket", "Mont"], 
    ["Kazak", "Hırka"], ["Şapka", "Bere"], ["Eldiven", "Atkı"], ["Ayakkabı", "Terlik"], 
    ["Bot", "Sandalet"], ["Çorap", "Tayt"], ["Kravat", "Papyon"], ["Kemer", "Askı"], 
    ["Şemsiye", "Yağmurluk"], ["Pijama", "Gecelik"], ["Mayo", "Şnorkel"], ["Palto", "Trençkot"], 
    ["Atlet", "Fanila"], ["Eşofman", "Tulum"]
  ],
  "Çantalar ve Taşıma": [
    ["Bavul", "Sırt çantası"], ["Cüzdan", "Çanta"], ["Cüzdan", "El çantası"], ["Çanta", "Sırt çantası"]
  ],
  "Aksesuarlar ve Takılar": [
    ["Gözlük", "Kontak lens"], ["Yüzük", "Bilezik"], ["Kolye", "Küpe"], ["Saat", "Çalar saat"]
  ],
  "Hammaddeler ve Malzemeler": [
    ["Altın", "Gümüş"], ["Elmas", "Zümrüt"], ["Bakır", "Demir"], ["Cam", "Plastik"], 
    ["Tahta", "Taş"], ["Pamuk", "Yün"], ["İpek", "Deri"], ["Kauçuk", "Strafor"]
  ],

  // --- ULAŞIM, SPOR, SANAT VE MESLEKLER ---
  "Kara Ulaşımı": [
    ["Bisiklet", "Motosiklet"], ["Otomobil", "Kamyonet"], ["Otobüs", "Minibüs"], ["Taksi", "Dolmuş"], 
    ["Tren", "Metro"], ["Tramvay", "Teleferik"], ["Kamyon", "Traktör"], ["İtfaiye aracı", "Ambulans"], 
    ["Skuter", "Hoverboard"], ["Tır", "Çekici"], ["Araba", "Karavan"], ["Bagaj", "Torpido"], 
    ["Direksiyon", "Vites"], ["Lastik", "Jant"], ["Far", "Silecek"], ["Otoyol", "Tünel"], 
    ["Trafik ışığı", "Dönel kavşak"]
  ],
  "Hava ve Deniz Ulaşımı": [
    ["Gemi", "Yelkenli"], ["Vapur", "Feribot"], ["Uçak", "Helikopter"], ["Zeplin", "Paraşüt"], 
    ["Denizaltı", "Yat"], ["Kano", "Sandal"]
  ],
  "Spor ve Aktiviteler": [
    ["Futbol", "Hentbol"], ["Dalgıç", "Yüzücü"], ["Sörf", "Kürek"], ["Kayak", "Snowboard"], 
    ["Paten", "Kaykay"], ["Koşu", "Yürüyüş"], ["Yoga", "Pilates"], ["Boks", "Güreş"], 
    ["Tenis", "Masa tenisi"], ["Voleybol", "Plaj voleybolu"], ["Basketbol", "Handbol"], 
    ["Bowling", "Bilardo"], ["Golf", "Okçuluk"], ["Maraton", "Triatlon"], ["Takım", "Kulüp"], 
    ["Kupa", "Madalya"]
  ],
  "Oyun ve Eğlence": [
    ["Oyun", "Bulmaca"], ["Satranç", "Dama"], ["Zar", "İskambil"]
  ],
  "Kamp ve Dış Mekan": [
    ["Çadır", "Uyku tulumu"], ["Mangal", "Semaver"]
  ],
  "Kırtasiye ve Belgeler": [
    ["Kitap", "Dergi"], ["Kalem", "Tükenmez kalem"], ["Silgi", "Düzeltme kalemi"], 
    ["Defter", "Ajanda"], ["Tuval", "Kağıt"], ["Zarf", "Paket"], ["Pul", "Damga"], 
    ["Bilet", "Davetiye"], ["Mektup", "Kartpostal"], ["Para", "Kredi kartı"], 
    ["Toplantı", "Seminer"], ["Rapor", "Sunum"], ["Fatura", "Makbuz"]
  ],
  "İnternet ve Teknoloji": [
    ["Uygulama", "Web sitesi"], ["Google", "ChatGPT"], ["Film", "Dizi"], ["Televizyon, Netflix"]
  ],
  "Müzik ve Enstrümanlar": [
    ["Piyano", "Org"], ["Gitar", "Bağlama"], ["Orkestra", "Koro"], ["Şarkı", "Türkü"], 
    ["Konser", "Festival"] ,  ["Kemençe", "Gayda"]
  ],
  "Sanat ve Etkinlik": [
    ["Dans", "Bale"], ["Ressam", "Heykeltıraş"], ["Fırça", "Palet"], ["Fotoğraf", "Poster"]
  ],
  "Sağlık, Eğitim ve Güvenlik": [
    ["Doktor", "Hemşire"], ["Öğretmen", "Eğitmen"], ["Öğrenci", "Kursiyer"], ["Sınıf", "Amfi"], 
    ["Polis", "Jandarma"], ["Avukat", "Hakim"], ["Asker", "Subay"], ["İtfaiyeci", "Kurtarma ekibi"],
    ["Yoga", "Pilates"] 
  ],
  "Meslekler": [
    ["Aşçı", "Garson"], ["Berber", "Kuaför"], ["Terzi", "Ayakkabı tamircisi"], ["Çiftçi", "Bahçıvan"], 
    ["Balıkçı", "Avcı"], ["Şoför", "Kurye"] ,["Mühendis", "Mimar"], ["Gazeteci", "Muhabir"], 
    ["Yazar", "Şair"], ["Fotoğrafçı", "Kameraman"], ["Pilot", "Kaptan"], ["Hakem", "Antrenör"]
  ],
  
  // --- YİYECEK VE İÇECEK ---
  "İçecekler": [
    ["Kahve", "Çay"], ["Süt", "Ayran"], ["Limonata", "Soğuk Çay"], ["Şalgam", "Boza"], 
    ["Maden Suyu", "Gazoz"], ["Salep", "Kakao"], ["Kefir", "Yoğurt"], ["Şerbet", "Komposto"], 
    ["Smoothie", "Milkshake"], ["İhlamur", "Adaçayı"], ["Şampanya", "Kokteyl"], 
    ["Enerji içeceği", "Kola"]
  ],
  "Meyveler": [
    ["Elma", "Armut"], ["Portakal", "Mandalina"], ["Muz", "Ananas"], ["Çilek", "Ahududu"], 
    ["Kiraz", "Vişne"], ["Şeftali", "Kayısı"], ["Üzüm", "İncir"], ["Karpuz", "Kavun"], 
    ["Nar", "Hurma"], ["Greyfurt", "Kumkuat"], ["Erik", "Dut"], ["Kivi", "Avokado"], 
    ["Böğürtlen", "Yaban mersini"], ["Ayva", "Muşmula"], ["Mango", "Papaya"], ["Ejder meyvesi", "Liçi"], 
    ["Zeytin", "Turşu"]
  ],
  "Sebzeler": [
    ["Domates", "Biber"], ["Hıyar", "Kabak"], ["Patates", "Havuç"], ["Soğan", "Sarımsak"], 
    ["Patlıcan", "Bamya"], ["Marul", "Roka"], ["Ispanak", "Pazı"], ["Brokoli", "Karnabahar"], 
    ["Lahana", "Kereviz"], ["Pırasa", "Maydanoz"], ["Mısır", "Bezelye"], ["Fasulye", "Nohut"], 
    ["Mercimek", "Barbunya"], ["Turp", "Pancar"], ["Enginar", "Kuşkonmaz"], ["Mantar", "Semizotu"], 
    ["Dereotu", "Nane"], ["Fesleğen", "Kekik"], ["Çemen", "Hardal otu"]
  ],
  "Kuruyemişler": [
    ["Ceviz", "Fındık"], ["Badem", "Antep fıstığı"], ["Yer fıstığı", "Kaju"], 
    ["Çam fıstığı", "Çekirdek"], ["Kestane", "Leblebi"]
  ],
  "Baharatlar ve Soslar": [
    ["Tarçın", "Karanfil"], ["Safran", "Zerdeçal"], ["Kimyon", "Kişniş"], ["Paprika", "Sumak"], 
    ["Tuz", "Şeker"], ["Tuz", "Karabiber"], ["Şeker", "Bal"], ["Bal", "Pekmez"], ["Reçel", "Tahin"], 
    ["Sıvı yağ", "Tereyağı"], ["Margarin", "Krema"], ["Ketçap", "Mayonez"], ["Acı sos", "Barbekü sosu"], 
    ["Sirke", "Salça"]
  ],
  "Kahvaltılıklar": [
    ["Peynir", "Kaymak"], ["Peynir", "Lor"], ["Yumurta", "Sucuk"], ["Yumurta", "Omlet"], 
    ["Menemen", "Omlet"], ["Granola", "Müsli"], ["Cornflakes", "Yulaf lapası"]
  ],
  "Hamur İşleri": [
    ["Simit", "Poğaça"], ["Açma", "Pişi"], ["Ekmek", "Lavaş"], ["Ekmek", "Simit"], 
    ["Tost", "Sandviç"], ["Börek", "Mantı"], ["Gözleme", "Kumpir"], ["Krep", "Waffle"]
  ],
  "Geleneksel Yemekler": [
    ["Lahmacun", "Pide"], ["Döner", "Köfte"], ["İskender", "Tantuni"], ["Dolma", "Sarma"], 
    ["Karnıyarık", "İmambayıldı"], ["Pilav", "Bulgur"], ["Çorba", "Yahni"], ["Kebap", "Güveç"], 
    ["Kokoreç", "Işkembe"], ["Çorba", "Consomme"]
  ],
  "Deniz Ürünleri ve Et Yemekleri": [
    ["Hamsi", "Palamut"], ["Levrek", "Çipura"], ["Somon", "Ton balığı"], ["Karides", "Midye"], 
    ["Ahtapot", "Kalamar"], ["Pastırma", "Salam"], ["Pırzola", "Biftek"]
  ],
  "Dünya Mutfağı ve Makarnalar": [
    ["Sushi", "Noodle"], ["Lazanya", "Ravioli"], ["Risotto", "Paella"], ["Spagetti", "Tortellini"], 
    ["Makarna", "Erişte"]
  ],
  "Fast Food": [
    ["Pizza", "Hamburger"], ["Sosis", "Nugget"], ["Hot dog", "Tacos"], ["Burrito", "Falafel"], 
    ["Pizza", "Lahmacun"]
  ],
  "Atıştırmalıklar ve Mezeler": [
    ["Humus", "Cacık"], ["Salata", "Meze"], ["Haydari", "Ezme"], ["Kısır", "Tabbule"], 
    ["Mücver", "Kroket"], ["Popcorn", "Cips"], ["Kraker", "Bisküvi"], ["Sakız", "Lolipop"], 
    ["Jelibon", "Marshmallow"]
  ],
  "Tatlılar": [
    ["Baklava", "Künefe"], ["Sütlaç", "Kazandibi"], ["Aşure", "Revani"], ["Lokum", "Draje"], 
    ["Dondurma", "Sorbe"], ["Pasta", "Kurabiye"], ["Kek", "Brownie"], ["Tiramisu", "Cheesecake"], 
    ["Çikolata", "Gofret"], ["Donut", "Muffin"], ["Profiterol", "Ekler"], ["Tulumba", "Lokma"], 
    ["Helva", "Halka tatlısı"], ["Puding", "Muhallebi"], ["Dondurma", "Sütlaç"]
  ]
};

List<List<String>> get builtinWordPairsSource => microCategories.values.expand((element) => element).toList();