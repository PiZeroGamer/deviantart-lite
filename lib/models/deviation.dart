import 'dart:convert';

class DeviationImage {
  final String src;
  final int width;
  final int height;
  final int? filesize;

  const DeviationImage({
    required this.src,
    required this.width,
    required this.height,
    this.filesize,
  });

  factory DeviationImage.fromJson(Map<String, dynamic> json) {
    return DeviationImage(
      src: (json['src'] ?? '').toString(),
      width: (json['width'] is num) ? (json['width'] as num).toInt() : 0,
      height: (json['height'] is num) ? (json['height'] as num).toInt() : 0,
      filesize: (json['filesize'] is num) ? (json['filesize'] as num).toInt() : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'src': src,
        'width': width,
        'height': height,
        if (filesize != null) 'filesize': filesize,
      };
}

class DeviantAuthor {
  final String userId;
  final String username;
  final String userIcon;
  final String type;

  const DeviantAuthor({
    required this.userId,
    required this.username,
    required this.userIcon,
    required this.type,
  });

  factory DeviantAuthor.fromJson(Map<String, dynamic> json) {
    return DeviantAuthor(
      userId: (json['userid'] ?? '').toString(),
      username: (json['username'] ?? 'Unknown').toString(),
      userIcon: (json['usericon'] ?? '').toString(),
      type: (json['type'] ?? 'regular').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'userid': userId,
        'username': username,
        'usericon': userIcon,
        'type': type,
      };
}

class DeviationStats {
  final int comments;
  final int favourites;

  const DeviationStats({
    required this.comments,
    required this.favourites,
  });

  factory DeviationStats.fromJson(Map<String, dynamic> json) {
    return DeviationStats(
      comments: (json['comments'] is num) ? (json['comments'] as num).toInt() : 0,
      favourites:
          (json['favourites'] is num) ? (json['favourites'] as num).toInt() : 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'comments': comments,
        'favourites': favourites,
      };
}

class Deviation {
  final String deviationId;
  final String title;
  final String url;
  final String category;
  final String? categoryPath;
  final int publishedTime;
  final bool isFavourited;
  final bool isMature;
  final bool isDownloadable;
  final bool allowsComments;
  final DeviantAuthor author;
  final DeviationStats stats;
  final DeviationImage? content;
  final DeviationImage? preview;
  final List<DeviationImage> thumbs;

  const Deviation({
    required this.deviationId,
    required this.title,
    required this.url,
    required this.category,
    this.categoryPath,
    required this.publishedTime,
    required this.isFavourited,
    required this.isMature,
    required this.isDownloadable,
    required this.allowsComments,
    required this.author,
    required this.stats,
    this.content,
    this.preview,
    this.thumbs = const [],
  });

  bool get hasImage =>
      (preview?.src.isNotEmpty ?? false) ||
      (content?.src.isNotEmpty ?? false) ||
      thumbs.any((t) => t.src.isNotEmpty);

  /// Optimal thumbnail URL for Wear OS feed cards (saves RAM & battery).
  String? get watchThumbUrl {
    if (thumbs.isNotEmpty) {
      final sorted = [...thumbs]..sort((a, b) => a.width.compareTo(b.width));
      final ideal = sorted.where((t) => t.src.isNotEmpty && t.width >= 200);
      if (ideal.isNotEmpty) return ideal.first.src;
      final anyValid = sorted.where((t) => t.src.isNotEmpty);
      if (anyValid.isNotEmpty) return anyValid.last.src;
    }
    if (preview != null && preview!.src.isNotEmpty) return preview!.src;
    if (content != null && content!.src.isNotEmpty) return content!.src;
    return null;
  }

  /// Higher resolution URL for detail/zoom screen.
  String? get fullPreviewUrl {
    if (preview != null && preview!.src.isNotEmpty) return preview!.src;
    if (content != null && content!.src.isNotEmpty) return content!.src;
    if (thumbs.isNotEmpty) {
      final sorted = [...thumbs]..sort((a, b) => b.width.compareTo(a.width));
      return sorted.first.src;
    }
    return null;
  }

