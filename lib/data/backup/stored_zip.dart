import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

/// A small ZIP container that only stores files, never compresses them.
///
/// JPEG photos do not get smaller when compressed, and a container without
/// compression cannot hide a decompression bomb. The result is an ordinary
/// ZIP file, so a person can open a backup on any computer.
///
/// Files are written and read in chunks, so the size of a library is not
/// limited by the memory of the phone. ZIP64 records are added only when a
/// library is larger than 4 GB or has more than 65,534 files.

const _localSignature = 0x04034b50;
const _centralSignature = 0x02014b50;
const _endSignature = 0x06054b50;
const _zip64EndSignature = 0x06064b50;
const _zip64LocatorSignature = 0x07064b50;

const _max16 = 0xFFFF;
const _max32 = 0xFFFFFFFF;
const _utf8Names = 0x0800;
const _chunkBytes = 256 * 1024;

/// 1 Jan 1980, the earliest date a ZIP entry can have. Entry dates carry no
/// information that the library does not hold already.
const _dosDate = 0x0021;

final Uint32List _crcTable = () {
  final table = Uint32List(256);
  for (var n = 0; n < 256; n++) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
    }
    table[n] = c;
  }
  return table;
}();

/// Continues the CRC-32 [crc] over [bytes]. Start with 0.
int crc32(List<int> bytes, [int crc = 0]) {
  var c = crc ^ _max32;
  for (var i = 0; i < bytes.length; i++) {
    c = _crcTable[(c ^ bytes[i]) & 0xFF] ^ (c >>> 8);
  }
  return c ^ _max32;
}

class _WrittenEntry {
  _WrittenEntry(this.name, this.crc, this.size, this.offset);
  final Uint8List name;
  final int crc;
  final int size;
  final int offset;
}

class StoredZipWriter {
  StoredZipWriter._(this._file, this._limit16, this._limit32);

  static Future<StoredZipWriter> create(
    File file, {
    @visibleForTesting int limit16 = _max16,
    @visibleForTesting int limit32 = _max32,
  }) async => StoredZipWriter._(
    await file.open(mode: FileMode.write),
    limit16,
    limit32,
  );

  final RandomAccessFile _file;
  final int _limit16;
  final int _limit32;
  final _entries = <_WrittenEntry>[];
  int _offset = 0;

  Future<void> addBytes(String name, List<int> bytes) async {
    await _writeLocalHeader(name, crc32(bytes), bytes.length);
    await _write(bytes);
  }

  Future<void> addFile(String name, File source) async {
    final input = await source.open();
    try {
      final size = await input.length();
      var crc = 0;
      await _readChunks(input, size, (chunk) async {
        crc = crc32(chunk, crc);
      });
      await input.setPosition(0);
      await _writeLocalHeader(name, crc, size);
      await _readChunks(input, size, _write);
    } finally {
      await input.close();
    }
  }

  /// Writes the directory and closes the file. The archive is not readable
  /// before this completes.
  Future<void> finish() async {
    final start = _offset;
    for (final entry in _entries) {
      await _write(_centralHeader(entry));
    }
    final size = _offset - start;
    final count = _entries.length;
    if (count >= _limit16 || start >= _limit32 || size >= _limit32) {
      final zip64Start = _offset;
      await _write(
        (_Bytes()
              ..u32(_zip64EndSignature)
              ..u64(44)
              ..u16(45)
              ..u16(45)
              ..u32(0)
              ..u32(0)
              ..u64(count)
              ..u64(count)
              ..u64(size)
              ..u64(start)
              ..u32(_zip64LocatorSignature)
              ..u32(0)
              ..u64(zip64Start)
              ..u32(1))
            .take(),
      );
    }
    await _write(
      (_Bytes()
            ..u32(_endSignature)
            ..u16(0)
            ..u16(0)
            ..u16(count >= _limit16 ? _max16 : count)
            ..u16(count >= _limit16 ? _max16 : count)
            ..u32(size >= _limit32 ? _max32 : size)
            ..u32(start >= _limit32 ? _max32 : start)
            ..u16(0))
          .take(),
    );
    await _file.flush();
    await _file.close();
  }

  /// Closes the file without a directory, after an error.
  Future<void> abort() async {
    try {
      await _file.close();
    } on FileSystemException {
      // Already closed, or the disk is full; the caller deletes the file.
    }
  }

