# ArtTaste — Proje Genel Bakış ve Teknik Devir Dokümanı

> Bu doküman, ArtTaste projesine yeni katılan bir Computer Engineering öğrencisinin projeyi anlayıp yerel geliştirme ortamını çalıştırabilmesi için hazırlanmıştır. İçerik, depodaki güncel kod, yapılandırma ve test sonuçları esas alınarak yazılmıştır. Planlanan özellikler tamamlanmış gibi sunulmamıştır.

---

## 1. Proje Tanıtımı

### ArtTaste nedir?

ArtTaste, kullanıcıların sanat zevklerini bir keşif akışı üzerinden genişletmeyi amaçlayan bir mobil sanat keşif uygulamasıdır. Flutter ile geliştirilen Android/iOS uygulaması; kullanıcı profili, kişiselleştirilmiş öneriler, beğeni/kaydetme etkileşimleri, sanat eseri detayları ve Wikimedia Commons pilot içeriklerini bir araya getirir.

### Hangi problemi çözmeyi amaçlar?

Geleneksel sanat katalogları ve öneri sistemleri genellikle kullanıcıyı zaten tanıdığı sanatçılara, akımlara veya türlere hapseder. ArtTaste'in temel fikri şudur:

> Kişiselleştirme, kullanıcının mevcut zevkini yansıtan bir sınır değil; yeni ve tanıdık olmayan sanatçıları keşfetmesini sağlayan bir başlangıç noktası olmalıdır.

Bu nedenle uygulama yalnızca "en yüksek skorlu 20 eser" göstermek yerine farklı keşif bölümleri sunar:

- kullanıcının tercihlerine uyan kişisel başlangıçlar;
- kullanıcının zevkiyle dolaylı olarak bağlantılı eserler;
- katalogda yeni/az bilinen kaynaklardan gelen eserler;
- güvenilir metaveri varsa tema üzerinden keşif.

### Hedef kullanıcılar

- Sanatla ilgilenen ancak nereden başlayacağını bilmeyen kullanıcılar.
- Belirli akım/tür seçimlerinin ötesine geçmek isteyen sanat izleyicileri.
- Yeni sanatçıları ve bağımsız kaynakları keşfetmek isteyen kullanıcılar.
- Ders projesi kapsamında uygulamayı değerlendiren eğitmenler ve geliştiriciler.

### Benzer uygulamalardan farkı

ArtTaste yalnızca bir müze kataloğu veya statik öneri listesi değildir:

- Tercihler açıkça seçilir, sonradan **My Preferences** ekranından değiştirilebilir.
- Öneri motoru ağırlıklı, açıklanabilir ve deterministik bir içerik skorlaması kullanır.
- Keşif akışı, kişiselleştirilmiş sonuçların ötesine geçen bağımsız bölümler içerir.
- Kaynak, lisans ve atıf bilgileri veri modelinde korunur.
- Wikimedia Commons pilotu ile müze dışı sanatçı içerikleri de kataloğa katılabilir.

---

## 2. Ana Özellikler

### Tamamlanmış özellikler

| Özellik | Durum | Açıklama |
|---|---|---|
| Kullanıcı kaydı ve giriş | Tamamlandı | Firebase Authentication e-posta/şifre akışı |
| Onboarding | Tamamlandı | 6 adımlı tercih seçimi; görsel sanat örnekleri ve renk paleti |
| Kişiselleştirilmiş öneriler | Tamamlandı | FastAPI üzerinden ağırlıklı içerik skorlaması |
| Discover akışı | Tamamlandı | Instagram tarzı dikey akış; bağımsız bölümler |
| Beğeni / beğenmeme / kaydetme | Tamamlandı | Firestore `users/{uid}/interactions` alt koleksiyonu |
| Sanat eseri detay sayfası | Tamamlandı | Görsel, metadata, atıf/lisans bilgisi |
| Kaydedilen eserler | Tamamlandı | Saved ekranı; etkileşim akışıyla senkron |
| My Preferences | Tamamlandı | Mevcut tercihleri düzenleme ve kaydetme |
| Sanatçı/eser bilgileri | Tamamlandı | Firestore `artists` ve `artworks` |
| Kaynak ve lisans gösterimi | Tamamlandı | Detay ekranında atıf/lisans alanları |
| Wikimedia Commons pilotu | Kısmen tamamlandı | 12 eser / 4 sanatçı yerel Emulator'da; R2 görselleri demo |
| Sponsorlu demo gönderisi | Tamamlandı | Tuana Atalay — *The Wound*, For You ilk gönderi |
| Görsel onboarding | Tamamlandı | Katalog görselleri + yerel temsili görseller + renk swatch'ları |

