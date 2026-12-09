import 'package:flutter/material.dart';
import 'package:pooja_pasal/shared/widgets/skeleton.dart';

/// What a page shows while its data loads: grey shapes where the rows will
/// be, which feels faster than a spinner and keeps the page from jumping.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    // Never scrolls, and is clipped to the page: it only has to fill it.
    return const ClipRect(
      child: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          physics: NeverScrollableScrollPhysics(),
          child: SkeletonList(),
        ),
      ),
    );
  }
}
