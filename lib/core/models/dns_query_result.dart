/// Clash API `/dns/query` 返回结果的领域模型。
///
/// sing-box 的行为见 experimental/clashapi/dns.go：成功时返回
/// Status/Question/Server 及 Answer/Authority/Additional；失败时返回
/// {error: "..."} 并使用非 200 状态码。
class DnsQueryAnswer {
  const DnsQueryAnswer({
    required this.name,
    required this.type,
    required this.ttl,
    required this.data,
  });

  final String name;
  final String type;
  final int ttl;
  final String data;

  factory DnsQueryAnswer.fromJson(Map<String, dynamic> json) {
    return DnsQueryAnswer(
      name: '${json['name'] ?? ''}',
      type: dnsTypeLabel(json['type']),
      ttl: (json['TTL'] as num?)?.toInt() ??
          (json['ttl'] as num?)?.toInt() ??
          0,
      data: '${json['data'] ?? json['Data'] ?? ''}',
    );
  }
}

class DnsQueryResult {
  const DnsQueryResult({
    required this.status,
    required this.questionName,
    required this.questionType,
    required this.server,
    required this.answers,
    required this.authority,
    required this.additional,
  });

  final String status;
  final String questionName;
  final String questionType;
  final String server;
  final List<DnsQueryAnswer> answers;
  final List<DnsQueryAnswer> authority;
  final List<DnsQueryAnswer> additional;

  bool get hasAnswers => answers.isNotEmpty;

  factory DnsQueryResult.fromJson(Map<String, dynamic> json) {
    final questions =
        (json['Question'] as List?)?.whereType<Map>().toList() ?? const [];
    final q0 = questions.isNotEmpty ? questions.first : const <String, dynamic>{};

    List<DnsQueryAnswer> parseList(Object? raw) {
      final list = (raw as List?)?.whereType<Map>() ?? const [];
      return list
          .map((e) => DnsQueryAnswer.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    return DnsQueryResult(
      status: dnsStatusLabel(json['Status']),
      questionName: '${q0['name'] ?? ''}',
      questionType: dnsTypeLabel(q0['type']),
      server: '${json['Server'] ?? ''}',
      answers: parseList(json['Answer']),
      authority: parseList(json['Authority']),
      additional: parseList(json['Additional']),
    );
  }
}

/// 将 DNS 记录类型（字符串或数字码）统一成大写字母写法。
String dnsTypeLabel(Object? value) {
  if (value == null) return '';
  if (value is String) return value.toUpperCase();
  if (value is num) {
    const map = <int, String>{
      1: 'A',
      2: 'NS',
      5: 'CNAME',
      6: 'SOA',
      12: 'PTR',
      15: 'MX',
      16: 'TXT',
      28: 'AAAA',
      33: 'SRV',
      35: 'NAPTR',
      43: 'DS',
      46: 'RRSIG',
      48: 'DNSKEY',
      52: 'TLSA',
      64: 'SVCB',
      65: 'HTTPS',
      257: 'CAA',
    };
    return map[value.toInt()] ?? value.toString();
  }
  return '$value';
}

/// 将 DNS 响应码（数字或字符串）统一成可读状态。
String dnsStatusLabel(Object? value) {
  if (value is num) {
    const map = <int, String>{
      0: 'NOERROR',
      1: 'FORMERR',
      2: 'SERVFAIL',
      3: 'NXDOMAIN',
      4: 'NOTIMP',
      5: 'REFUSED',
    };
    return map[value.toInt()] ?? value.toString();
  }
  return value?.toString() ?? '';
}