  DateTime? get publishedDate {
    if (publishedTime <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(publishedTime * 1000, isUtc: true)
        .toLocal();
  }

  Deviation copyWith({bool? isFavourited, DeviationStats? stats}) {
    return Deviation(
      deviationId: deviationId,
      title: title,
      url: url,
      category: category,
      categoryPath: categoryPath,
      publishedTime: publishedTime,
      isFavourited: isFavourited ?? this.isFavourited,
      isMature: isMature,
      isDownloadable: isDownloadable,
      allowsComments: allowsComments,
      author: author,
      stats: stats ?? this.stats,
      content: content,
      preview: preview,
      thumbs: thumbs,
    );
  }

  factory Deviation.fromJson(Map<String, dynamic> json) {
    final rawThumbs = json['thumbs'];
    final thumbs = <DeviationImage>[];
    if (rawThumbs is List) {
      for (final item in rawThumbs) {
        if (item is Map<String, dynamic>) {
          thumbs.add(DeviationImage.fromJson(item));
        }
      }
    }

    final rawTime = json['published_time'];
    final publishedTime = rawTime is num
        ? rawTime.toInt()
        : int.tryParse(rawTime?.toString() ?? '') ?? 0;

    return Deviation(
      deviationId: (json['deviationid'] ?? '').toString(),
      title: (json['title'] ?? 'Untitled').toString(),
      url: (json['url'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      categoryPath: json['category_path']?.toString(),
      publishedTime: publishedTime,
      isFavourited: json['is_favourited'] == true,
      isMature: json['is_mature'] == true,
      isDownloadable: json['is_downloadable'] == true,
      allowsComments: json['allows_comments'] == true,
      author: json['author'] is Map<String, dynamic>
          ? DeviantAuthor.fromJson(json['author'] as Map<String, dynamic>)
          : const DeviantAuthor(
              userId: '', username: 'Unknown', userIcon: '', type: 'regular'),
      stats: json['stats'] is Map<String, dynamic>
          ? DeviationStats.fromJson(json['stats'] as Map<String, dynamic>)
          : const DeviationStats(comments: 0, favourites: 0),
      content: json['content'] is Map<String, dynamic>
          ? DeviationImage.fromJson(json['content'] as Map<String, dynamic>)
          : null,
      preview: json['preview'] is Map<String, dynamic>
          ? DeviationImage.fromJson(json['preview'] as Map<String, dynamic>)
          : null,
      thumbs: thumbs,
    );
  }

  Map<String, dynamic> toJson() => {
        'deviationid': deviationId,
        'title': title,
        'url': url,
        'category': category,
        if (categoryPath != null) 'category_path': categoryPath,
        'published_time': publishedTime,
        'is_favourited': isFavourited,
        'is_mature': isMature,
        'is_downloadable': isDownloadable,
        'allows_comments': allowsComments,
        'author': author.toJson(),
        'stats': stats.toJson(),
        if (content != null) 'content': content!.toJson(),
        if (preview != null) 'preview': preview!.toJson(),
        'thumbs': thumbs.map((t) => t.toJson()).toList(),
      };

  String toRawJson() => jsonEncode(toJson());

  factory Deviation.fromRawJson(String raw) =>
      Deviation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

class DeviationMetadata {
  final String deviationId;
  final String description;
  final List<String> tags;

  const DeviationMetadata({
    required this.deviationId,
    required this.description,
    required this.tags,
  });

  factory DeviationMetadata.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final tags = <String>[];
    if (rawTags is List) {
      for (final t in rawTags) {
        if (t is Map<String, dynamic> && t['tag_name'] != null) {
          tags.add(t['tag_name'].toString());
        }
      }
    }
    final rawDesc = (json['description'] ?? '').toString();
    final plainDesc = rawDesc
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .trim();

    return DeviationMetadata(
      deviationId: (json['deviationid'] ?? '').toString(),
      description: plainDesc,
      tags: tags,
    );
  }
}

class DeviantUserProfile {
  final String userId;
  final String username;
  final String userIcon;
  final String type;
  final int watchers;
  final int deviations;

  const DeviantUserProfile({
    required this.userId,
    required this.username,
    required this.userIcon,
    required this.type,
    required this.watchers,
    required this.deviations,
  });

  factory DeviantUserProfile.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : json;
    final statsMap = json['stats'] is Map<String, dynamic>
        ? json['stats'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return DeviantUserProfile(
      userId: (userMap['userid'] ?? '').toString(),
      username: (userMap['username'] ?? 'Unknown').toString(),
      userIcon: (userMap['usericon'] ?? '').toString(),
      type: (userMap['type'] ?? 'regular').toString(),
      watchers: (statsMap['watchers'] is num)
          ? (statsMap['watchers'] as num).toInt()
          : (statsMap['user_deviations'] is num ? 0 : 0),
      deviations: (statsMap['user_deviations'] is num)
          ? (statsMap['user_deviations'] as num).toInt()
          : 0,
    );
  }
}

class DeviationPage {
  final List<Deviation> results;
  final bool hasMore;
  final int? nextOffset;

  const DeviationPage({
    required this.results,
    required this.hasMore,
    this.nextOffset,
  });
}

class DeviantAuthTokens {
  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;
  final bool isUserAuth;

  const DeviantAuthTokens({
    required this.accessToken,
    this.refreshToken,
    required this.expiresAt,
    required this.isUserAuth,
  });

  bool get isExpired =>
      DateTime.now().isAfter(expiresAt.subtract(const Duration(seconds: 60)));
}
