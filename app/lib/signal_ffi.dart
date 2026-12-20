import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

typedef _VersionNative = ffi.Pointer<ffi.Uint8> Function();
typedef _VersionDart = ffi.Pointer<ffi.Uint8> Function();

typedef _RoundtripNative = ffi.Pointer<ffi.Uint8> Function(ffi.Pointer<ffi.Uint8>);
typedef _RoundtripDart = ffi.Pointer<ffi.Uint8> Function(ffi.Pointer<ffi.Uint8>);

typedef _StoreNewNative = ffi.Uint64 Function(ffi.Pointer<ffi.Uint8>, ffi.Uint32);
typedef _StoreNewDart = int Function(ffi.Pointer<ffi.Uint8>, int);

typedef _StoreFreeNative = ffi.Void Function(ffi.Uint64);
typedef _StoreFreeDart = void Function(int);

typedef _GenBundleNative = ffi.Pointer<ffi.Uint8> Function(ffi.Uint64);
typedef _GenBundleDart = ffi.Pointer<ffi.Uint8> Function(int);

typedef _ProcBundleNative = ffi.Pointer<ffi.Uint8> Function(
  ffi.Uint64,
  ffi.Pointer<ffi.Uint8>,
  ffi.Uint32,
  ffi.Pointer<ffi.Uint8>,
);
typedef _ProcBundleDart = ffi.Pointer<ffi.Uint8> Function(
  int,
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Uint8>,
);

typedef _EncryptNative = ffi.Pointer<ffi.Uint8> Function(
  ffi.Uint64,
  ffi.Pointer<ffi.Uint8>,
  ffi.Uint32,
  ffi.Pointer<ffi.Uint8>,
);
typedef _EncryptDart = ffi.Pointer<ffi.Uint8> Function(
  int,
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Uint8>,
);

typedef _DecryptNative = ffi.Pointer<ffi.Uint8> Function(
  ffi.Uint64,
  ffi.Pointer<ffi.Uint8>,
  ffi.Uint32,
  ffi.Pointer<ffi.Uint8>,
  ffi.Pointer<ffi.Uint8>,
);
typedef _DecryptDart = ffi.Pointer<ffi.Uint8> Function(
  int,
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Uint8>,
  ffi.Pointer<ffi.Uint8>,
);

typedef _SafetyNumNative = ffi.Pointer<ffi.Uint8> Function(
  ffi.Uint64,
  ffi.Pointer<ffi.Uint8>,
  ffi.Pointer<ffi.Uint8>,
);
typedef _SafetyNumDart = ffi.Pointer<ffi.Uint8> Function(
  int,
  ffi.Pointer<ffi.Uint8>,
  ffi.Pointer<ffi.Uint8>,
);

typedef _FreeStringNative = ffi.Void Function(ffi.Pointer<ffi.Uint8>);
typedef _FreeStringDart = void Function(ffi.Pointer<ffi.Uint8>);

/// Full stateful FFI bridge to Rust `aegis_signal_ffi` 1.0.0
/// (`libsignal-protocol v0.99.4` PQXDH/X3DH + Double Ratchet + Safety Numbers).
class SignalFfiBridge {
  final ffi.DynamicLibrary _lib;

  late final _VersionDart _version = _lib
      .lookupFunction<_VersionNative, _VersionDart>('aegis_signal_version');
  late final _RoundtripDart _roundtrip = _lib
      .lookupFunction<_RoundtripNative, _RoundtripDart>(
        'aegis_signal_poc_roundtrip',
      );
  late final _StoreNewDart _storeNew = _lib
      .lookupFunction<_StoreNewNative, _StoreNewDart>('aegis_signal_store_new');
  late final _StoreFreeDart _storeFree = _lib
      .lookupFunction<_StoreFreeNative, _StoreFreeDart>(
        'aegis_signal_store_free',
      );
  late final _GenBundleDart _genBundle = _lib
      .lookupFunction<_GenBundleNative, _GenBundleDart>(
        'aegis_signal_generate_bundle',
      );
  late final _ProcBundleDart _procBundle = _lib
      .lookupFunction<_ProcBundleNative, _ProcBundleDart>(
        'aegis_signal_process_bundle',
      );
  late final _EncryptDart _encrypt = _lib
      .lookupFunction<_EncryptNative, _EncryptDart>('aegis_signal_encrypt');
  late final _DecryptDart _decrypt = _lib
      .lookupFunction<_DecryptNative, _DecryptDart>('aegis_signal_decrypt');
  late final _SafetyNumDart _safetyNum = _lib
      .lookupFunction<_SafetyNumNative, _SafetyNumDart>(
        'aegis_signal_safety_number',
      );
  late final _FreeStringDart _freeString = _lib
      .lookupFunction<_FreeStringNative, _FreeStringDart>(
        'aegis_signal_free_string',
      );

  SignalFfiBridge._(this._lib);

  factory SignalFfiBridge.open(String libraryPath) =>
      SignalFfiBridge._(ffi.DynamicLibrary.open(libraryPath));

  static String defaultLibraryName() {
    if (Platform.isLinux || Platform.isAndroid) return 'libaegis_signal_ffi.so';
    if (Platform.isMacOS || Platform.isIOS) return 'libaegis_signal_ffi.dylib';
    if (Platform.isWindows) return 'aegis_signal_ffi.dll';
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
    final input = _allocCString(utf8.encode(plaintext));
    try {
      return _takeJson(_roundtrip(input));
    } finally {
      _libcFree(input);
    }
  }

