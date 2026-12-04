/// 常见应用/服务分组的域名规则。
///
/// 这里只列**需要单独出站**的服务：串流、AI、社交、开发工具等。
/// 国内服务由 [chinaDomainSuffixes] 统一走直连，不在此重复。
library;

/// 一个应用分组。
class AppGroup {
  const AppGroup({
    required this.id,
    required this.label,
    required this.domains,
    this.description = '',
  });

  /// 稳定标识，用于生成 rule_set / outbound tag。
  final String id;

  /// 展示名，例如「流媒体」。
  final String label;

  /// 命中的域名后缀列表。
  final List<String> domains;

  /// 简短说明，展示在 UI 上。
  final String description;
}

/// 内置应用分组表。
///
/// 分组成立的前提是「用户可能想给这类流量指定特定节点」，
/// 例如流媒体要解锁区、AI 要原生 IP。纯技术类服务（CDN、
/// 证书校验）不单独分组。
const List<AppGroup> appCatalog = [
  AppGroup(
    id: 'streaming',
    label: '流媒体',
    description: 'Netflix / Disney+ / HBO 等解锁区内容',
    domains: [
      'netflix.com',
      'nflxvideo.net',
      'nflximg.net',
      'nflxext.com',
      'disneyplus.com',
      'disney.com',
      'dssott.com',
      'bamgrid.com',
      'hbomax.com',
      'max.com',
      'hulu.com',
      'primevideo.com',
      'amazonvideo.com',
      'youtube.com',
      'youtu.be',
      'ytimg.com',
      'googlevideo.com',
      'twitch.tv',
      'ttvnw.net',
      'spotify.com',
      'scdn.co',
    ],
  ),
  AppGroup(
    id: 'ai',
    label: 'AI 服务',
    description: '需要原生 IP 的模型服务',
    domains: [
      'openai.com',
      'chatgpt.com',
      'oaistatic.com',
      'oaiusercontent.com',
      'anthropic.com',
      'claude.ai',
      'gemini.google.com',
      'bard.google.com',
      'perplexity.ai',
      'midjourney.com',
      'poe.com',
      'x.ai',
      'groq.com',
      'mistral.ai',
    ],
  ),
  AppGroup(
    id: 'social',
    label: '社交',
    description: 'X / Telegram / Instagram 等',
    domains: [
      'twitter.com',
      'x.com',
      'twimg.com',
      't.co',
      'telegram.org',
      't.me',
      'telegram.me',
      'tdesktop.com',
      'facebook.com',
      'fbcdn.net',
      'instagram.com',
      'cdninstagram.com',
      'whatsapp.com',
      'whatsapp.net',
      'discord.com',
      'discordapp.com',
      'discord.gg',
      'reddit.com',
      'redd.it',
      'redditmedia.com',
    ],
  ),
  AppGroup(
    id: 'google',
    label: 'Google',
    description: '搜索 / 邮箱 / 云盘',
    domains: [
      'google.com',
      'googleapis.com',
      'gstatic.com',
      'googleusercontent.com',
      'gmail.com',
      'ggpht.com',
      'google.co.jp',
      'google.co.uk',
      'withgoogle.com',
    ],
  ),
  AppGroup(
    id: 'dev',
    label: '开发工具',
    description: '代码托管 / 包管理 / 容器镜像',
    domains: [
      'github.com',
      'githubusercontent.com',
      'githubassets.com',
      'ghcr.io',
      'gitlab.com',
      'bitbucket.org',
      'docker.com',
      'docker.io',
      'npmjs.org',
      'npmjs.com',
      'pypi.org',
      'pythonhosted.org',
      'rubygems.org',
      'crates.io',
      'golang.org',
      'go.dev',
      'rust-lang.org',
      'maven.org',
      'gradle.org',
      'stackoverflow.com',
      'stackexchange.com',
    ],
  ),
  AppGroup(
    id: 'apple',
    label: 'Apple 服务',
    description: 'iCloud / App Store 海外区',
    domains: [
      'apple.com',
      'icloud.com',
      'icloud-content.com',
      'mzstatic.com',
      'apple-dns.net',
      'cdn-apple.com',
    ],
  ),
  AppGroup(
    id: 'microsoft',
    label: 'Microsoft',
    description: 'OneDrive / Office / 更新',
    domains: [
      'microsoft.com',
      'live.com',
      'office.com',
      'office365.com',
      'onedrive.com',
      'sharepoint.com',
      'windowsupdate.com',
      'msftconnecttest.com',
      'azureedge.net',
    ],
  ),
  AppGroup(
    id: 'game',
    label: '游戏平台',
    description: 'Steam / Epic / PSN',
    domains: [
      'steampowered.com',
      'steamstatic.com',
      'steamcommunity.com',
      'epicgames.com',
      'epicgames.dev',
      'playstation.com',
      'playstation.net',
      'xbox.com',
      'xboxlive.com',
      'nintendo.com',
      'nintendo.net',
      'riotgames.com',
      'leagueoflegends.com',
    ],
  ),
];

/// 按 id 取应用分组；找不到返回 null。
AppGroup? appGroupById(String id) {
  for (final group in appCatalog) {
    if (group.id == id) return group;
  }
  return null;
}
