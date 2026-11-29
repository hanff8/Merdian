import 'package:flutter_test/flutter_test.dart';
import 'package:merdian/core/clash_api/clash_api_client.dart';

void main() {
  group('encodeProxyName', () {
    test('percent-encodes emoji, spaces, parens and CJK', () {
      const tag = '❇️白羊座-A(通用)';
      final encoded = ClashApiClient.encodeProxyName(tag);
      // No raw space / CJK / emoji bytes survive unescaped in the path segment.
      // (Parentheses are legal path-segment chars and may remain unescaped;
      // that is valid for the Clash /proxies/{name} URL.)
      expect(encoded.contains(' '), isFalse);
      expect(encoded.contains('白'), isFalse);
      expect(encoded.contains('%'), isTrue);
      // Decoding round-trips back to the original tag.
      expect(Uri.decodeComponent(encoded), tag);
    });

    test('produces distinct encodings for names with slashes', () {
      expect(
        ClashApiClient.encodeProxyName('a/b'),
        isNot(equals(ClashApiClient.encodeProxyName('a_b'))),
      );
      expect(ClashApiClient.encodeProxyName('a/b').contains('/'), isFalse);
    });
  });

  group('isProbeableName', () {
    test('skips groups, specials and blanks', () {
      for (final g in [
        'proxy',
        'GLOBAL',
        'direct',
        'auto',
        'select',
        'selector',
        'urltest',
        'fallback',
        'load-balance',
        'reject',
        'block',
        '  ',
        '',
      ]) {
        expect(ClashApiClient.isProbeableName(g), isFalse, reason: g);
      }
    });

    test('accepts real node tags including emoji', () {
      expect(ClashApiClient.isProbeableName('❇️白羊座-A(通用)'), isTrue);
      expect(ClashApiClient.isProbeableName('HK-01'), isTrue);
      expect(ClashApiClient.isProbeableName('  Node X  '), isTrue);
    });
  });

  group('testDelayBatch (logic only, no network)', () {
    test('empty list returns empty map without touching network', () async {
      final client = ClashApiClient(address: '127.0.0.1:1', secret: '');
      final result = await client.testDelayBatch(
        const [],
        testUrl: 'http://x',
        concurrency: 4,
      );
      expect(result, isEmpty);
      await client.closeStreams();
    });

    test('all-group list produces no probes and returns empty map', () async {
      final client = ClashApiClient(address: '127.0.0.1:1', secret: '');
      final result = await client.testDelayBatch(
        const ['proxy', 'GLOBAL', 'auto', 'direct'],
        testUrl: 'http://x',
        concurrency: 4,
      );
      expect(result, isEmpty);
      await client.closeStreams();
    });
  });
}
