import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/festival.dart';

/// A festival collection card: the admin's photo (darkened for legible
/// text) or its colour, with the name and how many items it has.
class FestivalTile extends StatelessWidget {
  final Festival festival;
  final double? width;
  final bool large;

  const FestivalTile(
      {super.key, required this.festival, this.width, this.large = false});

  @override
  Widget build(BuildContext context) {
    final color = festival.displayColor;
    final count = festival.productCount;
    return Semantics(
      button: true,
      label: tr('{0} collection, {1} items', [festival.name, count]),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: () =>
            context.push(RouteNames.festivalCollectionPath(festival.name)),
        child: Ink(
          width: width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            gradient: LinearGradient(
              colors: [color, Color.lerp(color, Colors.black, 0.25)!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (festival.imageUrl.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: festival.imageUrl,
                    fit: BoxFit.cover,
                    color: Colors.black.withAlpha(90),
                    colorBlendMode: BlendMode.darken,
                    errorWidget: (_, __, ___) => const SizedBox.shrink(),
                  )
                else
                  Align(
                    alignment:
                        Alignment(large ? 0.82 : 0, large ? -0.6 : -0.62),
                    child: PujaGlyphView.onColour(
                        PujaGlyph.forFestival(festival.name),
                        size: large ? 76 : 54),
                  ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(festival.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: large ? 16 : 12,
                              fontWeight: FontWeight.bold)),
                      Text(count == 1 ? tr('1 item') : tr('{0} items', [count]),
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: large ? 12 : 10)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