  SignalSessionStore createStore(String localAddress, {int deviceId = 1}) {
    final addrPtr = _allocCString(utf8.encode(localAddress));
    try {
      final handle = _storeNew(addrPtr, deviceId);
      if (handle == 0) {
        throw StateError('Failed to create native libsignal store');
      }
      return SignalSessionStore._(this, handle);
    } finally {
      _libcFree(addrPtr);
    }
  }

  Map<String, dynamic> _takeJson(ffi.Pointer<ffi.Uint8> outPtr) {
    try {
      return jsonDecode(_readCString(outPtr)) as Map<String, dynamic>;
    } finally {
      _freeString(outPtr);
    }
  }

  static String _readCString(ffi.Pointer<ffi.Uint8> ptr) {
    if (ptr.address == 0) return '';
    int length = 0;
    while (ptr[length] != 0) {
      length++;
    }
    return utf8.decode(Uint8List.fromList(ptr.asTypedList(length)));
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
    if (ptr.address == 0) throw StateError('Native malloc failed');
    final list = ptr.asTypedList(utf8Bytes.length + 1);
    list.setRange(0, utf8Bytes.length, utf8Bytes);
    list[utf8Bytes.length] = 0;
    return ptr;
  }
}

class SignalSessionStore {
  final SignalFfiBridge _bridge;
  int _handle;

  SignalSessionStore._(this._bridge, this._handle);

  void _ensureOpen() {
    if (_handle == 0) throw StateError('SignalSessionStore already disposed');
  }

  Map<String, dynamic> generatePreKeyBundle() {
    _ensureOpen();
    final res = _bridge._takeJson(_bridge._genBundle(_handle));
    if (res['ok'] != true) throw StateError('generateBundle failed: ${res['error']}');
    return Map<String, dynamic>.from(res['bundle'] as Map);
  }

  void processPreKeyBundle(
    String remoteAddress,
    Map<String, dynamic> bundle, {
    int remoteDeviceId = 1,
  }) {
    _ensureOpen();
    final addrPtr = SignalFfiBridge._allocCString(utf8.encode(remoteAddress));
    final jsonPtr = SignalFfiBridge._allocCString(utf8.encode(jsonEncode(bundle)));
    try {
      final res = _bridge._takeJson(
        _bridge._procBundle(_handle, addrPtr, remoteDeviceId, jsonPtr),
      );
      if (res['ok'] != true) {
        throw StateError('processPreKeyBundle failed: ${res['error']}');
      }
    } finally {
      SignalFfiBridge._libcFree(addrPtr);
      SignalFfiBridge._libcFree(jsonPtr);
    }
  }

  Map<String, dynamic> encrypt(
    String remoteAddress,
    String plaintext, {
    int remoteDeviceId = 1,
  }) {
    _ensureOpen();
    final addrPtr = SignalFfiBridge._allocCString(utf8.encode(remoteAddress));
    final textPtr = SignalFfiBridge._allocCString(utf8.encode(plaintext));
    try {
      final res = _bridge._takeJson(
        _bridge._encrypt(_handle, addrPtr, remoteDeviceId, textPtr),
      );
      if (res['ok'] != true) throw StateError('encrypt failed: ${res['error']}');
      return res;
    } finally {
      SignalFfiBridge._libcFree(addrPtr);
      SignalFfiBridge._libcFree(textPtr);
    }
  }

  String decrypt(
    String remoteAddress,
    String messageType,
    String ciphertextB64, {
    int remoteDeviceId = 1,
  }) {
    _ensureOpen();
    final addrPtr = SignalFfiBridge._allocCString(utf8.encode(remoteAddress));
    final typePtr = SignalFfiBridge._allocCString(utf8.encode(messageType));
    final ctPtr = SignalFfiBridge._allocCString(utf8.encode(ciphertextB64));
    try {
      final res = _bridge._takeJson(
        _bridge._decrypt(_handle, addrPtr, remoteDeviceId, typePtr, ctPtr),
      );
      if (res['ok'] != true) throw StateError('decrypt failed: ${res['error']}');
      return res['plaintext'] as String;
    } finally {
      SignalFfiBridge._libcFree(addrPtr);
      SignalFfiBridge._libcFree(typePtr);
      SignalFfiBridge._libcFree(ctPtr);
    }
  }

  String safetyNumber(String remoteAddress, String remoteIdentityKeyB64) {
    _ensureOpen();
    final addrPtr = SignalFfiBridge._allocCString(utf8.encode(remoteAddress));
    final idPtr = SignalFfiBridge._allocCString(utf8.encode(remoteIdentityKeyB64));
    try {
      final res = _bridge._takeJson(
        _bridge._safetyNum(_handle, addrPtr, idPtr),
      );
      if (res['ok'] != true) {
        throw StateError('safetyNumber failed: ${res['error']}');
      }
      return res['safety_number'] as String;
    } finally {
      SignalFfiBridge._libcFree(addrPtr);
      SignalFfiBridge._libcFree(idPtr);
    }
  }

  void dispose() {
    if (_handle != 0) {
      _bridge._storeFree(_handle);
      _handle = 0;
    }
  }
}
