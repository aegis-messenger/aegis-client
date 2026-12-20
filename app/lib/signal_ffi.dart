import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

typedef _VersionNative = ffi.Pointer<ffi.Uint8> Function();
typedef _VersionDart = ffi.Pointer<ffi.Uint8> Function();

typedef _RoundtripNative = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8>,
);
typedef _RoundtripDart = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8>,
);

typedef _FreeStringNative = ffi.Void Function(ffi.Pointer<ffi.Uint8>);
typedef _FreeStringDart = void Function(ffi.Pointer<ffi.Uint8>);

/// Minimal FFI bridge to the Rust `aegis_signal_ffi` shared library
/// (libsignal-protocol PQXDH/X3DH + Double Ratchet PoC).
class SignalFfiBridge {
  final ffi.DynamicLibrary _lib;
  late final _VersionDart _version = _lib
      .lookupFunction<_VersionNative, _VersionDart>('aegis_signal_version');
  late final _RoundtripDart _roundtrip = _lib
      .lookupFunction<_RoundtripNative, _RoundtripDart>(
        'aegis_signal_poc_roundtrip',
      );
  late final _FreeStringDart _freeString = _lib
      .lookupFunction<_FreeStringNative, _FreeStringDart>(
        'aegis_signal_free_string',
      );

  SignalFfiBridge._(this._lib);

  factory SignalFfiBridge.open(String libraryPath) =>
      SignalFfiBridge._(ffi.DynamicLibrary.open(libraryPath));

  /// Resolves the default shared library name for the current platform.
  static String defaultLibraryName() {
    if (Platform.isLinux || Platform.isAndroid) {
      return 'libaegis_signal_ffi.so';
    }
    if (Platform.isMacOS || Platform.isIOS) {
      return 'libaegis_signal_ffi.dylib';
    }
    if (Platform.isWindows) {
      return 'aegis_signal_ffi.dll';
    }
    throw UnsupportedError('Unsupported platform for SignalFfiBridge');
  }

  String version() {
    final ptr = _version();
    try {
      return _readCString(ptr);
    } finally {
      _freeString(ptr);
    }
  }

  Map<String, dynamic> pocRoundtrip(String plaintext) {
    final bytes = utf8.encode(plaintext);
    final input = _allocCString(bytes);
    try {
      final outPtr = _roundtrip(input);
      try {
        return jsonDecode(_readCString(outPtr)) as Map<String, dynamic>;
      } finally {
        _freeString(outPtr);
      }
    } finally {
      _libcFree(input);
    }
  }

  static String _readCString(ffi.Pointer<ffi.Uint8> ptr) {
    if (ptr.address == 0) return '';
    int length = 0;
    while (ptr[length] != 0) {
      length++;
    }
    final view = ptr.asTypedList(length);
    return utf8.decode(Uint8List.fromList(view));
  }

  static final _libc = Platform.isWindows
      ? ffi.DynamicLibrary.open('msvcrt.dll')
      : ffi.DynamicLibrary.process();

  static final ffi.Pointer<ffi.Uint8> Function(int) _libcMalloc = _libc
      .lookupFunction<
        ffi.Pointer<ffi.Uint8> Function(ffi.Size),
        ffi.Pointer<ffi.Uint8> Function(int)
      >('malloc');

  static final void Function(ffi.Pointer<ffi.Uint8>) _libcFree = _libc
      .lookupFunction<
        ffi.Void Function(ffi.Pointer<ffi.Uint8>),
        void Function(ffi.Pointer<ffi.Uint8>)
      >('free');

  static ffi.Pointer<ffi.Uint8> _allocCString(List<int> utf8Bytes) {
    final ptr = _libcMalloc(utf8Bytes.length + 1);
    if (ptr.address == 0) {
      throw StateError('Native malloc failed');
    }
    final list = ptr.asTypedList(utf8Bytes.length + 1);
    list.setRange(0, utf8Bytes.length, utf8Bytes);
    list[utf8Bytes.length] = 0;
    return ptr;
  }
}
