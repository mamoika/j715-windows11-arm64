# J715 · Podział pasma wbudowanych głośników

**Wniosek.** Przy 3 kHz w profilu macOS tweeter dostaje o 47,9 dB więcej sygnału niż pojedynczy woofer. W dotychczasowym kodzie Windows przy tej częstotliwości woofer dostaje o 7,1 dB więcej niż tweeter. To różnica w rozdziale pasma już przed wzmacniaczami. Nie określa ona poziomu dźwięku w pomieszczeniu ani sprawności któregoś przetwornika.

[Wykres interaktywny](porownanie.html) · [Dane porównawcze](comparison.csv) · [Zmiany względem stanu lokalnego sprzed analizy](j715-audio.patch)

## Co faktycznie wybrał macOS

Mac16,13, J715, T8132, macOS 27.3 (26C60). W dzienniku z 20 grudnia 2026 pierwszy proces coreaudiod (PID 252) użył Generic. Po 22 s działający proces (PID 612) wybrał AcousticID 38, graf builtin_speaker_out.dspg oraz builtin_speaker_out_general_3.austrip i jego propstrip. Wariant 3 zgadza się z odczytem speakerID = 3. Domyślne wyjście CoreAudio ma 2 kanały. [Aktywny strumień](macos-active.json) cyfrowej ciszy i [odczyt spoczynkowy](macos-idle.json) mają ten sam układ MCA. Zegar 12 MHz przy 48 kHz daje 250 taktów na ramkę. TX ma 6 slotów 32-bitowych po 24 bity próbki, RX ma 12 slotów po 16 bitów. Nie nagrywano mikrofonu.

Odczyt węzłów I²C rodziny SN012776, powiązań speaker1…5, tabeli speaker-config i połączeń grafu Apple dał następujące przypisanie. Pierwszą rolę ustalono z grafu i pozostałych pięciu nazw. Wartości CFG są oczekiwanym wynikiem skryptu inicjalizacyjnego Windows, wymagają potwierdzenia na urządzeniu.

| Slot TX | Przetwornik | I²C | Para bajtów ADT | Windows CFG3 | CFG5 / CFG6 (V / I) | DC0 / DC1 |
|---:|---|---|---|---|---|---|
| 0 | lewy woofer 1 | 38 | 0, 2 | 00 | 40 / 42 | 01 / 41 |
| 1 | prawy woofer 1 | 3B | 4, 6 | 11 | 44 / 46 | 01 / 41 |
| 2 | lewy tweeter | 39 | 8, 10 | 22 | 48 / 4A | 06 / 41 |
| 3 | prawy tweeter | 3C | 12, 14 | 33 | 4C / 4E | 06 / 41 |
| 4 | lewy woofer 2 | 3A | 16, 18 | 44 | 50 / 52 | 01 / 41 |
| 5 | prawy woofer 2 | 3D | 20, 22 | 55 | 54 / 56 | 01 / 41 |

Adresy i rejestry są szesnastkowe. W macOS odczytano metadane ADT i IORegistry. Nie wykonano bezpośrednich transakcji I²C na magistrali zarządzanej przez macOS. Wspólna właściwość amp-dcblocker-config zaczyna się od 01 41. Nie rozstrzyga, czy Apple zmienia ją po starcie na poszczególnych wzmacniaczach. Windows dodatkowo wymusza na tweeterach HPF 800 Hz, na wooferach oczekuje kodu 1 (2 Hz) przy prawidłowym przekazaniu ADT. Zachowano tę ochronę.