### Planlanan / kısmen tamamlanan özellikler

- Gerçek sponsorluk yönetimi, kampanya paneli ve ödeme altyapısı **yoktur**.
- Üretim Firebase/R2 dağıtımı yapılmamıştır.
- 12 Commons eserinin tüm R2 nesneleri bu doküman hazırlanırken tek tek denetlenmemiştir.
- Sanatçı başvuru/profil sistemi ve sergi kaynakları henüz yoktur.
- "My Art Taste" (etkileşimlerden çıkarılan zevk profili) ayrı bir gelecek özelliğidir; mevcut My Preferences ekranı yalnızca açık kullanıcı seçimlerini düzenler.
- Feed pagination'ı ağ tabanlı değil, yerel katalog üzerinden çalışır.

---

## 3. Uygulama Mimarisi

### Teknolojiler ve sorumluluklar

#### Flutter / Dart

- Android ve iOS için ortak kullanıcı arayüzü.
- GoRouter tabanlı yönlendirme.
- Riverpod ile durum yönetimi.
- Firebase Auth, Cloud Firestore ve HTTP API istemcileri.
- `cached_network_image` üzerinden R2 görselleri; `ArtworkImage` bileşeni ortak User-Agent ve hata/fallback davranışı sağlar.

#### Firebase Authentication

- E-posta/şifre ile kayıt ve giriş.
- Kullanıcı oturumunun geri yüklenmesi.
- Yerel geliştirmede Auth Emulator (`127.0.0.1:9099`).

#### Cloud Firestore

- `users/{uid}`: profil, açık tercihler, hariç tutulan türler, onboarding durumu.
- `users/{uid}/interactions/{artworkId}`: like/dislike/save durumu.
- `artworks/{artworkId}`: sanat eseri metadata, görsel URL'leri, lisans/atıf.
- `artists/{artistId}`: sanatçı bilgileri.
- Yerel geliştirmede Firestore Emulator (`127.0.0.1:8080`).

#### Python / FastAPI

- `/health`: servis sağlığı.
- `GET /v1/recommendations`: Firebase ID token doğrulaması, profil ve katalog okuma, öneri üretimi.
- `POST /v1/recommendations/preview`: geliştirme ortamında stateless önizleme; production'da kapalı olabilir.
- Firestore Admin SDK ile Emulator veya (yapılandırılırsa) gerçek Firebase erişimi.

#### Öneri motoru

- Saf Python içerik skorlaması.
- Ağırlıklı tercih eşleşmesi, sanatçı çeşitliliği, hariç tutulan türler, beğenilmeyen eserler.
- Skor açıklaması üretir.
- Ağırlıklar ve davranış Bölüm 4'te ayrıntılıdır.

#### Cloudflare R2

- Sanat eseri görsellerinin public HTTPS dağıtımı.
- Uygulama görseli R2'den yükler.
- R2 public geliştirme URL'si, Cloudflare'in script/tarayıcı imzası kontrollerine takılabildiği için `ArtworkImage` özel bir `User-Agent` gönderir:
  `ArtTaste/1.0 (art discovery app)`.

### Bileşen iletişimi