  Future<void> _writeLocalHeader(String name, int crc, int size) async {
    if (size >= _max32) {
      throw ArgumentError.value(size, 'size', 'Entry is too large');
    }
    final encoded = utf8.encode(name);
    _entries.add(_WrittenEntry(encoded, crc, size, _offset));
    await _write(
      (_Bytes()
            ..u32(_localSignature)
            ..u16(20)
            ..u16(_utf8Names)
            ..u16(0)
            ..u16(0)
            ..u16(_dosDate)
            ..u32(crc)
            ..u32(size)
            ..u32(size)
            ..u16(encoded.length)
            ..u16(0)
            ..raw(encoded))
          .take(),
    );
  }

  Uint8List _centralHeader(_WrittenEntry entry) {
    final far = entry.offset >= _limit32;
    final bytes = _Bytes()
      ..u32(_centralSignature)
      ..u16(far ? 45 : 20)
      ..u16(far ? 45 : 20)
      ..u16(_utf8Names)
      ..u16(0)
      ..u16(0)
      ..u16(_dosDate)
      ..u32(entry.crc)
      ..u32(entry.size)
      ..u32(entry.size)
      ..u16(entry.name.length)
      ..u16(far ? 12 : 0)
      ..u16(0)
      ..u16(0)
      ..u16(0)
      ..u32(0)
      ..u32(far ? _max32 : entry.offset)
      ..raw(entry.name);
    if (far) {
      bytes
        ..u16(1)
        ..u16(8)
        ..u64(entry.offset);
    }
    return bytes.take();
  }

  Future<void> _write(List<int> bytes) async {
    await _file.writeFrom(bytes);
    _offset += bytes.length;
  }
}

class StoredZipEntry {
  const StoredZipEntry._(this.name, this.size, this._crc, this._dataOffset);
  final String name;
  final int size;
  final int _crc;
  final int _dataOffset;
}

/// Reads archives made by [StoredZipWriter].
///
/// The file can come from anywhere, so every record is checked before use:
/// entries must be stored and unencrypted, have different names, lie inside
/// the file, and not overlap. The extracted size can thus never be more than
/// the size of the archive. Every fault throws a [FormatException].
class StoredZipReader {
  StoredZipReader._(this._file, this.entries);

  final RandomAccessFile _file;
  final Map<String, StoredZipEntry> entries;

  static Future<StoredZipReader> open(File file) async {
    final input = await file.open();
    try {
      return StoredZipReader._(input, await _readDirectory(input));
    } on RangeError {
      await input.close();
      throw const FormatException('Archive directory is cut short');
    } on Object {
      await input.close();
      rethrow;
    }
  }

  Future<void> close() => _file.close();

  Future<Uint8List> readBytes(StoredZipEntry entry, {int? maxBytes}) async {
    if (maxBytes != null && entry.size > maxBytes) {
      throw FormatException('${entry.name} is too large');
    }
    final bytes = await _readAt(_file, entry._dataOffset, entry.size);
    if (crc32(bytes) != entry._crc) {
      throw FormatException('${entry.name} is damaged');
    }
    return bytes;
  }

  /// Reads all of [entry] and compares it with its checksum.
  Future<void> verify(StoredZipEntry entry) => _read(entry, (_) async {});

  /// Copies [entry] to [destination] and checks it. A damaged copy is
  /// reported, not removed: the caller owns the folder it asked for.
  Future<void> extract(StoredZipEntry entry, File destination) async {
    final output = await destination.open(mode: FileMode.write);
    try {
      await _read(entry, output.writeFrom);
      await output.flush();
    } finally {
      await output.close();
    }
  }

  Future<void> _read(
    StoredZipEntry entry,
    Future<void> Function(Uint8List chunk) use,
  ) async {
    await _file.setPosition(entry._dataOffset);
    var crc = 0;
    await _readChunks(_file, entry.size, (chunk) async {
      crc = crc32(chunk, crc);
      await use(chunk);
    });
    if (crc != entry._crc) {
      throw FormatException('${entry.name} is damaged');
    }
  }

