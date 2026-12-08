import 'package:pooja_pasal/core/network/json_reader.dart';

class Faq {
  final String question;
  final String answer;

  const Faq({required this.question, required this.answer});

  factory Faq.fromJson(Map<String, dynamic> map) =>
      Faq(question: map.str('question'), answer: map.str('answer'));

  Map<String, dynamic> toJson() => {'question': question, 'answer': answer};
}

/// What the Help & Support page shows; edited by admins.
class SupportInfo {
  final String email;
  final String phone;
  final String hours;
  final List<Faq> faqs;

  const SupportInfo(
      {this.email = '',
      this.phone = '',
      this.hours = '',
      this.faqs = const []});

  factory SupportInfo.fromJson(Map<String, dynamic> map) => SupportInfo(
        email: map.str('email'),
        phone: map.str('phone'),
        hours: map.str('hours'),
        faqs: (map['faqs'] is List ? map['faqs'] as List : const <Object?>[])
            .whereType<Map<String, dynamic>>()
            .map(Faq.fromJson)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'email': email,
        'phone': phone,
        'hours': hours,
        'faqs': faqs.map((f) => f.toJson()).toList(),
      };
}