```mermaid
flowchart LR
    U[Kullanıcı] --> A[Flutter uygulaması]
    A -->|Firebase ID token| AUTH[Firebase Authentication]
    A -->|Profil / etkileşim / katalog okuma| FS[Cloud Firestore]
    A -->|GET /v1/recommendations\nBearer ID token| API[FastAPI Recommendation Service]
    API -->|ID token doğrulama| AUTH
    API -->|Profil, katalog, etkileşim okuma| FS
    API -->|Öneri + açıklama| A
    A -->|HTTPS görsel isteği\nUser-Agent| R2[Cloudflare R2]
    R2 -->|JPEG/PNG/WEBP| A
```

Yerel geliştirmede Flutter uygulaması, Auth/Firestore Emulator'larına ve FastAPI'ye `127.0.0.1` üzerinden bağlanır. Fiziksel Android cihazda bu loopback adresleri ADB reverse ile bilgisayardaki servislere yönlendirilir.

---

## 4. Öneri Sistemi

### Tercih kategorileri

- `movements`
- `artworkTypes`
- `colors`
- `themes`
- `periods`

Ayrıca profilde `excludedTypes` bulunur.

### Gerçek skorlama ağırlıkları

Kod: `services/recommendation/app/domain/scoring.py`

```text
movements:      0.32
artworkTypes:   0.25
colors:         0.18
themes:         0.15
periods:        0.10
```

Toplam ağırlık 1.00'dır. Eksik kategoriler skorlamaya dahil edilmez; kalan aktif kategorilerin ağırlıkları normalize edilir.

### Skorlama davranışı

- Hareket, tür ve dönem gibi tekil alanlar eşleşirse `1.0`, eşleşmezse `0.0` alır.
- Renk ve tema gibi çoklu alanlarda eşleşen değer sayısı / seçilen değer sayısı kullanılır.
- Katalogdaki aynı `artworkId` tekilleştirilir.
- Aynı sanatçıdan en fazla **2** eser ilk seçimde alınır; yeterli sanatçı yoksa ertelenen eserler daha sonra eklenir (`DEFAULT_MAX_PER_ARTIST = 2`).
- Sıralama deterministiktir: skor azalan, ardından `artistId`, `title`, `artworkId`.
- Sonuç limiti API'de varsayılan 20, en fazla 30'dur.

### Eksik metadata

- Bir kategoride kullanıcı tercihi yoksa veya eserde o kategorinin metadata'sı yoksa kategori atlanır.
- Hiçbir kategori aktif değilse veya hiçbir tercih eşleşmiyorsa fallback keşif adayları kullanılır.
- Fallback açıklaması, tercih seçilip seçilmediğine göre farklıdır.
- Eksik `artMovement`, `colors`, `themes` gibi alanlar uydurulmaz.

### Hariç tutulan türler

`excludedTypes`, skorlama öncesinde katalogdan çıkarılır. API `excludedCount` değerini döndürür.

### Beğenilmeyen eserler

FastAPI, kullanıcının `users/{uid}/interactions` alt koleksiyonundaki `reaction == "dislike"` kayıtlarını okur ve bu eserleri adaylardan çıkarır.

### Açıklama üretimi

Eşleşen kategoriler şu biçimde birleştirilir:

```text
Matches type: painting; color: warm; theme: portrait
```

Hiçbir tercih eşleşmezse uygun fallback açıklaması üretilir. Açıklama, önerinin hangi metadata üzerinden geldiğini şeffaf biçimde gösterir.

### For You ile Discover bölümleri arasındaki fark

- **For You**, FastAPI'nin kişiselleştirilmiş skorlama sonucunu kullanır.
- **New to ArtTaste**, katalogdaki Met dışı kaynakları (ör. Wikimedia Commons) kaynak bazlı olarak gösterir; kişisel skor iddiası yoktur.
- **Beyond the Familiar**, kullanıcı tercihleriyle ortak renk/tema/tür/dönem üzerinden bağlantı kurar; farklı hareketleri keşfe açar.
- **Explore a Feeling**, güvenilir tema metadata'sı olan eserleri bir tema etrafında toplar.

