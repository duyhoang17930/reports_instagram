class InstagramClientConfig {
  const InstagramClientConfig({
    this.userAgent = defaultUserAgent,
    this.webAppId = defaultWebAppId,
    this.timeout = const Duration(seconds: 20),
    this.maxPagesPerSync = defaultMaxPagesPerSync,
  });

  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36';
  static const String defaultWebAppId = '936619743392459';
  static const int defaultMaxPagesPerSync = 20;

  final String userAgent;
  final String webAppId;
  final Duration timeout;
  final int maxPagesPerSync;
}
