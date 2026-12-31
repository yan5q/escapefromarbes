# Co je nového

## 31. 12. 2026: Petrův internet vede přes školu

- **Nový quest:** Petr potřebuje switch z IT oddělení SSPŠ. Dveře Arbesu, které ve druhé kapitole jinak nepovolí, tě kvůli tomu pustí ven a po odevzdání se zase zaseknou.
- **Dvě cesty do školy:** hlavní vchod na Preslově je zavřený zevnitř na závoru. Druhá vede dveřmi **NEXT ZONE** v boku školy, krátkým modrým průjezdem s mříží rovně na dvůr a po šesti schodech v rohu k zadním dveřím.
- **Dvůr** je uzavřený blok podle skutečnosti: zadní křídlo jde od školy rovně až k nízké budově naproti, uprostřed je zahrada s altánem, stromem a plaňkovým plotem, u nízké budovy parkoviště (`scripts/school_court.gd`).
- **Popelnice:** stojí v řadě u zahrady na dvoře. V jedné z nich je pod odpadky kancelářská sponka a s tou otevřeš zámek zadních dveří (dvě nové práce rukama v `scripts/hand_game.gd`).
- **IT a servery:** IT sedí ve třetím patře, v levé chodbě za prvními dveřmi vpravo. Místo práce tam tlustý Pickle v modré mikině mává ve VR brýlích před televizí a druhý kouká z gauče. Jakmile otevřeš dveře, oba začnou řvát a pošlou tě do háje. Místnost je podle videa: rovně okno do dvora, vpravo gauč a za ním stůl s televizí a monitory, vlevo druhý stůl se zapnutými monitory a regál se switchi. V přízemí v levé chodbě za druhými dveřmi vpravo je serverovna. Zapálíš ji, ajťáci utečou, nahoře si vezmeš switch z regálu a zapojíš ho do síťové krabice ve sklepě Arbesu (`scripts/school_inside.gd`, `tools/school_test.gd`).
- **Sablík:** nový nepřítel ve škole. Starý, vyšší než ty, modré sako, bílá košile, žluté kalhoty, cigareta a úsměv, a nikdy nepřestane mluvit, takže ho slyšíš dřív, než ho vidíš. Přijde, až tě IT pošle do háje. Zabít nejde: utečeš mu sprintem, v podřepu tě neslyší, do místností nechodí, občas si musí zapálit a po chvíli odejde. Na chodbách jsou plechové skříně: E a jsi uvnitř, díváš se škvírami. Když tě vidí vlézt dovnitř, vytáhne tě, jinak jen zaklepe a jde dál. Zblízka tě dusí jeho kouř: obraz se vlní a dvojí a kašleš. Když tě chytí, vyvede tě na dvůr a o nic nepřijdeš. Obličej je malovaný, hlášky jsou zatím zástupné (`LINES` v `scripts/sablik.gd`, `tools/sablik_test.gd`).
- **Martin:** nová postava na dvoře školy. Modrý oblek, šedá vesta, červená kravata, odstáté uši a modrý Božkov v ruce. Shání lidi do kampaně Sablík do senátu. Obličej je malovaný.
- **Přízemí a čtyři patra školy:** jedno schodiště se sloupy i vzadu na podestách, na každém patře mozaika a dvě chodby podle fotek. Levá vede rovně podél pravé stěny haly, okna má vlevo a třídy vpravo, v přízemí modré skříňky a bílé lavičky. Pravá má oblouky, dveře po obou stranách a portréty, v přízemí je krátká a končí u BISTRO!. Ze třetího patra vedou zvláštní schody s podestou do nízkého čtvrtého patra s prkennou podlahou (`scripts/school_hall.gd`, `tools/school_floors_test.gd`).
- **Úklid po celém domě:** ve sklepní kuchyňce, sprše a chodbě už nevisí metr nad zemí kus dvora, skříně nestojí v gaučích a obrazy nevisí za skříněmi. Hlídá to `tools/rooms_test.gd` ve všech místnostech.
- **Preslova:** lampy, koše a značky už nestojí v silnici, chodníky nevedou přes vozovku a na rohu u náměstí nechybí asfalt. Hlídá to `tools/street_test.gd`.