---

## 5. Discover Akışı

### Mevcut mimari

Discover akışı, tek bir statik liste yerine bağımsız bölümlerden oluşur:

1. **For You**
2. **New to ArtTaste**
3. **Beyond the Familiar**
4. **Explore a Feeling**

Akış artık Instagram tarzı büyük görsel gönderiler kullanır. Her gönderi:

- büyük, doğal oranlı görsel;
- sanatçı adı;
- eser adı;
- tür;
- keşif açıklaması;
- kaynak etiketi;
- like / dislike / save / detay kontrolleri.

### Bölüm uygunluğu

- For You: API önerileri + katalog eşleşmesi + beğenilmeyenlerin çıkarılması.
- New to ArtTaste: `sourceType` Met dışı olan katalog eserleri.
- Beyond the Familiar: kullanıcı tercihleriyle en az bir ortak metadata sinyali; hareket zaten seçiliyse dışlanır.
- Explore a Feeling: en az 3 uygun eser içeren bir tema; uygun tema yoksa bölüm gizlenir.

### Tekilleştirme

Bölümler öncelik sırasıyla oluşturulur ve bir eser bir kez kullanılır:

```text
For You → New to ArtTaste → Beyond the Familiar → Explore a Feeling
```

### Sayfalama

- İlk sayfa: bölüm başına 6 gönderi.
- Akışın sonuna yaklaşıldığında sonraki 6 gönderi açılır.
- Tüm katalog zaten bir kez yüklendiği için ek Firestore/API isteği yapılmaz.
- Katalog tükendiğinde "You've reached the end of the collection." mesajı gösterilir.
- Akış **sonsuz değildir**; mevcut katalogla sınırlıdır.

### Etkileşim davranışı

- **Like:** Firestore'a yazılır; akış sıfırlanmaz.
- **Save:** Firestore'a yazılır; ikon hemen güncellenir.
- **Dislike:** Firestore'a yazılır, gönderi yerel olarak gizlenir; tam akış yeniden yüklenmez.
- **Detay:** Mevcut sanat eseri detay rotasına gider.
- **Dönüş:** Stateful ekran ve `ScrollController` sayesinde yüklenen içerik ve kaydırma konumu korunur.

### Sponsorlu demo gönderisi

- Tuana Atalay — *The Wound* (Digital Art).
- For You bölümünün ilk gönderisi.
- Yerel asset: `app/assets/sponsored/the_wound.png`.
- `demo_sponsored_the_wound` ID'siyle katalogdan ayrıdır.
- Organik skorlamaya girmez, diğer bölümlerde görünmez.
- Like/save mevcut etkileşim altyapısını kullanır; dislike kontrolü gizlidir.
- Detay rotası: `/sponsored/the-wound`.

---

## 6. Veri Modeli

Ayrıntılı kaynak: `docs/02-data-model.md` ve Firestore rules.

### `users/{uid}`

```json
{
  "uid": "firebaseUid",
  "email": "ada@example.com",
  "preferences": {
    "movements": [],
    "artworkTypes": [],
    "colors": [],
    "themes": [],
    "periods": [],
    "version": 1
  },
  "excludedTypes": [],
  "schemaVersion": 1,
  "onboardingCompleted": false,
  "createdAt": "<server timestamp>",
  "updatedAt": "<server timestamp>"
}
```

- `uid` belge ID'siyle aynıdır.
- `preferences` açık kullanıcı seçimleridir; türetilmiş zevk skoru değildir.
- My Preferences yalnızca `preferences`, `excludedTypes` ve `updatedAt` alanlarını günceller; `onboardingCompleted` korunur.
- Profil sahibi yalnızca kendi belgesini okuyabilir/güncelleyebilir.

### `artworks/{artworkId}`

Önemli alanlar:

