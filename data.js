/* Comprehensive Bengaluru Theatre & Screen Directory
 * Built from the user's curated list with accurate screen setups.
 * Screen counts and auditorium formats can also be edited/added right inside the app.
 */

(function () {
  function makeScreens(prefix, count, overrides = {}) {
    const screens = [];
    for (let i = 1; i <= count; i++) {
      const ov = overrides[i] || {};
      screens.push({
        id: `${prefix}-s${i}`,
        name: ov.name || `Screen ${i}`,
        format: ov.format || ""
      });
    }
    return screens;
  }

  function single(id, name, area, zone, format = "", note = "", customScreens = null) {
    const screens = customScreens
      ? customScreens.map((s, idx) => ({
          id: `${id}-s${idx + 1}`,
          name: s.name,
          format: s.format || ""
        }))
      : [{ id: `${id}-s1`, name: "Main Screen", format: format || "Single Screen" }];

    return {
      id,
      name,
      area,
      category: "single",
      group: zone,
      note,
      screens
    };
  }

  function multiplex(id, name, area, chain, screenCount, overrides = {}, note = "") {
    return {
      id,
      name,
      area,
      category: "multiplex",
      group: chain,
      note,
      screens: makeScreens(id, screenCount, overrides)
    };
  }

  window.DEFAULT_THEATRES = [
    // =========================================================================
    // 1. SINGLE-SCREEN THEATRES (AND CLASSIC TWIN / INDEPENDENT HALLS)
    // =========================================================================

    // Central Bengaluru (Gandhinagar, Majestic & MG Road)
    single("abhinay-gandhinagar", "Abhinay Theatre", "BVK Iyengar Road, Gandhinagar", "Central Bengaluru"),
    single("anupama-gandhinagar", "Anupama Theatre", "Gandhinagar", "Central Bengaluru"),
    single("bhumika-gandhinagar", "Bhumika Digital", "Gandhinagar", "Central Bengaluru", "Digital"),
    single(
      "narthaki-sapna-gandhinagar",
      "Narthaki & Sapna",
      "Gandhinagar",
      "Central Bengaluru",
      "",
      "Twin single-screen setup",
      [
        { name: "Narthaki (Screen 1)", format: "Twin Hall" },
        { name: "Sapna (Screen 2)", format: "Twin Hall" }
      ]
    ),
    single("santosh-gandhinagar", "Santosh Theatre", "Kempegowda Road, Gandhinagar", "Central Bengaluru"),
    single("swagath-poornima-jc", "Swagath Poornima", "JC Road", "Central Bengaluru"),
    single("swagath-shankarnag-mg", "Swagath ShankarNag", "MG Road", "Central Bengaluru", "Samsung Onyx LED"),
    single("triveni-gandhinagar", "Triveni Theatre", "Kempegowda Road, Gandhinagar", "Central Bengaluru"),

    // South Bengaluru (Tavarekere, JP Nagar, BTM, Bannerghatta & Konanakunte)
    single("balaji-tavarekere", "Balaji Theatre", "Tavarekere", "South Bengaluru"),
    single("brundha-hongasandra", "Brundha 4K Atmos Cinema", "Hongasandra / Devarachikkanahalli Main Road", "South Bengaluru", "4K Dolby Atmos"),
    single("chandrodaya-vidyapeeta", "Chandrodaya Cinemas", "Vidyapeeta Circle", "South Bengaluru"),
    single("kamakya-banashankari", "Kamakya Theatre", "Banashankari", "South Bengaluru"),
    single("lakshmi-tavarekere", "Lakshmi Theatre", "Tavarekere", "South Bengaluru"),
    single("manasa-konanakunte", "Manasa Theatre", "Konanakunte", "South Bengaluru"),
    single("sandhya-madiwala", "Sandhya Cinema", "Madiwala / BTM Layout 1st Stage", "South Bengaluru"),
    single("siddalingeshwara-jpnagar", "Siddalingeshwara Theatre", "JP Nagar", "South Bengaluru"),
    single("siddeshwara-jpnagar", "Siddeshwara Theatre", "JP Nagar", "South Bengaluru"),
    single("sri-krishna-bommanahalli", "Sri Krishna Theatre", "Bommanahalli", "South Bengaluru"),
    single("sri-lakshmi-gottigere", "Sri Lakshmi Theatre", "Gottigere", "South Bengaluru"),
    single("sri-renuka-prasanna-jpnagar", "Sri Renuka Prasanna Theatre", "JP Nagar", "South Bengaluru"),
    single("sri-srinivasa-padmanabhanagar", "Sri Srinivasa Theatre", "Padmanabhanagar", "South Bengaluru"),
    single("sri-venkateshwara-girinagar", "Sri Venkateshwara Digital", "Girinagar", "South Bengaluru", "Digital"),
    single("srinivasa-sgpalya", "Srinivasa Cinema", "SG Palya", "South Bengaluru"),
    single("urvashi-lalbagh", "Urvashi Theatre", "Lalbagh Road", "South Bengaluru", "4K Dolby Atmos"),
    single(
      "vaishnavi-vaibhavi-uttarahalli",
      "Vaishnavi & Vaibhavi Cinemas",
      "Uttarahalli",
      "South Bengaluru",
      "",
      "Dual-screen independent cinema",
      [
        { name: "Vaishnavi (Screen 1)", format: "Twin Hall" },
        { name: "Vaibhavi (Screen 2)", format: "Twin Hall" }
      ]
    ),
    single("vinayaka-harinagar", "Vinayaka Cinemas", "Harinagar", "South Bengaluru"),

    // West Bengaluru (Rajajinagar, Magadi Road, Malleshwaram & Kengeri)
    single("aanjana-magadi", "Aanjana Chitra Mandira", "Magadi Road", "West Bengaluru"),
    single("akash-laggere", "Akash Cinemas", "Laggere", "West Bengaluru"),
    single("aruna-srirampuram", "Aruna Theatre", "Srirampuram", "West Bengaluru"),
    single("maruthi-rajgopalnagar", "Maruthi Cinemas", "Rajgopalnagar", "West Bengaluru"),
    single("mohan-sunkadakatte", "Mohan Cinema", "Sunkadakatte", "West Bengaluru"),
    single("navrang-rajajinagar", "Navrang Theatre", "Rajajinagar", "West Bengaluru"),
    single("prasanna-magadi", "Prasanna Digital", "Magadi Road", "West Bengaluru", "Digital"),
    single("robin-kengeri", "Robin Theater", "Kengeri Upanagara", "West Bengaluru"),
    single("sampige-malleshwaram", "Sampige Digital", "Malleshwaram", "West Bengaluru", "Digital"),
    single("sri-vajreshwari-ullal", "Sri Vajreshwari Cinemas", "Ullal", "West Bengaluru"),
    single("veerabhadreshwara-kamalanagar", "Veerabhadreshwara Theatre", "Kamalanagar", "West Bengaluru"),
    single(
      "veeresh-magadi",
      "Veeresh Cinemas",
      "Magadi Road",
      "West Bengaluru",
      "",
      "Twin-screen setup near Toll Gate",
      [
        { name: "Screen 1", format: "Main Hall" },
        { name: "Screen 2", format: "Twin Hall" }
      ]
    ),
    single("victory-kamakshipalya", "Victory Cinema", "Kamakshipalya (Magadi Road)", "West Bengaluru", "4K Laser Dolby Atmos"),
    single("vr-mallathahalli", "VR Cinemas", "Mallathahalli", "West Bengaluru", "4K 7.1 Atmos"),

    // North Bengaluru (Yelahanka, RT Nagar, Peenya, Mathikere & Sanjaynagar)
    single("ashoka-chikkabanavara", "Ashoka Cinemas", "Chikkabanavara", "North Bengaluru"),
    single("bharathi-peenya", "Bharathi Theatre", "Peenya", "North Bengaluru"),
    single("ganesh-yelahanka", "Ganesh Theatre", "Yelahanka", "North Bengaluru"),
    single("goverdhan-yeshwantpur", "Goverdhan Theatre", "Yeshwantpur", "North Bengaluru"),
    single("murali-mathikere", "Murali Cinemas (Gokula)", "Mathikere", "North Bengaluru"),
    single("prakash-yelahanka", "Prakash Theatre", "Yelahanka", "North Bengaluru"),
    single(
      "rockline-dasarahalli",
      "Rockline Cinemas",
      "T. Dasarahalli / Jalahalli Cross",
      "North Bengaluru",
      "",
      "4-screen mini-plex at Rockline Mall",
      [
        { name: "Screen 1" },
        { name: "Screen 2" },
        { name: "Screen 3" },
        { name: "Screen 4" }
      ]
    ),
    single("sln-hesaraghatta", "SLN Theatre", "Hesaraghatta", "North Bengaluru"),
    single("sri-radhakrishna-rtnagar", "Sri Radhakrishna Theatre", "RT Nagar", "North Bengaluru"),
    single("sri-rajmurali-sahakarnagar", "Sri Rajmurali Theatre", "Sahakar Nagar / Kodigehalli", "North Bengaluru"),
    single("vaibhav-sanjaynagar", "Vaibhav Digital", "Sanjaynagar", "North Bengaluru", "Digital"),
    single("vainidhi-singapura", "Vainidhi Cinemas", "Singapura", "North Bengaluru"),

    // East Bengaluru (KR Puram, Marathahalli, Ramamurthy Nagar & Suburbs)
    single("amruth-lingarajapuram", "Amruth Digital", "Lingarajapuram", "East Bengaluru", "Digital"),
    single("kino-seegehalli", "Kino Cinemas", "Seegehalli, Kadugodi", "East Bengaluru"),
    single("mukunda-msnagar", "Mukunda Theatre", "MS Nagar", "East Bengaluru", "4K Dolby Atmos"),
    single("pushpanjali-bnarayanapura", "Pushpanjali Theatre", "B. Narayanapura", "East Bengaluru"),
    single("ravi-ejipura", "Ravi Digital", "Ejipura", "East Bengaluru", "Digital"),
    single("sri-balaji-viveknagar", "Sri Balaji", "Viveknagar", "East Bengaluru"),
    single("sri-lakshmi-ramamurthynagar", "Sri Lakshmi Theatre", "Ramamurthy Nagar", "East Bengaluru"),
    single("sri-thirumala-agara", "Sri Thirumala Theatre", "Agara", "East Bengaluru"),
    single("sri-vinayaka-djhalli", "Sri Vinayaka", "DJ Halli", "East Bengaluru"),
    single("sri-vinayaka-varthur", "Sri Vinayaka Cinemas", "Varthur", "East Bengaluru"),
    single("sri-vinayaka-marathahalli", "Sri Vinayaka Theatre (Cineluxe)", "Marathahalli", "East Bengaluru", "4K RGB Laser Atmos"),
    single(
      "v-cinemas-tcpalya",
      "V Cinemas",
      "TC Palya Main Road, Ramamurthy Nagar",
      "East Bengaluru",
      "",
      "4-screen compact multiplex",
      [
        { name: "Screen 1" },
        { name: "Screen 2" },
        { name: "Screen 3" },
        { name: "Screen 4" }
      ]
    ),
    single("venkateshwara-krpuram", "Venkateshwara Theatre", "KR Puram", "East Bengaluru"),
    single("vijayalakshmi-garudacharpalya", "Vijayalakshmi Theatre", "Garudacharpalya", "East Bengaluru"),

    // =========================================================================
    // 2. MAJOR MULTIPLEX PROPERTIES
    // =========================================================================

    // PVR & INOX
    multiplex(
      "pvr-superplex-forum-kanakapura",
      "PVR Superplex",
      "Forum Mall, Kanakapura Road (Konanakunte Cross)",
      "PVR & INOX",
      12,
      {
        1: { format: "ICE" },
        2: { format: "4DX" },
        3: { format: "P[XL]" },
        11: { format: "Luxe" },
        12: { format: "Luxe" }
      },
      "12-screen Superplex (ICE, 4DX, P[XL])"
    ),
    multiplex(
      "pvr-orion-malleshwaram",
      "PVR",
      "Orion Mall, Malleshwaram West",
      "PVR & INOX",
      8,
      {
        1: { format: "ECX" },
        7: { format: "Gold Class" },
        8: { format: "Gold Class" }
      },
      "8 screens (includes ECX & Gold Class)"
    ),
    multiplex(
      "pvr-nexus-koramangala",
      "PVR",
      "Nexus Mall (formerly Forum), Koramangala",
      "PVR & INOX",
      11,
      {
        1: { format: "IMAX" },
        2: { format: "4DX" },
        3: { format: "Playhouse" },
        10: { format: "Gold Class" },
        11: { format: "Gold Class" }
      },
      "11 screens (IMAX, 4DX, Playhouse, Gold)"
    ),
    multiplex(
      "pvr-vega-city-bannerghatta",
      "PVR",
      "Vega City Mall, Bannerghatta Road (JP Nagar)",
      "PVR & INOX",
      12,
      {
        1: { format: "IMAX" },
        2: { format: "4DX" },
        11: { format: "Gold Class" },
        12: { format: "Gold Class" }
      },
      "12 screens (IMAX & premium formats)"
    ),
    multiplex(
      "pvr-phoenix-whitefield",
      "PVR",
      "Phoenix Marketcity, Whitefield (Mahadevapura)",
      "PVR & INOX",
      5,
      {},
      "5 screens"
    ),
    multiplex(
      "pvr-vr-bengaluru",
      "PVR",
      "VR Bengaluru, Whitefield Road",
      "PVR & INOX",
      9,
      {
        1: { format: "IMAX" },
        8: { format: "Gold Class" },
        9: { format: "Gold Class" }
      },
      "9 screens (IMAX & Gold Class)"
    ),
    multiplex(
      "pvr-soul-space-bellandur",
      "PVR",
      "Soul Space Spirit Central Mall, Bellandur",
      "PVR & INOX",
      7,
      {
        1: { format: "4DX" }
      },
      "7 screens (laser projection & 4DX)"
    ),
    multiplex(
      "pvr-bhartiya-thanisandra",
      "PVR",
      "Bhartiya Mall of Bengaluru, Thanisandra",
      "PVR & INOX",
      7,
      {
        1: { format: "P[XL]" },
        2: { format: "4DX" }
      },
      "7 screens (P[XL] & 4DX)"
    ),
    multiplex(
      "pvr-elements-nagavara",
      "PVR",
      "MSR Elements Regalia Mall, Nagavara",
      "PVR & INOX",
      7,
      {},
      "7 screens"
    ),
    multiplex(
      "pvr-orion-uptown-omr",
      "PVR",
      "Orion Uptown Mall, Old Madras Road",
      "PVR & INOX",
      5,
      {},
      "5 screens"
    ),
    multiplex(
      "pvr-global-mysore-road",
      "PVR",
      "Global Mall, Mysore Road (Nayandahalli)",
      "PVR & INOX",
      7,
      {
        1: { format: "4DX" }
      },
      "7 screens (includes 4DX)"
    ),
    multiplex(
      "pvr-gt-world-magadi",
      "PVR",
      "GT World Mall, Magadi Road",
      "PVR & INOX",
      5,
      {},
      "5 screens"
    ),
    multiplex(
      "inox-megaplex-mall-of-asia",
      "INOX Megaplex",
      "Mall of Asia, Byatarayanapura (Yelahanka)",
      "PVR & INOX",
      14,
      {
        1: { format: "MX4D" },
        2: { format: "ScreenX" },
        3: { format: "ICE" },
        12: { format: "Insignia" },
        13: { format: "Insignia" },
        14: { format: "Insignia" }
      },
      "14-screen Megaplex (MX4D, ScreenX, Insignia)"
    ),
    multiplex(
      "inox-mantri-square",
      "INOX",
      "Mantri Square Mall, Malleshwaram",
      "PVR & INOX",
      6,
      {
        1: { format: "IMAX" }
      },
      "6 screens (includes IMAX)"
    ),
    multiplex(
      "inox-galleria-yelahanka",
      "INOX",
      "Galleria Mall, Yelahanka",
      "PVR & INOX",
      6,
      {},
      "6 screens"
    ),
    multiplex(
      "inox-m5-ecity",
      "INOX",
      "M5 Ecity Mall, Electronic City Phase II",
      "PVR & INOX",
      8,
      {
        1: { format: "BigPix" },
        2: { format: "Onyx LED" }
      },
      "8 screens (BigPix, Onyx LED & luxury dine-in)"
    ),

    // Cinépolis
    multiplex(
      "cinepolis-nexus-shantiniketan",
      "Cinépolis",
      "Nexus Shantiniketan Mall, Whitefield",
      "Cinépolis",
      10,
      {
        1: { format: "IMAX" },
        2: { format: "4DX" },
        3: { format: "Junior" }
      },
      "10 screens (IMAX, 4DX, Junior)"
    ),
    multiplex(
      "cinepolis-royal-meenakshi",
      "Cinépolis",
      "Royal Meenakshi Mall, Bannerghatta Road",
      "Cinépolis",
      7,
      {},
      "7 screens"
    ),
    multiplex(
      "cinepolis-lulu-rajajinagar",
      "Cinépolis",
      "Lulu Mall, Rajajinagar",
      "Cinépolis",
      11,
      {
        1: { format: "Macro XE" },
        10: { format: "VIP" },
        11: { format: "VIP" }
      },
      "11 screens (Macro XE & VIP)"
    ),
    multiplex(
      "cinepolis-orion-avenue",
      "Cinépolis",
      "Orion Avenue Mall, Banaswadi",
      "Cinépolis",
      5,
      {},
      "5 screens"
    ),
    multiplex(
      "cinepolis-sjr-central",
      "Cinépolis",
      "SJR / Central areas",
      "Cinépolis",
      5,
      {},
      "5 screens"
    ),

    // Other Multiplex Chains & Independent Multi-Screen Venues
    multiplex(
      "amb-cinemas-kapali",
      "AMB Cinemas",
      "Kapali, Gandhinagar",
      "Other Multiplexes",
      9,
      {
        1: { format: "Dolby Cinema" }
      },
      "9 screens (Dolby Vision & Atmos)"
    ),
    multiplex(
      "cinephile-pnr-felicity",
      "Cinephile",
      "PNR Felicity Mall, Haralur Road (HSR Layout)",
      "Other Multiplexes",
      4,
      {},
      "4 screens"
    ),
    multiplex(
      "gopalan-grand-mall",
      "Gopalan Grand Mall Cinemas",
      "Old Madras Road (Nagavarapalya)",
      "Other Multiplexes",
      5,
      {},
      "5 screens"
    ),
    multiplex(
      "miraj-tgn-lotus-elite",
      "Miraj Cinemas",
      "TGN Lotus Elite, Sunkadakatte",
      "Other Multiplexes",
      6,
      {},
      "6 screens"
    )
  ];
})();
