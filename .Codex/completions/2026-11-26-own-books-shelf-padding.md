# Öz Kitaplarym raf boşluğu

`OwnBooksTab` içindeki `ShelfGridSliver` etrafındaki 20 px yatay `SliverPadding` kaldırıldı. Raf artık diğer kitaplık sekmeleri gibi tam genişlikte çiziliyor; rafın kendi iç padding'i kitap kapaklarını ahşap çerçevenin içinde tutuyor. Başlık ve alt açıklamanın boşlukları korundu.

Kontrol: `dart format --output=none --set-exit-if-changed` ve `git diff --check` geçti. `flutter analyze --no-pub` yalnızca dosyada önceden bulunan iki bilgi düzeyi import uyarısı verdi. Cihaz testi kullanıcıya bırakıldı.
