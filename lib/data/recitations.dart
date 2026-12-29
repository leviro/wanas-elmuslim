/// Quran recitations the user downloads, one MP3 per ayah.
///
/// The CDN holds one file per surah and, for each reciter, an index of every
/// ayah's bytes in it. Any choice of ayahs is therefore fetched with one range
/// request per surah and cut into files as it arrives.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'quran_models.dart';

/// Folder on the CDN and on the phone, and the name shown. From MP3Quran.
const Map<String, String> kReciters = {
  'muhammad-minshawi': 'محمد صديق المنشاوي',
  'nasser-qatami': 'ناصر القطامي',
  'yasser-dosari': 'ياسر الدوسري',
  'maher-muaiqly': 'ماهر المعيقلي',
};

final Uri kRecitationsUrl = Uri.parse(
  'https://cdn.wanas-elmuslim.com/recitations/',
);

/// Where an ayah sits in its surah's file; both ends included.
typedef AyahBytes = ({int first, int last});

/// Surah number to its ayahs in order.
typedef ReciterIndex = Map<int, List<AyahBytes>>;

/// The download under way. [done] of [total] ayahs are on the phone.
typedef RecitationJob = ({String reciter, int done, int total});

/// Reads [url], or its bytes [first] to [last].
typedef Fetch = Stream<List<int>> Function(Uri url, {int? first, int? last});

Stream<List<int>> fetchHttp(Uri url, {int? first, int? last}) async* {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(url);
    if (first != null) {
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$first-$last');
    }
    final response = await request.close().timeout(const Duration(seconds: 30));
    // A server that ignores the range would hand over the wrong bytes.
    final expected = first == null ? HttpStatus.ok : HttpStatus.partialContent;
    if (response.statusCode != expected) {
      throw HttpException('status ${response.statusCode}', uri: url);
    }
    yield* response.timeout(const Duration(seconds: 30));
  } finally {
    client.close(force: true);
  }
}

/// Reads a reciter's index. It comes from the network, so it is checked.
ReciterIndex parseReciterIndex(String raw) {
  // The longest ayah is a few megabytes.
  const largest = 20 * 1024 * 1024;
  final json = jsonDecode(raw);
  if (json is! Map || json['surahs'] is! Map) {
    throw const FormatException('not a recitation index');
  }
  final index = <int, List<AyahBytes>>{};
  for (final MapEntry(:key, :value) in (json['surahs'] as Map).entries) {
    final surah = int.parse(key as String);
    var previous = 0;
    index[surah] = [
      for (final row in value as List)
        () {
          final first = (row as List)[0], last = row[1];
          if (first is! int ||
              last is! int ||
              first < previous ||
              last < first ||
              last - first > largest) {
            throw const FormatException('bad ayah range');
          }
          previous = first;
          return (first: first, last: last);
        }(),
    ];
  }
  return index;
}

/// Bytes [ayahs] take on the phone.
int recitationBytes(ReciterIndex index, Iterable<AyahRef> ayahs) {
  var total = 0;
  for (final ayah in ayahs) {
    final range = index[ayah.surah]![ayah.ayah - 1];
    total += range.last - range.first + 1;
  }
  return total;
}

String _three(int number) => number.toString().padLeft(3, '0');

final RegExp _fileName = RegExp(r'(\d{3})(\d{3})\.mp3$');

class _Cancelled implements Exception {
  const _Cancelled();
}

/// The downloaded recitations. One download runs at a time and goes on while
/// the app is open, whatever screen is showing.
class Recitations extends ChangeNotifier {
  Recitations({required this.directory, this.fetch = fetchHttp});

  /// The app's private folder.
  final Future<Directory> Function() directory;
  final Fetch fetch;

  final Map<String, ReciterIndex> _indexes = {};
  RecitationJob? _job;
  bool _cancelled = false;

  RecitationJob? get job => _job;

