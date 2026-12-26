import '../strings_base.dart';

class SupportStrings {
  static String get title =>
      t(tk: 'Goldaw', ru: 'Поддержка', tr: 'Destek', en: 'Support');
  static String get team => t(
      tk: 'Aýkitap goldaw',
      ru: 'Поддержка Aýkitap',
      tr: 'Aýkitap destek',
      en: 'Aýkitap support');
  static String get empty => t(
      tk: 'Goldawa iberen hatlaryňyz şu ýerde görüner.',
      ru: 'Ваши обращения появятся здесь.',
      tr: 'Destek taleplerin burada görünecek.',
      en: 'Your support conversations will appear here.');
  static String get write => t(
      tk: 'Habar ýazyň',
      ru: 'Напишите сообщение',
      tr: 'Mesaj yaz',
      en: 'Write a message');
  static String get newProblem => t(
      tk: 'Täze mesele',
      ru: 'Новое обращение',
      tr: 'Yeni destek talebi',
      en: 'New request');
  static String get retry => t(
      tk: 'Gaýtadan synanyş', ru: 'Повторить', tr: 'Tekrar dene', en: 'Retry');
  static String get send =>
      t(tk: 'Iber', ru: 'Отправить', tr: 'Gönder', en: 'Send');
  static String get unavailable => t(
      tk: 'Bu hat tapylmady.',
      ru: 'Обращение не найдено.',
      tr: 'Destek talebi bulunamadı.',
      en: 'Conversation not found.');
  static String status(String value) => switch (value) {
        'answered' => t(
            tk: 'Jogap berildi',
            ru: 'Есть ответ',
            tr: 'Yanıtlandı',
            en: 'Answered'),
        'closed' =>
          t(tk: 'Ýapyldy', ru: 'Закрыто', tr: 'Kapatıldı', en: 'Closed'),
        _ => t(
            tk: 'Jogap garaşylýar',
            ru: 'Ожидает ответа',
            tr: 'Yanıt bekliyor',
            en: 'Awaiting support'),
      };
}