## 30. 12. 2026: Éčko u dveří

- **Hint u dveří:** když míříš na dveře, pod kurzorem je „E open“ / „E close“, u kanclu „E jam the screwdriver in“ a „E kick“. Po vykopnutí kanclu hint u dveří zmizí. Žebřík na střechu a Mario na zábradlí ho mají pořád.
- **Předměty bez hotbaru:** šroubovák, klíče, cigarety i plechovka pro Patrika se na E použijí samy, stačí je mít u sebe.
- Na dvoře E při míření na dveře otevře dveře, místo aby sis zapálil.

## 30. 12. 2026: Opravy

- **Útěk ze sklepa:** jakmile přehodíš páku hodin, něco vyjde ze tmy a jde přesně tvojí cestou až do 3. patra. Bezpečno je ve tvojí kanceláři. Když tě chytí, stojíš znovu u hodin (`scripts/cellar_dread.gd`, `tools/chase_test.gd`).
- **Honíčka naplno:** netvor zařve (skutečné nahrávky, CC0), rozběhne se s rukama napřaženýma po tobě, na obrazovce je RUN, do kanceláře vede červené světlo, lampy za ním praskají, duní bubny, buší ti srdce a obraz rudne. Ve druhé kapitole je roztrhaný: maso, střeva, kosti, oko na nervu, krev za ním (`tools/gen_gore_texture.py`).
- **Honza:** první noc, když jdeš nahoru se šroubovákem, tě na schodech předběhne bosý, v kraťasech a s ručníkem kolem krku, strčí do tebe, zasměje se a zamkne se ve sprše (`scripts/honza.gd`, `tools/honza_test.gd`).
- **Sklep:** kroky za zády, šepot beze slov, pavouk a postava na konci světla mnohem častěji než nahoře. První lekačka je nová: baterka zhasne, něco k tobě ve tmě doběhne a pak ho máš před obličejem.
- **Patrik** leží na zemi jako tělo: ruka za hlavou, koleno do strany, dech se mu na dlouho zastaví. Když se nedíváš, otočí hlavu k tobě (`scripts/sleep_pose.gd`).
- **Kuchyňka** v každém patře je opravdu kuchyňka: linka, lednice, mikrovlnka, stůl.
- **Zpráva v mobilu** ukáže vpravo nahoře P a po otevření rovnou nejnovější zprávu.
- **Petr** tě pro šroubovák pošle rovnou za Patrikem do Durgo Aqua.
- **Stromy:** v parku je jich dvakrát víc a osm druhů, od topolu po zasněžený smrk (`tools/gen_tree_sprite.py`).
- **Opravené chyby:** průhled ven uprostřed sklepní chodby, baterka nesvítící pod střechou, smetí visící ve vzduchu nad schody, rám dveří trčící z podesty, Mariovy nohy v schodech, přeplněné malé kanceláře.
- **Šroubovák:** Patrik jde oslovit, ať míříš na kteroukoli část těla, a řekne ti, ve kterém šuplíku šroubovák je. Na dveře kanceláře ho stačí mít u sebe, nemusí být vybraný.
- **Práce rukama:** místo pouhého E si věci uděláš sám, zblízka: rozřízneš pásku na krabici s plechovkami, zapojíš kabel do blikajícího portu, vyťukáš kód na dveřích GRINDSETu, prohrabeš Patrikův šuplík, namotáš šňůru vysavače a zapáčíš šroubovák do dveří. Myš nebo WASD, stisk LMB nebo E, Q odejde (`scripts/hand_game.gd`).
- **Věci z questů** leží tam, kde dávají smysl: klíče na stolku u gauče, šroubovák v šuplíku, nůž na stole, vysavač u zdi v rozsvícené místnosti. To, co zrovna potřebuješ, jemně svítí, u zaměřovače stojí, co udělá E.
- **Míň textu na obrazovce:** nahoře už není nic, ani úkol, ani ovládání. Co a kde máš dělat, o kolik pater výš nebo níž to je, i ovládání najdeš v notesu (J), mapa cíl zakroužkuje. Hlášky chodí po jedné, ne tři nad sebou.
- **Věci v ruce:** ruku teď má každá věc, i šroubovák, plechovka a vysavač (`tools/make_held_sprites.py`).
- **Celá obrazovka:** změna nastavení v menu už hru nepřepne zpátky do okna.
- **Dvůr:** zahrada vedle přístavku je zase za plotem a domy pod sebou mají sokl, takže nelevitují.
- **Lekačka u cigarety:** všechno za půl vteřiny. Rána na okno, baterka zhasne, pohled se škubne a na sklo narazí příšera s jelení lebkou, parožím a drápy (`scripts/creature.gd`, vlastní model). Ve sklepě stojí tatáž a rozběhne se po tobě. Kdo to doopravdy je, se hráč dozví až ve finále.
- **VHS:** obraz vypadá jako domácí video z devadesátek (hlavně šum, jemné řádky a rozteklé barvy). Síla se nastavuje v Settings → Effects → VHS tape, 0 % je čistý obraz.
- **Něco je špatně:** velmi vzácně někdo v dálce vykoukne ze dveří (a nikdo tam není), občas někdo za tebou jde, ve zdi se ozve klepání, zhasnou lampy nebo jednou za noc na konci chodby stojí příšera, dokud se na ni pořádně nepodíváš. Hra to nikdy nevysvětlí (`scripts/unease.gd`).
- **Mobil (P):** v menu vedle notesu, se zprávami přes Signal. Jen tiše cinknou a čekají v něm. Píše máma, Petr a neznámé číslo, které o tobě ví až moc (`scripts/phone.gd`).
- **Pomalejší běh:** Shift běží 3,6 m/s místo 5,2, chůze je o něco rychlejší. Mr. T ve finále je podle toho pomalejší.
- **Hlasy:** každá postava má při mluvení vlastní zvuk.
- **Intro** i úvodní cesta k domu běží ze stejné VHS kazety jako hra.
- **Praha kolem:** střechy s taškami, komíny a lampy na okolních blocích, za nimi panorama s Petřínem, Hradem, Žižkovem, Vyšehradem a sv. Václavem ve správných směrech (`tools/make_skyline.py`).
- **Park:** záhony, listí, keře, odhrnutý sníh, víc světla, vývěska a pár věcí, které tam nemají být.
- **Plynulý pohyb:** kamera se hýbe na každém snímku (ne 60× za sekundu), hlava se neseká při zastavení ani na schůdku, kroky sedí s houpáním, pod nízkým stropem zůstaneš v dřepu.
- **Postavy:** plynule se otáčejí a zrychlují, Mario se ti nezasekává za patami. Vlastní modely mají opravená ramena, krky a rukávy.
- **Kanceláře:** měsíc a pouliční světlo padají okny na koberec, zárubně, lampičky, telefony, šanony, tabule, nástěnky a hodiny (4:07). Výraznější stíny v rozích.
- **Dech:** venku je mráz, takže je vidět dech. Po běhu dýcháš rychleji.
- **Programování na gauči:** píšeš rovnou kód, každá klávesa přidá celé slovo, bez čekání.
- **Barvy:** tlumenější hnědé, šedé a špinavě žluté. Každá lekačka se stane jen jednou za hru, i po načtení.
- **Plynulost:** měsíc už nepřekresluje stíny od věcí uvnitř domu a zvuk i příšera se připraví při načítání.

