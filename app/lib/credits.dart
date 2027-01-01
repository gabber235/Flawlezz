import 'package:flutter/foundation.dart';

/// Credits for what the app uses that is not a Dart package, shown with the
/// licenses of the packages.
void addCredits() => LicenseRegistry.addLicense(
  () => Stream.fromIterable(const [
    LicenseEntryWithLineBreaks(
      ['Fluid Speech Pro'],
      'Fluid Speech Pro by FluidVoice. Built on NVIDIA Parakeet TDT 0.6B v3 '
      'and Moondream Parakeet Ultra.\n\n'
      'Used unchanged under CC BY 4.0.\n\n'
      'https://huggingface.co/FluidVoice-Labs/fluid-speech-pro\n\n'
      'https://creativecommons.org/licenses/by/4.0/',
    ),
    LicenseEntryWithLineBreaks(['Velopack'], _velopack),
  ]),
);

const _velopack = '''
Copyright © 2021 Caelan Sayler
Copyright © 2024 Velopack Ltd.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.''';
