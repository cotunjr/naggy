# Israrcı Alarm

[English](README.md) · **Türkçe**

Tek alarmla uyanamayanlar için iPhone alarm uygulaması. Başlangıç, bitiş ve aralık seçersin, aradaki bütün alarmlar tek seferde kurulur: 07:20–07:55 arası 2 dakikada bir, toplam 18 alarm. Uygulamanın Türkçe dışındaki dillerdeki adı **Naggy**.

<p>
  <img src="docs/list.png" width="240" alt="Alarm serileri listesi">
  <img src="docs/editor.png" width="240" alt="Seri düzenleme">
  <img src="docs/sounds.png" width="240" alt="Ses seçimi">
</p>

## Özellikler

- **Gerçek alarm.** Apple'ın AlarmKit altyapısını kullanır; sessiz modda, Odak açıkken ve uygulama kapalıyken de çalar.
- **"Uyandım" butonu.** Tek dokunuşla o günün kalan alarmları susar. Tekrarlı seriler sonraki gününde yine çalar.
- **Uyandım demeden susmasın.** İsteğe bağlı: susturulan alarm 30 saniye sonra geri gelir.
- **Tekrar.** İstediğin günlerde ya da bir kez çalar. Seri gece yarısını aşabilir.
- **Ses.** Sistemin varsayılan sesi, altı hazır ses, sessiz ya da kendi MP3, M4A veya WAV dosyan.
- **12 dil:** İngilizce, Türkçe, Almanca, İspanyolca, Fransızca, İtalyanca, Portekizce (Brezilya), Rusça, Japonca, Korece, Basitleştirilmiş Çince ve Arapça.

## Bilmen gerekenler

- iOS 26.1 veya üstü gerekir.
- Uygulamayı Face ID ile kilitleme veya gizleme: iOS, kilitli ya da gizli uygulamaların alarmlarını çalmaz.
- Eklediğin seslerin ilk 29 saniyesi çalar. Spotify ve Apple Music gibi DRM korumalı müzikler kullanılamaz.
- iOS, uygulamaların Saat uygulamasına alarm eklemesine veya ses ve yan tuşları devre dışı bırakmasına izin vermez.

## Gizlilik

Uygulama hiçbir veri toplamaz. Hesap, analiz, reklam ve ağ erişimi yoktur. Serilerin ve eklediğin sesler iPhone'unda kalır.

Derleme ve katkı bilgileri [İngilizce README](README.md#building) içinde.

## Lisans

[MIT](LICENSE)
