/// Opens the read-only religious content bundled with the app (ADR-0003).
///
/// Fail closed: nothing is shown unless every dataset is owner-approved and the
/// database bytes match the hash in the manifest.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

class ContentException implements Exception {
  const ContentException(this.message);

  /// Arabic, shown to the user.
  final String message;

  @override
  String toString() => 'ContentException: $message';
}

class DatasetInfo {
  const DatasetInfo({
    required this.id,
    required this.title,
    required this.reviewStatus,
    required this.attribution,
    required this.license,
    required this.url,
    required this.sha256,
  });

  final String id;
  final String title;
  final String reviewStatus;
  final String attribution;
  final String license;
  final String url;
  final String sha256;

  bool get isApproved => reviewStatus == 'approved_owner';
}

class ContentManifest {
  const ContentManifest({
    required this.dbAsset,
    required this.dbSha256,
    required this.datasets,
  });

  final String dbAsset;
  final String dbSha256;
  final List<DatasetInfo> datasets;

  factory ContentManifest.parse(String raw) {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final manifest = ContentManifest(
        dbAsset: json['db_asset'] as String,
        dbSha256: json['db_sha256'] as String,
        datasets: [
          for (final d in json['datasets'] as List)
            DatasetInfo(
              id: (d as Map)['dataset_id'] as String,
              title: d['title'] as String,
              reviewStatus: d['review_status'] as String,
              attribution: d['attribution'] as String,
              license: d['license'] as String,
              url: d['url'] as String,
              sha256: d['sha256'] as String,
            ),
        ],
      );
      if (manifest.dbSha256.length != 64 || manifest.datasets.isEmpty) {
        throw const FormatException('incomplete manifest');
      }
      return manifest;
    } on Object {
      throw const ContentException('بيان المحتوى تالف، فتم حجب العرض.');
    }
  }
}

/// Returns the content database, installing it into [directory] on first use.
///
/// The installed file name carries the hash, so an app update with new content
/// installs a fresh copy and removes the old one.
Future<Database> openContentDatabase(
  ContentManifest manifest, {
  required String directory,
  required Future<Uint8List> Function(String asset) loadAsset,
  DatabaseFactory? factory,
}) async {
  if (manifest.datasets.any((d) => !d.isApproved)) {
    throw const ContentException('تعذّر التحقق من المحتوى، فتم حجب العرض.');
  }
  final name = 'content-${manifest.dbSha256.substring(0, 16)}.db';
  final file = File('$directory/$name');

  if (!await _matches(file, manifest.dbSha256)) {
    final bytes = await loadAsset(manifest.dbAsset);
    if (sha256.convert(bytes).toString() != manifest.dbSha256) {
      throw const ContentException(
        'بصمة قاعدة المحتوى لا تطابق البيان، فتم حجب العرض.',
      );
    }
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
    await for (final entry in file.parent.list()) {
      final base = entry.uri.pathSegments.last;
      if (entry is File && base.startsWith('content') && base != name) {
        await entry.delete();
      }
    }
  }

  return (factory ?? databaseFactory).openDatabase(
    file.path,
    options: OpenDatabaseOptions(readOnly: true),
  );
}

Future<bool> _matches(File file, String expected) async =>
    await file.exists() &&
    sha256.convert(await file.readAsBytes()).toString() == expected;
