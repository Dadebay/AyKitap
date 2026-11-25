# iPhone XS Max yedek ve güncelleme kontrolü

- Finder'da 21 Kasım 2026 02:06 itibarıyla yerel şifreli yedek tamamlandı; parola kullanıcı tarafından girildi.
- Yedek Finder'ın varsayılan MobileSync konumundan `/Users/dadebay/Developer/iPhone-XS-Max-Backup-2026-11-21/` klasörüne kopyalandı. Kopya yaklaşık 31 GiB; `Manifest.plist` içinde `IsEncrypted=true`, `Status.plist` içinde `SnapshotState=finished` doğrulandı.
- Finder'da güncelleme kontrolü yapıldı. Cihaz için yalnızca iOS 18.7.12 sunuluyor; iOS 27 sunulmuyor.
- Cihaz iOS 18.7.11 sürümünde kaldı. Herhangi bir geri yükleme veya yazılım kurulumu başlatılmadı.
- Apple'ın iOS 27 destek listesi iPhone XS Max'i içermez. Apple'ın cihaza özel yazılım yetkilendirmesi nedeniyle iPhone 18 Pro yazılımı bu cihaza zorlanarak yüklenemez; Finder'daki güncelleme kontrolü bu sınırı doğruladı.
- Kullanıcının veri kaybını kabul etmesi üzerine deneysel yöntemler de araştırıldı. `usbliter8-arctic` araştırma projesinin kendi belgeleri iPhone11,6 için iOS 27 IPSW bulunmadığını ve başka cihaza ait yamaların tuğlalaşma riski taşıdığını belirtiyor. iOS 27'yi XS Max üzerinde çalıştıran doğrulanmış bir kurulum yolu bulunamadı; cihaza müdahale edilmedi.
- GitHub araması `iPhone11,6_27`, `iPhone11,6 27.0`, `d331ap 27.0` ve ilgili depo adlarını kapsadı. `34306/usbliter8-fun` yalnızca iPhone 11 Pro, `Xplo8E/Liter8` yalnızca iPhone 11, `34306/doublera1n` iPhone 11/SE 2 için; `kaffeindecaf/usbliter8-arctic` A12 için 27.x IPSW olmadığını belirtiyor. Bağlı USB aygıtlarında bu deneysel önyükleme yolu için gereken RP2350 kartı da görünmedi. Kurulabilir XS Max iOS 27 paketi bulunamadığından cihaza kurulum denenmedi.
