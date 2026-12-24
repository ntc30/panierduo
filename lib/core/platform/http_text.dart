export 'http_text_stub.dart'
    if (dart.library.js_interop) 'http_text_web.dart'
    if (dart.library.io) 'http_text_io.dart';