```text
artworkId, title, artist, artistId, imageUrl, sourceImageUrl,
sourceType, license, licenseUrl, attribution, creditLine,
sourceUrl, sourceFileId, sourceMuseum, metadataSource,
isPublicDomain, isSponsored, artworkType, artMovement,
historicalPeriod, colors, themes, description, creationDate,
sourceObjectId, sourceArtistId, sourceArtistRole,
redistributionAllowed, commercialUseAllowed, shareAlike,
imageModified, schemaVersion, createdAt, updatedAt
```

- `imageUrl`: uygulamanın kullandığı teslim URL'si (R2 olabilir).
- `sourceImageUrl`: orijinal kaynak görsel URL'si.
- `sourceUrl`: orijinal kaynak sayfası.
- Lisans/atıf alanları kaynakla birlikte korunur.
- Mevcut Met kayıtlarında bazı kaynak alanları legacy olarak `null` olabilir.

### `artists/{artistId}`

```text
artistId, name, biography, imageUrl, website,
artistType, sourceArtistId, schemaVersion, createdAt, updatedAt
```

- `artistType`: `individual`, `collective` veya `unknown`.
- `sourceArtistId` kaynak otorite ID'sidir; Commons sanatçılarında `null` olabilir.

### `users/{uid}/interactions/{artworkId}`

```text
artworkId, reaction, saved, createdAt, updatedAt
```

- `reaction`: `like`, `dislike` veya `null`.
- `saved`: boolean.
- Dislike edilen eserler öneri API'sinde ve Discover bölümlerinde filtrelenir.

### İlişkiler

- `artworks.artistId` → `artists.artistId`.
- `artworks.sourceArtistId` kaynak sistemdeki sanatçı ID'sidir; uygulama ilişkisi `artistId` üzerindendir.
- Etkileşim belgesi `users/{uid}` altındadır; eser ilişkisi `artworkId` ile kurulur.
- Sponsorlu demo kaydı Firestore'da değildir; statik `DemoSponsoredArtwork` yapılandırmasıdır.

---

## 7. Sanat Eseri Kaynakları ve Telif

### Met Museum veri seti

- 120 sanat eseri, 29 sanatçı.
- Met Open Access kaynaklı; mevcut katalog kayıtları `license: CC0` ve public domain olarak işaretlidir.
- Kaynak URL, object ID ve sanatçı rolleri korunur.
- Met importer ve doğrulama akışı bu veri seti için kullanılır.

### Wikimedia Commons pilotu

- 12 uygun eser, 4 sanatçı yerel Firestore Emulator'a aktarılmıştır.
- Commons kayıtları CC BY-SA 3.0 veya CC BY-SA 4.0 lisanslıdır.
- Atıf, lisans URL'si, kaynak dosya sayfası, kaynak dosya ID'si, ticari kullanım ve share-alike bilgileri korunur.
- Sanatçı/eser metadata'sı bazı alanlarda eksiktir; eksik `colors`, `themes`, `artMovement` uydurulmamıştır.

### R2'nin rolü

Cloudflare R2, görsellerin uygulamaya daha güvenilir biçimde teslim edilmesi için kullanılır.

- `sourceImageUrl`: orijinal Commons/Met URL'si.
- `imageUrl`: R2 public HTTPS teslim URL'si.
- R2 public geliştirme alanı, uygun User-Agent olmadan Cloudflare hata 1010 döndürebilir; uygulama bu nedenle özel User-Agent gönderir.
- R2, kaynak lisansın yerini almaz; atıf ve lisans yükümlülükleri devam eder.

### Kamuya açık olması yeniden dağıtım hakkı demek değildir

Bir görselin internette herkese açık olması, onu yeniden dağıtma veya ticari kullanma hakkı verdiği anlamına gelmez. Bu nedenle:

