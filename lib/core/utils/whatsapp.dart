/// A wa.me link that opens WhatsApp on a chat with [phone], with [message]
/// typed in. Nepali mobiles (98XXXXXXXX) get the 977 country code; null
/// when [phone] can't be a WhatsApp number.
Uri? whatsAppUri(String phone, {String message = ''}) {
  var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.length == 10 && digits.startsWith('9')) digits = '977$digits';
  if (digits.length < 10 || digits.length > 15) return null;
  return Uri.https(
      'wa.me', '/$digits', message.isEmpty ? null : {'text': message});
}
