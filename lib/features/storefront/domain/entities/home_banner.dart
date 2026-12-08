import 'package:pooja_pasal/core/network/json_reader.dart';

/// A home-screen banner image; [link] is an in-app path to open on tap
/// (e.g. `/festivals/Tihar`), or empty for none.
class HomeBanner {
  final String imageUrl;
  final String link;

  const HomeBanner({required this.imageUrl, this.link = ''});

  factory HomeBanner.fromJson(Map<String, dynamic> map) =>
      HomeBanner(imageUrl: map.str('imageUrl'), link: map.str('link'));

  Map<String, dynamic> toJson() => {'imageUrl': imageUrl, 'link': link};
}
