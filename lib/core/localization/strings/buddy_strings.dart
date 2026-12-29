import '../../widgets/buddy_painter.dart';
import '../strings_base.dart';

/// What [AppBuddy] says when tapped, and its picker page.
class BuddyStrings {
  BuddyStrings._();

  static String get settingsLabel => t(
      tk: 'Kiçijik ýoldaş',
      ru: 'Маленький помощник',
      tr: 'Küçük arkadaş',
      en: 'Little buddy');
  static String get show => t(
      tk: 'Sahypalarda görkez',
      ru: 'Показывать на экране',
      tr: 'Sayfalarda göster',
      en: 'Show on pages');
  static String get hidden =>
      t(tk: 'Gizlenen', ru: 'Скрыт', tr: 'Gizli', en: 'Hidden');
  static String get choose => t(
      tk: 'Ýoldaşyňy saýla',
      ru: 'Выберите друга',
      tr: 'Arkadaşını seç',
      en: 'Choose your buddy');

  static String get promptBody => t(
      tk: 'Ol sahypalarda gezip, saňa ýoldaş bolar. Soň Profil sahypasyndan üýtgedip bilersiň.',
      ru: 'Он будет гулять по страницам вместе с вами. Сменить его можно в профиле.',
      tr: 'Sayfalarda dolaşıp sana eşlik edecek. Sonra Profil sayfasından değiştirebilirsin.',
      en: 'It will wander the pages with you. You can change it later in Profile.');
  static String bookOfTheDay(String? name) {
    final hey = name == null ? '' : '$name, ';
    final text = t(
        tk: 'bu gün muny oka!',
        ru: 'почитай это сегодня!',
        tr: 'bugün bunu oku!',
        en: 'read this today!');
    return hey.isEmpty ? text[0].toUpperCase() + text.substring(1) : hey + text;
  }

  static String because(String title) => t(
      tk: '«${_short(title)}» kitabyny halanyň üçin saýladym',
      ru: 'Выбрал, потому что тебе нравится «${_short(title)}»',
      tr: '«${_short(title)}» kitabını sevdiğin için seçtim',
      en: 'Because you like “${_short(title)}”');

  // ── Being tossed around ──────────────────────────────────────────────────
  static String get ouch =>
      t(tk: 'Waý, agyrdy!', ru: 'Ай, больно!', tr: 'Ah, acıdı!', en: 'Ouch!');
  static String get dizzy => t(
      tk: 'Waý, başym aýlandy!',
      ru: 'Ой, голова кружится!',
      tr: 'Ay, başım döndü!',
      en: 'Whoa, I’m so dizzy!');
  static String sulking(String? name) {
    final to = name == null ? '' : ', $name';
    return t(
        tk: 'Men saňa öýkeledim$to!',
        ru: 'Я на тебя в обиде$to!',
        tr: 'Sana küstüm$to!',
        en: 'I’m not talking to you$to!');
  }

  static String get petMore => t(
      tk: 'Öýkäm ýazylmady... Ýene sypala!',
      ru: 'Ещё дуюсь... Погладь ещё!',
      tr: 'Hâlâ küsüm... Biraz daha sev!',
      en: 'Still upset... Pet me more!');
  static String get forgiven => t(
      tk: 'Bolýar, ýaraşdyk!',
      ru: 'Ладно, мир!',
      tr: 'Tamam, barıştık!',
      en: 'Okay, friends again!');

  static String _short(String title) =>
      title.length <= 34 ? title : '${title.substring(0, 32).trimRight()}…';

  static String get promptDone =>
      t(tk: 'Saýla', ru: 'Выбрать', tr: 'Seç', en: 'Choose');
  static String get promptNoThanks =>
      t(tk: 'Gerek däl', ru: 'Не нужно', tr: 'İstemiyorum', en: 'No thanks');

  static String name(BuddyKind kind) => switch (kind) {
        BuddyKind.pompom =>
          t(tk: 'Ponpon', ru: 'Помпон', tr: 'Ponpon', en: 'Pompom'),
        BuddyKind.cat => t(tk: 'Pişik', ru: 'Котик', tr: 'Kedi', en: 'Kitty'),
        BuddyKind.owl =>
          t(tk: 'Baýguş', ru: 'Совёнок', tr: 'Baykuş', en: 'Owl'),
        BuddyKind.bunny =>
          t(tk: 'Towşan', ru: 'Зайчик', tr: 'Tavşan', en: 'Bunny'),
        BuddyKind.lamb => t(tk: 'Guzy', ru: 'Барашек', tr: 'Kuzu', en: 'Lamb'),
        BuddyKind.book =>
          t(tk: 'Kitapjyk', ru: 'Книжка', tr: 'Kitapçık', en: 'Bookling'),
      };

  /// Small talk, about the reader where something is known about them.
  static List<String> lines({String? name, String? liked, String? reading}) => [
        if (name == null)
          t(
              tk: 'Salam! Bu gün näme okaýarys?',
              ru: 'Привет! Что читаем сегодня?',
              tr: 'Selam! Bugün ne okuyoruz?',
              en: 'Hi! What are we reading today?')
        else ...[
          t(
              tk: 'Salam, $name! Bu gün näme okaýarys?',
              ru: 'Привет, $name! Что читаем сегодня?',
              tr: 'Selam $name! Bugün ne okuyoruz?',
              en: 'Hi $name! What are we reading today?'),
          t(
              tk: '$name, seni görenime şat!',
              ru: '$name, как хорошо, что ты здесь!',
              tr: '$name, seni gördüğüme sevindim!',
              en: '$name, so good to see you!'),
        ],
        if (liked != null)
          t(
              tk: '«${_short(liked)}» kitabyny halaýanyňy bilýärin!',
              ru: 'Я помню, тебе нравится «${_short(liked)}»!',
              tr: '«${_short(liked)}» kitabını sevdiğini biliyorum!',
              en: 'I remember you like “${_short(liked)}”!'),
        if (reading != null)
          t(
              tk: '«${_short(reading)}» kitabyny dowam edelimi?',
              ru: 'Продолжим «${_short(reading)}»?',
              tr: '«${_short(reading)}» kitabına devam edelim mi?',
              en: 'Shall we go on with “${_short(reading)}”?'),
        t(
            tk: 'Ýene bir sahypa okaly!',
            ru: 'Давай ещё одну страницу!',
            tr: 'Hadi bir sayfa daha!',
            en: 'Just one more page!'),
        t(
            tk: 'Men kitaplary gowy görýärin!',
            ru: 'Я обожаю книги!',
            tr: 'Kitapları çok seviyorum!',
            en: 'I love books!'),
        t(
            tk: 'Her gün 15 minut okasaň, uly netije bolar!',
            ru: '15 минут чтения в день — и результат заметен!',
            tr: 'Günde 15 dakika okumak büyük fark yaratır!',
            en: '15 minutes a day makes a big difference!'),
      ];
}