  static Future<Map<String, StoredZipEntry>> _readDirectory(
    RandomAccessFile file,
  ) async {
    final length = await file.length();
    // Warang never writes an archive comment, so the end record is the last
    // 22 bytes. Anything else is not a Warang backup, or was cut short.
    if (length < 22) throw const FormatException('Not a ZIP archive');
    final end = ByteData.sublistView(await _readAt(file, length - 22, 22));
    if (_u32(end, 0) != _endSignature || _u16(end, 20) != 0) {
      throw const FormatException('Archive has no end record');
    }
    var count = _u16(end, 10);
    var size = _u32(end, 12);
    var start = _u32(end, 16);
    var directoryEnd = length - 22;
    if (count == _max16 || size == _max32 || start == _max32) {
      const recordBytes = 56 + 20;
      if (directoryEnd < recordBytes) {
        throw const FormatException('Archive has no ZIP64 record');
      }
      directoryEnd -= recordBytes;
      final zip64 = ByteData.sublistView(
        await _readAt(file, directoryEnd, recordBytes),
      );
      if (_u32(zip64, 0) != _zip64EndSignature ||
          _u32(zip64, 56) != _zip64LocatorSignature) {
        throw const FormatException('Archive has no ZIP64 record');
      }
      count = _u64(zip64, 32);
      size = _u64(zip64, 40);
      start = _u64(zip64, 48);
    }
    // A directory record is at least 46 bytes, which bounds the memory the
    // directory can ask for before it is read.
    if (start < 0 ||
        size < 0 ||
        start + size != directoryEnd ||
        count < 0 ||
        count > size ~/ 46 ||
        size > 256 * 1024 * 1024) {
      throw const FormatException('Archive directory is damaged');
    }

    final bytes = await _readAt(file, start, size);
    final data = ByteData.sublistView(bytes);
    final records = <({String name, int crc, int size, int offset})>[];
    var at = 0;
    for (var index = 0; index < count; index++) {
      if (_u32(data, at) != _centralSignature) {
        throw const FormatException('Archive directory is damaged');
      }
      final flags = _u16(data, at + 8);
      final method = _u16(data, at + 10);
      final stored = _u32(data, at + 20);
      final original = _u32(data, at + 24);
      final nameLength = _u16(data, at + 28);
      final extraLength = _u16(data, at + 30);
      final commentLength = _u16(data, at + 32);
      var offset = _u32(data, at + 42);
      if (method != 0 || (flags & ~_utf8Names) != 0 || stored != original) {
        throw const FormatException('Archive entry is not stored plainly');
      }
      final extraAt = at + 46 + nameLength;
      if (offset == _max32) {
        if (extraLength < 12 ||
            _u16(data, extraAt) != 1 ||
            _u16(data, extraAt + 2) != 8) {
          throw const FormatException('Archive entry has no offset');
        }
        offset = _u64(data, extraAt + 4);
      }
      records.add((
        name: utf8.decode(Uint8List.sublistView(bytes, at + 46, extraAt)),
        crc: _u32(data, at + 16),
        size: stored,
        offset: offset,
      ));
      at = extraAt + extraLength + commentLength;
    }
    if (at != size) {
      throw const FormatException('Archive directory is damaged');
    }

    records.sort((a, b) => a.offset.compareTo(b.offset));
    final entries = <String, StoredZipEntry>{};
    var free = 0;
    for (final record in records) {
      if (record.offset < free || record.offset + 30 > start) {
        throw const FormatException('Archive entries overlap');
      }
      final local = ByteData.sublistView(
        await _readAt(file, record.offset, 30),
      );
      if (_u32(local, 0) != _localSignature) {
        throw const FormatException('Archive entry has no header');
      }
      final dataAt = record.offset + 30 + _u16(local, 26) + _u16(local, 28);
      free = dataAt + record.size;
      if (free > start) {
        throw const FormatException('Archive entry is cut short');
      }
      if (entries.containsKey(record.name)) {
        throw const FormatException('Archive has the same entry twice');
      }
      entries[record.name] = StoredZipEntry._(
        record.name,
        record.size,
        record.crc,
        dataAt,
      );
    }
    return entries;
  }
}

Future<Uint8List> _readAt(RandomAccessFile file, int offset, int size) async {
  await file.setPosition(offset);
  final bytes = await file.read(size);
  if (bytes.length != size) {
    throw const FormatException('Archive is cut short');
  }
  return bytes;
}

Future<void> _readChunks(
  RandomAccessFile file,
  int size,
  Future<void> Function(Uint8List chunk) use,
) async {
  var left = size;
  while (left > 0) {
    final chunk = await file.read(math.min(left, _chunkBytes));
    if (chunk.isEmpty) throw const FormatException('File is cut short');
    left -= chunk.length;
    await use(chunk);
  }
}

int _u16(ByteData data, int at) => data.getUint16(at, Endian.little);
int _u32(ByteData data, int at) => data.getUint32(at, Endian.little);
int _u64(ByteData data, int at) => data.getInt64(at, Endian.little);

class _Bytes {
  final _builder = BytesBuilder();

  void u16(int value) => _int(value, 2);
  void u32(int value) => _int(value, 4);
  void u64(int value) => _int(value, 8);
  void raw(List<int> bytes) => _builder.add(bytes);
  Uint8List take() => _builder.takeBytes();

  void _int(int value, int size) {
    for (var i = 0; i < size; i++) {
      _builder.addByte((value >>> (8 * i)) & 0xFF);
    }
  }
}