- yalnızca lisansı doğrulanmış kaynaklar kataloğa alınmalıdır;
- CC BY-SA lisansında atıf, lisans bağlantısı ve share-alike yükümlülüğü korunmalıdır;
- değiştirilmiş görsellerde `imageModified` ve türev lisans bilgisi tutulmalıdır;
- kaynak dosya sayfası ve atıf bilgisi silinmemelidir.

---

## 8. Mevcut Geliştirme ve Test Durumu

### Doğrulanan sonuçlar

```text
Flutter testleri:   118 passed
Backend testleri:    64 passed
Data testleri:      135 passed
flutter analyze:    No issues found
```

### Fiziksel cihaz

- Bağlı cihaz: Xiaomi Android (`595xjjs4obwgugtc`).
- Debug APK fiziksel cihaza kuruldu ve çalıştırıldı.
- Discover akışı, R2 görselleri, sponsorlu gönderi ve My Preferences ekranı cihazda doğrulandı.
- Onboarding görsel değişiklikleri otomatik testlerle doğrulandı; mevcut hesap onboarding'i tamamladığı için cihazda onboarding ekranına yeniden girilmedi.

### Yerel Emulator yapılandırması

```text
Firebase Auth Emulator:       127.0.0.1:9099
Firestore Emulator:           127.0.0.1:8080
FastAPI:                      127.0.0.1:8000
ADB reverse:                  9099, 8080, 8000
Flutter Emulator project:     demo-arttaste
Flutter runtime config:       USE_FIREBASE_EMULATOR=true
                              FIREBASE_EMULATOR_HOST=127.0.0.1
                              API_BASE_URL=http://127.0.0.1:8000
```

### Bilinen sınırlar

- Uygulama şu anda yerel Emulator'a bağımlıdır; bu APK başka bir kişinin telefonunda tek başına çalışmaz.
- Feed pagination'ı yerel katalog üzerinden çalışır; ağ tabanlı sonsuz akış değildir.
- 12 Commons eserinin tüm R2 nesneleri ayrıntılı biçimde denetlenmemiştir.
- Yalnızca 1 R2 nesnesi (Amanari) açıkça doğrulanmıştır; diğer teslim URL'leri uygulama üzerinden görülebilir.
- My Art Taste / etkileşimlerden öğrenen profil henüz yoktur.
- Gerçek sponsorluk, ödeme, kampanya yönetimi ve üretim dağıtımı yoktur.
- Onboarding'de bazı hareketler için gerçek katalog görseli yoktu; bunlar yerel temsili görsellerle desteklendi.
- Debug R2 ekranı ve `MMC_CONFIG` debug logu hâlâ kodda bulunmaktadır.
- Çalışma ağacı commit edilmemiştir; HEAD `b3c90df`.

---

## 9. Proje Yapısı

```text
arttaste/
├── app/
│   ├── assets/
│   │   ├── onboarding/            # Temsili cubism/abstract/surrealism/contemporary görselleri
│   │   └── sponsored/             # The Wound demo görseli
│   ├── lib/
│   │   ├── app/                   # Router, theme, uygulama kabuğu
│   │   ├── core/                  # Config, sabitler, hata yönetimi, async yardımcıları
│   │   └── features/
│   │       ├── auth/
│   │       ├── onboarding/
│   │       ├── catalog/
│   │       ├── recommendations/
│   │       ├── interactions/
│   │       ├── home/
│   │       ├── profile/
│   │       ├── preferences/
│   │       └── debug/
│   ├── test/
│   └── pubspec.yaml
├── data/
│   ├── curated/                   # Met kataloğu, sanatçılar, CSV/JSON
│   ├── pilots/                    # Commons pilot manifesti
│   ├── scripts/                   # Adapter, importer, R2 migration, validation
│   ├── tests/                     # Python veri testleri
│   └── reports/
├── docs/                          # Mimari, veri modeli, API, planlama belgeleri
├── firebase/                      # firestore.rules, indexes, emulator config
├── services/
│   └── recommendation/            # FastAPI servisi, scoring, testler
├── scripts/                       # Yerel geliştirme shell scriptleri
├── tools/                         # Flutter SDK, Android SDK, pub cache, lokal araçlar
├── README.md
└── PROJECT_OVERVIEW.md
```

