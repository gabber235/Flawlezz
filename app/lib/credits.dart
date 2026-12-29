import 'package:flutter/foundation.dart';

/// Credits for what the app uses that is not a Dart package, shown with the
/// licenses of the packages.
void addCredits() => LicenseRegistry.addLicense(
  () => Stream.value(
    const LicenseEntryWithLineBreaks(
      ['Fluid Speech Pro'],
      'Fluid Speech Pro by FluidVoice. Built on NVIDIA Parakeet TDT 0.6B v3 '
      'and Moondream Parakeet Ultra.\n\n'
      'Used unchanged under CC BY 4.0.\n\n'
      'https://huggingface.co/FluidVoice-Labs/fluid-speech-pro\n\n'
      'https://creativecommons.org/licenses/by/4.0/',
    ),
  ),
);
