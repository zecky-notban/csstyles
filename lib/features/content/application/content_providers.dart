import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/challenge_content_loader.dart';
import '../domain/challenge_content.dart';

final Provider<ContentSource> contentSourceProvider = Provider<ContentSource>(
  (Ref ref) => const BundledContentSource(),
);

final FutureProvider<ContentLibrary> contentLibraryProvider =
    FutureProvider<ContentLibrary>((Ref ref) {
      return ChallengeContentLoader(ref.watch(contentSourceProvider)).load();
    });
