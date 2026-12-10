import 'dart:math';

import '../ml/gesture_classifier.dart';
import '../ml/signsuara_model.dart';
import '../signer/sign_clips.dart';

/// Where each finger should be for a sign: the average raw flex value (thumb, index, middle, ring,
/// pinky; on this glove straight = HIGH, bent = LOW) of the training rows the model looks at (static
/// signs: the held part; moving signs: 1.5 s around the movement). Made by
/// `python tools/export_finger_targets.py` (signsuara_data_v2.csv, 2026-12-10, Makan + new I):
/// run it again after retraining and paste its output here. A sign without an entry shows the
/// fingers without a guide.
const kSignFingerTargets = <String, List<double>>{
  'Alhamdulillah': [829, 935, 772, 730, 726], // 1140 rows around the movement, 30 recordings; spread 33, 10, 11, 13, 15
  'Assalamualaikum': [848, 655, 586, 528, 588], // 1140 rows around the movement, 30 recordings; spread 13, 162, 119, 110, 83
  'B': [696, 914, 786, 721, 700], // 2052 held rows, 54 recordings; spread 58, 53, 15, 7, 31
  'I': [630, 651, 676, 608, 687], // 1786 held rows, 47 recordings; spread 38, 113, 54, 53, 24
  'InsyaAllah': [772, 915, 743, 564, 705], // 1140 rows around the movement, 30 recordings; spread 74, 9, 19, 130, 26
  'Islam': [803, 733, 474, 478, 543], // 1140 held rows, 30 recordings; spread 44, 45, 31, 20, 20
  'Makan': [900, 794, 737, 595, 736], // 1140 held rows, 30 recordings; spread 12, 29, 12, 13, 23
  'Nama': [827, 941, 757, 634, 573], // 1140 rows around the movement, 30 recordings; spread 91, 6, 19, 21, 41
  'Saya': [832, 936, 614, 541, 574], // 1786 held rows, 47 recordings; spread 40, 27, 44, 40, 34
  'Sudah': [806, 707, 637, 557, 582], // 1140 rows around the movement, 30 recordings; spread 26, 213, 152, 115, 78
  'TerimaKasih': [863, 944, 801, 737, 720], // 2280 rows around the movement, 60 recordings; spread 46, 10, 22, 12, 17
};

/// A finger is "in place" within this many ADC counts of its target. On this glove a finger moves
/// only ~350–420 counts from straight to bent (lib/ui/finger_bend.dart); 300 (the first guess) made
/// almost every finger "in place", even a resting hand for B. Most fingers vary less than 80 across
/// the training recordings (see the spreads above); a few vary more (Nama's thumb 91, I's index
/// 113: I is signed both as a looser and a tighter fist), so those can flicker between in place and
/// not. In Sudah, Assalamualaikum and InsyaAllah the fingers themselves change during the movement
/// (spreads up to 213), so their target is the average of that change: a rough guide only.
const kFingerTolerance = 80.0;

/// Which fingers (thumb … pinky) are within [kFingerTolerance] of [target].
List<bool> fingerMatches(List<double> row, List<double> target) =>
    [for (var i = 0; i < 5; i++) (row[i] - target[i]).abs() <= kFingerTolerance];

/// The avatar's clip for a model label: one letter → `letter_x`; CamelCase → snake_case
/// (`TerimaKasih` → `terima_kasih`).
String signClipFor(String label) => label.length == 1
    ? 'letter_${label.toLowerCase()}'
    : label.replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]}_${m[2]}').toLowerCase();

/// The model's signs (not Rest) that the avatar can show. A new model sign joins once its clip is
/// in `assets/signs/`: no code change.
List<String> signQuestSigns(SignClipLibrary library) => [
      for (final label in kLabels)
        if (label != GestureClassifier.restLabel && library.ids.contains(signClipFor(label))) label,
    ];

/// A round of up to [length] different signs; null when the avatar can show none of them.
List<String>? signQuestRound(SignClipLibrary library, {Random? random, int length = 5}) {
  final signs = signQuestSigns(library)..shuffle(random ?? Random());
  return signs.isEmpty ? null : signs.take(length).toList();
}