**Kolejność pomiarów elektrycznych.** [DTS J715 w Aurora Linux](https://github.com/aurora-silicon/linux/blob/9e644d8c8d067413fb42a91ca4613e436794a53e/arch/arm64/boot/dts/apple/t8132-j715.dts) przydziela I na bajcie 4i i V na 4i+2. Windows programuje V na 4i, I na 4i+2 i tak samo interpretuje dane w swoim nadzorcy. Nie zamieniano kolumn w pojedynkę. Odpowiednie pola wyjaśnia [sterownik TAS2764](https://github.com/aurora-silicon/linux/blob/9e644d8c8d067413fb42a91ca4613e436794a53e/sound/soc/codecs/tas2764.c). Weryfikacja elektryczna pozostaje otwarta.

## Wzmocnienie i filtry

- W chwili odczytu publiczny regulator CoreAudio miał −21,499 dB przy wartości 0,4375. Plik Config/AID38.plist podaje zakres od −63,5 do 0 dB i ustawienie początkowe −16 dB. Nie są to odczyty DVC. Nie ustalono aktywnego analogowego wzmocnienia ani DVC sześciu układów w macOS.
- W każdym wierszu speaker-config jest wartość 15 w drugim bajcie. Aura ustawia limit gain 15, Glass koduje go w bitach 5…1 CHNL_0 jako 0x1E, co odpowiada +18,5 dBV w skali sterownika. DVC 0x28 z raportów użytkownika to −20 dB cyfrowego tłumienia. Te wielkości mają różne punkty odniesienia. Sama zgodność liczb nie potwierdza głośności. [Konfiguracja J715 w Aurora Linux](https://github.com/aurora-silicon/linux/blob/9e644d8c8d067413fb42a91ca4613e436794a53e/sound/soc/apple/macaudio.c#L5410-L5429).
- Graf Apple rozdziela stereo na cztery tory i następnie powiela woofery do sześciu wyjść. Uwzględnia m.in. normalizację, syntezę basu, XTC, korekcję zależną od głośności, kompresję i oddzielne przetwarzanie LF/HF. Do SpeakerProtect trafia też 12 kanałów telemetrii. Aktywne filtry statyczne odczytano zgodnie z [opisem formatu w Aurora](https://github.com/aurora-silicon/speakerguardd/blob/83396b9f2e0521c84f2058c8250214a1e00c7cf8/crates/aurora-speaker-tuning/src/prestage.rs). Tone1 ma HP 70 Hz rzędu 8, a analytical ma LP 2000 Hz rzędu 14 dla wooferów i HP 2150 Hz rzędu 8 dla tweeterów.
- Dotychczasowy Windows ma HP 75 Hz, półkę przy 380 Hz, zwrotnicę LR4 4500 Hz, wysoką półkę 6500 Hz i mnożnik 1,25 (+1,94 dB) przed ogranicznikiem. Pięć tablic współczynników występuje także w lokalnym pliku AppleAopAudio.sys z pakietu 0.1.0. Nie zweryfikowano, który plik Windows załadował podczas wcześniejszych raportów.
- W sprawdzonych wersjach [Asahi Audio](https://github.com/AsahiLinux/asahi-audio/tree/7990a196de0025a510fdedeeb7a3016a57f00df1/firs), [speakersafetyd](https://github.com/AsahiLinux/speakersafetyd/tree/a87e6da5627150edd3ac45c622739c5998ebc3a1/conf/apple) i [ALSA UCM](https://github.com/AsahiLinux/alsa-ucm-conf-asahi/tree/1473329acab595dfef039f38c384ce16674d6b15) nie znaleziono profilu J715. J615 korzysta z J415. [Graf J415](https://github.com/AsahiLinux/asahi-audio/blob/7990a196de0025a510fdedeeb7a3016a57f00df1/firs/j415/graph.json) ma tę samą kolejność wyjść, ale przy 2 kHz same FIR dają −8,59 dB na woofer i −59,52 dB na tweeter. Nie przeniesiono profilu. Osobny projekt Aurora wykorzystuje strojenie z macOS.

## Pomiar cyfrowy

Podano wzmocnienie składowej podstawowej w dB względem wejścia mono L=R, −40 dBFS peak, 48 kHz. Każda komórka podaje lewy woofer 1 / lewy tweeter. Wartości poniżej −100 dB traktować jakościowo.

| Hz | macOS przed SPP3 | Windows wcześniej | Prototyp |
|---:|---:|---:|---:|
| 500 | +1,68 / −89,29 | −2,94 / −75,63 | −6,02 / <−100 |
| 1000 | −0,87 / −42,06 | −4,79 / −51,29 | −6,02 / −59,58 |
| 2000 | −4,48 / −2,12 | −5,66 / −27,28 | −9,03 / −12,28 |
| 3000 | −45,78 / +2,09 | −6,95 / −14,00 | −56,20 / −6,04 |
| 4000 | −79,54 / +10,19 | −9,64 / −6,12 | −92,45 / −6,02 |
| 8000 | <−100 / +6,64 | −28,55 / +2,62 | <−100 / −6,02 |

Apple AudioUnit uruchomiono w pamięci na 35 częstotliwościach w czterech przebiegach. [Opis metody i odtwarzania wyników](../../work/asahi-audio-research/offline/README.md). Poziomy woofera i tweetera zrównały się po lewej między 1940 a 1945 Hz, po prawej między 1945 a 1950 Hz. Dwa wyjścia wooferów po każdej stronie były identyczne bitowo przed ochroną. Przy zmianie wejścia z −40 do −18 dBFS wzmocnienie lewego woofera przy 200 Hz spadło z +12,28 do +5,93 dB. Stała kompensacja nie odtworzyłaby tej zależności.

Kod C Windows przetworzył 19 częstotliwości dla L, R i L=R. Pomiar obejmuje ostatnie 100 ms z 300 ms po ustaleniu filtrów. Dla 1483 Hz okno nie zawiera całkowitej liczby okresów. Wyniki w pobliżu poziomu szumu są orientacyjne. Dane wyjściowe pochodzą z konwertera PCM przed układem analogowym. [Wersja początkowa](baseline.csv), [diagnostyczna](diagnostics.csv), [testowa](candidate.csv).

## Zmiany i dalsza walidacja

1. W J715 stan filtrów należy do strumienia ACX. Rozruch, niedobór próbek i zablokowanie wyjścia zerują pamięć filtrów. Zwiększono precyzję obliczeń stałoprzecinkowych.
2. Przy inicjalizacji sprawdzane są odczyty TDM_CFG2/3/5/6 oraz DC_BLK0/1 i zgodność slotów z otrzymaną tabelą ADT o długości 24 bajtów. Niezgodność rejestrów zatrzymuje uruchamianie wzmacniaczy. Zmiany DVC nadzorcy są dodatkowo sprawdzane odczytem.
3. Wersja diagnostyczna zachowuje zwrotnicę 4,5 kHz. Osobny wariant J715_SPLIT_PREVIEW wymaga J715, speakerID 3 i tabeli 24-bajtowej. Zastosowano niezależnie wyliczone filtry Butterwortha 70 / 2000 / 2150 Hz i wybrany eksperymentalnie zapas 6,02 dB. Nie odwzorowuje pełnej korekcji, fazy, dynamiki ani ochrony Apple. Przykładowo przy 2 kHz tweeter dostaje w nim o 15 dB więcej niż poprzednio. Nie zwiększono analogowego wzmocnienia ani limitu głośności. Ochrona Windows nadal opiera się na parametrach innych modeli J804/J414s. **Wariant testowy nie ma potwierdzenia bezpiecznej pracy na głośnikach.**
4. Nowa wartość rejestru J715SpeakerSpectrumV1 podaje wyniki z 10 ms sygnału co około 500 ms. [Czytnik PowerShell](../../tools/diagnostics/Read-J715Spectrum.ps1) ignoruje pierwszy wpis i powtórzone numery sekwencji. Zapisuje CSV na pulpicie. Nie inicjuje odtwarzania. Pole profile 0 oznacza diagnostykę, 1 prototyp. Kolumny txPeak, vPeak i iPeak podają amplitudy dla 500, 2000, 4000 i 8000 Hz przeliczone na jednostki S16. Puste pole oznacza brak nowego okna lub nieaktywny tor. Zero oznacza wynik poniżej rozdzielczości albo brak energii w danym punkcie. Okna TX i RX są asynchroniczne, opóźnienie kolejek nie jest skompensowane. Należy porównywać wiele kolejnych okien przy ustalonym sygnale, bez wnioskowania o fazie lub impedancji. Pomiary nie są skalibrowane w V, A ani dB SPL.
5. Najpierw potrzebny jest odczyt wersji diagnostycznej przy kontrolowanym sygnale i potwierdzenie wszystkich sześciu tras oraz par V/I. Do potwierdzenia emisji akustycznej potrzebny jest osobny pomiar mikrofonem z rozróżnieniem przetworników. Sam dźwięk stereo ani wspólny mikrofon w oddali nie rozstrzygną, czy obydwa woofery po jednej stronie pracują.

**Weryfikacja.** Skrypt pomiarowy przeszedł z ASan i UBSan, w tym testy skryptów wzmacniaczy, PCM 16/24/32, pakietowania, duplikacji wooferów i syntetycznych 12 kanałów sense. Standardowe testy zaliczone, prywatny test ADT J414s pominięty. Trzy kompilacje ARM64 zakończyły się powodzeniem. Pliki SYS pozostają niepodpisane, bez katalogu instalacyjnego CAT. Nie instalowano sterownika, nie zmieniano partycji ani ustawień rozruchu. Czytnik PowerShell, nowe odczyty I²C, rzeczywiste czasy wykonania w jądrze i pomiar zwrotny wymagają weryfikacji pod Windows.