## 30. 12. 2026: Postavy a chodby

- **Postavy v PSX stylu:** Petr, Patrik, Mario a Mr. T mají nová těla, oblečení a vlasy. Petr má duhovou čepici s vrtulí kšiltem dopředu, Patrik nový obličej.
- Modely z balíčku „Characters PSX“ licence nedovoluje dávat do repa. Bez nich hra použije naše vlastní těla; postup je v `assets/characters/ATTRIBUTION.md`.
- **Užší chodby:** hlavní 3 m místo 4,3 m, východní 2,9 m místo 5,2 m. Pokoje do ulice jsou o to hlubší, pokoj 5 je menší.
- **Chodba podle fotky:** okno s radiátorem na konci, popelnice, hasicí přístroj, cedule u dveří, rohožka, kartony a hlubší rámy dveří.

## 30. 12. 2026: Rozhovory a questy

- **Rozhovory:** kamera se otočí na toho, kdo mluví, a přiblíží mu obličej. Okno vyskočí a text se pomalu píše s hlasem postavy.
- **Ovládání při rozhovoru:** E přeskočí psaní / pokračuje, volby myší nebo šipkami a Enterem, T baterka. Nic jiného nefunguje a hráč stojí.
- E už během rozhovoru neosloví postavu znovu, takže se rozhovory nespouštějí dvakrát.
- „There's no taking it back“ se ptá jen u Mr. T, ne u každé otázky na Petra.
- **Aktuální úkol** v kapitole 2 se počítá ze stavu questů, takže sedí i po načtení a v jakémkoli pořadí (Patrik nebo Mario před Petrem).
- Nový test `tools/dialogue_test.gd` mačká skutečné klávesy.