### Dizin sorumlulukları

- `app/`: Flutter uygulaması, UI, Riverpod durum yönetimi, modeller, testler.
- `data/`: Katalog verisi, import/adapter/migration scriptleri, Python veri testleri ve pilot manifesti.
- `firebase/`: Firestore güvenlik kuralları, indeksler ve Emulator yapılandırması.
- `docs/`: Veri modeli, mimari, API sözleşmesi, ortam ve uygulama planı.
- `services/recommendation/`: FastAPI servisi, skorlama motoru, repository'ler ve backend testleri.
- `scripts/`: `dev.ps1` / `check.ps1` gibi yerel geliştirme yardımcıları.
- `tools/`: Projeye özel Flutter/Android SDK ve önbellek dizinleri; uygulama kodu değildir.

---

## 10. Projeyi Çalıştırma

### Önkoşullar

- Windows PowerShell.
- Projeyle birlikte gelen Flutter ve Android SDK (`tools/` altında).
- Node.js/Firebase CLI.
- Python 3.11 ve servis sanal ortamları.
- Fiziksel Android cihaz veya Android Emulator.
- Yerel `demo-arttaste` Firebase Emulator projesi.

### 1. Geliştirme ortamını hazırla

```powershell
cd C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste
.\scripts\dev.ps1
```

Bu script yalnızca mevcut PowerShell oturumuna Flutter/Android/Pub/Gradle yollarını ekler.

### 2. Firebase Emulator'larını başlat

```powershell
cd .\firebase
firebase emulators:start --project demo-arttaste
```

Beklenen portlar:

```text
Auth:      9099
Firestore: 8080
UI:        4000
```

Emulator'ın `demo-arttaste` projesinde çalıştığından emin olun. Üretim Firebase projesine bağlanmayın.

### 3. Katalog verisini Emulator'a yükle

İlgili import scriptleri `data/scripts/` altındadır. Met importer varsayılan olarak dry-run çalışır; yazma modu yalnızca açık Emulator onayı ile kullanılmalıdır:

```powershell
data\.venv\Scripts\python.exe data\scripts\seed_firestore.py
```

Üretim Firebase'e import yapılmamalıdır. Commons pilotu için `build_commons_canonical_pilot.py`, `import_catalog.py` ve `merge_r2_patch.py` akışları incelenmelidir.

### 4. FastAPI backend'i başlat

```powershell
cd .\services\recommendation
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --port 8000
```

Emulator modu için `.env.example` temel alınarak aşağıdaki değişkenler yerel olarak ayarlanmalıdır:

```text
ARTTASTE_ENVIRONMENT=development
ARTTASTE_FIREBASE_PROJECT_ID=demo-arttaste
ARTTASTE_FIREBASE_EMULATOR_MODE=true
ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
ARTTASTE_FIRESTORE_EMULATOR_HOST=127.0.0.1:8080
```

Gerçek kimlik bilgileri, token veya secret bu dokümana/repoya yazılmamalıdır.

Sağlık kontrolü:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/health
```

### 5. Flutter uygulamasını çalıştır

Android Emulator için:

```powershell
cd .\app
flutter run `
  --dart-define=USE_FIREBASE_EMULATOR=true `
  --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2 `
  --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Fiziksel Android cihaz için (ADB reverse kullanılıyorsa):

```powershell
adb reverse tcp:9099 tcp:9099
adb reverse tcp:8080 tcp:8080
adb reverse tcp:8000 tcp:8000

flutter run `
  --dart-define=USE_FIREBASE_EMULATOR=true `
  --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 `
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

### 6. Debug APK üret

```powershell
cd .\app

