// Reads a `flutter test --file-reporter json:<file>` log and prints the test
// files that had a failing or erroring test (one repo-relative path per line).
// Usage: dart run tool/failed_tests.dart build/test_run.json
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: dart run tool/failed_tests.dart <json-log>');
    exit(64);
  }
  final root = Directory.current.uri.toFilePath().replaceAll(r'\', '/');
  final suites = <int, String>{};
  final testSuite = <int, int>{};
  final names = <int, String>{};
  final failed = <String>{};

  for (final line in File(args.single).readAsLinesSync()) {
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      continue;
    }
    if (event is! Map<String, dynamic>) continue;
    switch (event['type']) {
      case 'suite':
        final suite = event['suite'] as Map<String, dynamic>;
        suites[suite['id'] as int] = suite['path'] as String;
      case 'testStart':
        final test = event['test'] as Map<String, dynamic>;
        testSuite[test['id'] as int] = test['suiteID'] as int;
        names[test['id'] as int] = test['name'] as String;
      case 'testDone':
        if (event['result'] == 'success' || event['skipped'] == true) continue;
        final path = suites[testSuite[event['testID']]];
        if (path == null) continue;
        final rel = _relative(path, root);
        if (!rel.startsWith('build/bundles/')) {
          failed.add(rel);
          continue;
        }
        // Bundled test: its name starts with the source file (the group).
        final name = names[event['testID']] ?? '';
        final match = RegExp(r'^(test/\S+_test\.dart) ').firstMatch(name);
        // A bundle that fails to load cannot be attributed: run all of test/.
        failed.add(match?.group(1) ?? 'test');
    }
  }
  final sorted = failed.toList()..sort();
  sorted.forEach(stdout.writeln);
}

String _relative(String path, String root) {
  final p = path.replaceAll(r'\', '/');
  return p.startsWith(root) ? p.substring(root.length) : p;
}