  Future<ReciterIndex> index(String reciter) async {
    final cached = _indexes[reciter];
    if (cached != null) return cached;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in fetch(
      kRecitationsUrl.resolve('index/$reciter.json'),
    )) {
      bytes.add(chunk);
    }
    return _indexes[reciter] = parseReciterIndex(
      utf8.decode(bytes.takeBytes()),
    );
  }

  Future<Directory> _folder(String reciter) async {
    assert(kReciters.containsKey(reciter));
    return Directory('${(await directory()).path}/recitations/$reciter');
  }

  File _file(Directory folder, AyahRef ayah) =>
      File('${folder.path}/${_three(ayah.surah)}${_three(ayah.ayah)}.mp3');

  Future<Set<AyahRef>> downloaded(String reciter) async {
    final folder = await _folder(reciter);
    if (!await folder.exists()) return {};
    return {
      await for (final entry in folder.list())
        if (_fileName.firstMatch(entry.path) case final match?)
          AyahRef(int.parse(match[1]!), int.parse(match[2]!)),
    };
  }

  /// The files of [ayahs], in that order.
  Future<List<File>> files(String reciter, List<AyahRef> ayahs) async {
    final folder = await _folder(reciter);
    return [for (final ayah in ayahs) _file(folder, ayah)];
  }

  Future<void> delete(String reciter, Iterable<AyahRef> ayahs) async {
    if (_job != null) return;
    for (final file in await files(reciter, ayahs.toList())) {
      if (await file.exists()) await file.delete();
    }
    notifyListeners();
  }

  void cancel() => _cancelled = true;

  /// Fetches what is missing of [ayahs]. False when it could not finish; what
  /// arrived stays, so the next try continues from there. Cancelling is not a
  /// failure.
  Future<bool> download(String reciter, List<AyahRef> ayahs) async {
    if (_job != null) return false;
    _cancelled = false;
    _job = (reciter: reciter, done: 0, total: ayahs.length);
    notifyListeners();
    try {
      final have = await downloaded(reciter);
      final missing = [
        for (final ayah in ayahs)
          if (!have.contains(ayah)) ayah,
      ]..sort((a, b) => (a.surah - b.surah) * 1000 + a.ayah - b.ayah);
      _job = (reciter: reciter, done: 0, total: missing.length);
      notifyListeners();
      if (missing.isEmpty) return true;
      final ranges = await index(reciter);
      final folder = await (await _folder(reciter)).create(recursive: true);
      // Runs of neighbouring ayahs: what is already here is not sent again.
      var start = 0;
      for (var i = 1; i <= missing.length; i++) {
        if (i < missing.length &&
            missing[i].surah == missing[start].surah &&
            missing[i].ayah == missing[i - 1].ayah + 1) {
          continue;
        }
        await _downloadRun(reciter, ranges, folder, missing.sublist(start, i));
        start = i;
      }
      return true;
    } on _Cancelled {
      return true;
    } on Object catch (error) {
      // No network, a full disk or a damaged index.
      debugPrint('Recitation download failed: $error');
      return false;
    } finally {
      _job = null;
      notifyListeners();
    }
  }

  /// One request for neighbouring ayahs of one surah. Two of them may share a
  /// frame of audio, so each chunk goes to every ayah it touches.
  Future<void> _downloadRun(
    String reciter,
    ReciterIndex ranges,
    Directory folder,
    List<AyahRef> run,
  ) async {
    if (_cancelled) throw const _Cancelled();
    final surah = run.first.surah;
    final parts = [
      for (final ayah in run)
        (ayah: ayah, bytes: ranges[surah]![ayah.ayah - 1]),
    ];
    final first = parts.first.bytes.first;
    final last = parts.map((p) => p.bytes.last).reduce(math.max);
    final open =
        <
          ({AyahBytes bytes, File target, File partial, RandomAccessFile out})
        >[];
    var at = first, next = 0;
    try {
      await for (final chunk in fetch(
        kRecitationsUrl.resolve('$reciter/${_three(surah)}.mp3'),
        first: first,
        last: last,
      )) {
        if (_cancelled) throw const _Cancelled();
        final end = at + chunk.length;
        while (next < parts.length && parts[next].bytes.first < end) {
          final target = _file(folder, parts[next].ayah);
          final partial = File('${target.path}.part');
          open.add((
            bytes: parts[next].bytes,
            target: target,
            partial: partial,
            out: await partial.open(mode: FileMode.write),
          ));
          next++;
        }
        for (final part in List.of(open)) {
          final from = math.max(part.bytes.first, at);
          final to = math.min(part.bytes.last + 1, end);
          if (to > from) await part.out.writeFrom(chunk, from - at, to - at);
          if (part.bytes.last < end) {
            await part.out.close();
            open.remove(part);
            // Only a whole file ever carries the ayah's name.
            await part.partial.rename(part.target.path);
            _job = (reciter: reciter, done: _job!.done + 1, total: _job!.total);
            notifyListeners();
          }
        }
        at = end;
      }
      if (open.isNotEmpty || next < parts.length) {
        throw const HttpException('the answer ended early');
      }
    } finally {
      for (final part in open) {
        await part.out.close();
        await part.partial.delete();
      }
    }
  }
}