flutter build apk --debug `
  --dart-define=USE_FIREBASE_EMULATOR=true `
  --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 `
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

APK:

```text
app/build/app/outputs/flutter-apk/app-debug.apk
```

Bu APK yalnızca aynı makinedeki Emulator/backend ve ADB reverse yapılandırmasıyla çalışır. Başka bir kullanıcıya tek başına dağıtılamaz.

---

## 11. Gelecek Geliştirme

Aşağıdakiler **planlanan** çalışmalardır; tamamlanmış özellik değildir:

- Instagram tarzı akışın daha da zenginleştirilmesi (video, carousel, gelişmiş animasyonlar).
- Sanatçı ve galeri keşif sayfaları.
- Yeni müze, sergi ve açık erişim kaynakları.
- Sanatçı başvuru ve profil yönetimi.
- Telif/lisans doğrulama iş akışları.
- Açıkça etiketlenmiş sponsorlu içerik için gerçek kampanya altyapısı ve olası monetizasyon.
- Etkileşimlerden öğrenen "My Art Taste" profili.
- Ağ tabanlı feed pagination'ı ve daha büyük katalog ölçekleme.
- Üretim Firebase/R2 dağıtımı, izleme ve hata raporlama.
- iOS fiziksel cihaz doğrulaması.

---

## 12. Bilinen Sınırlar ve Devir Notları

### Teknik sınırlar

- Yerel Emulator bağımlılığı; APK taşınabilir değildir.
- Feed pagination'ı yerel katalog üzerinden çalışır; sonsuz veri akışı değildir.
- 12 Commons eserinin R2 nesne denetimi tamamlanmamıştır.
- Bazı onboarding kategorileri için gerçek katalog görseli yoktur; temsili yerel asset kullanılır.
- My Art Taste ve etkileşim tabanlı öğrenme yoktur.
- Gerçek sponsorluk/ödeme/kampanya yönetimi yoktur.
- Üretim dağıtımı yapılmamıştır.
- Debug R2 ekranı, `MMC_CONFIG` debug logu ve geçici debug route temizlenmelidir.
- Tüm çalışma ağacı commit edilmemiştir; HEAD `b3c90df`.

### Güvenlik ve veri bütünlüğü

- Üretim Firebase'e yazma yapılmamalıdır.
- R2 kimlik bilgileri, Firebase token'ları ve servis secret'ları loglanmamalı, commit edilmemelidir.
- Firestore kuralları istemci yazma yetkisini kısıtlar; katalog yazıları Admin SDK/Emulator import ile yapılmalıdır.
- R2 nesneleri üzerinde değişiklik yapmadan önce hedef bucket ve anahtar doğrulanmalıdır.
- Yeni görsel eklenirken lisans, atıf ve kaynak URL'si olmadan katalog kaydı oluşturulmamalıdır.
- `excludedTypes`, kullanıcı tercihleri ve etkileşimler kullanıcı sahipliği kurallarına uymalıdır.

### Yeni geliştirici için önce okunması gerekenler

1. `docs/02-data-model.md`
2. `docs/08-api-contract.md`
3. `services/recommendation/app/domain/scoring.py`
4. `app/lib/features/recommendations/presentation/recommendation_feed_screen.dart`
5. `app/lib/features/recommendations/domain/discovery_feed.dart`
6. `firebase/firestore.rules`
7. `data/scripts/README.md`

### Bilinemeyen / doğrulanamayan bilgiler

- 12 Commons eserinin tamamının R2 nesne boyutu, MIME türü ve SHA-256 metadata'sı bu doküman hazırlanırken tek tek doğrulanmamıştır.
- Üretim ortamı performansı, ölçeklenmesi ve gerçek kullanıcı davranışı test edilmemiştir.
- iOS fiziksel cihaz doğrulaması yapılmamıştır.
- Onboarding görsel değişiklikleri cihazda yeni bir onboarding hesabıyla görsel olarak doğrulanmamıştır; otomatik testler ve önceki video incelemesi esas alınmıştır.
