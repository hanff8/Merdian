/// 内核日志文本清洗。
///
/// 单一只负责把“看起来像乱码”的内容去掉，不改变语义：
/// - 去掉 ANSI 颜色/光标控制序列（sing-box 某些输出链路会带上 \x1b[...m）；
/// - 去掉其它不可打印控制字符（保留常规空白与换行）；
/// - 归一化 CRLF/CR 为 LF。
///
/// 纯 Dart，可在领域层与测试中直接使用。
final RegExp _ansiOsc = RegExp(r'\x1B\][^\x07\x1B]*(?:\x07|\x1B\\)');
final RegExp _ansiCsi = RegExp(r'\x1B\[[0-9;?]*[ -/]*[@-~]');
final RegExp _ansiOther = RegExp(r'\x1B[@-_]');
final RegExp _control = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');

String sanitizeLogText(String input) {
  if (input.isEmpty) return input;
  var s = input
      .replaceAll(_ansiOsc, '')
      .replaceAll(_ansiCsi, '')
      .replaceAll(_ansiOther, '');
  s = s.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  s = s.replaceAll(_control, '');
  return s;
}