## 30. 12. 2026: Ven z baráku

Poprvé se dá vyjít ven. Náměstí, park, Preslova i dvůr školy jsou postavené podle fotek skutečných míst.

### Venku
- **Cesta ke škole:** od dveří Arbesu po Arbesově náměstí a Preslovou až ke dveřím SSPŠ. Kde se nedá jít dál, drží tě neviditelná zeď, ale ulice vizuálně pokračují.
- **Park:** okruh kolem kašny, lavičky, lampy a socha Jakuba Arbese.
- **Dvůr školy:** vchází se bránou z Preslovy. Je tam zahrada s plotem, lavička kolem stromu, dřevěný domek a parkoviště. Dovnitř do školy se nedá.
- **Auta:** zaparkovaná i projíždějící. Zatroubí, ale nezabrzdí. Srážka znamená konec hry.
- **Mapa (M)** venku ukazuje ulice místo půdorysu.

### Dům
- Nová fasáda do náměstí podle skutečného domu č. 70 a sousední domy ve stejné výšce.
- **Dvůr Arbesu** je malý kout za ThinkHome, výš než dvůr školy, na který je z něj kousek vidět.
- Zahrádka před ThinkHome.
- Normální schody se zábradlím ve vchodu.
- Okna na schodišti sedí na mezipatra.

### Příběh a ovládání
- **Nové intro** po New Game: autobus na Smíchovském nádraží, cesta k blikajícímu oknu a auto, které tě při přecházení málem srazí. Jakákoli klávesa intro přeskočí.
- **Notebook (J):** vlevo co máš právě dělat, vpravo co po tobě kdo chce.
- **Psaní promptu v kanclu:** mlať do klávesnice, každá klávesa napíše jeden znak.
- Měkčí pípání při rozhovorech.

### Pod kapotou
- Dům a ulice se zapínají a vypínají podle toho, kde jsi, bez načítání. U školy se teď kreslí zhruba šestkrát míň objektů než předtím.
- Nový test `tools/street_test.gd` projde celou trasu venku.
- Projekt zůstává na **Godotu 4.7**. Verze 4.8 při otevření přepíše přes 260 souborů, ty prosím necommitujte.
