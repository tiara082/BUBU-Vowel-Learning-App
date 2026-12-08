import 'package:flutter/material.dart';

class VowelExample {
  final String word;
  final String emoji;

  const VowelExample({
    required this.word,
    required this.emoji,
  });
}

class VowelInfo {
  final String letter;
  final String displayPair;
  final List<VowelExample> examples;
  final Color cardColor;

  const VowelInfo({
    required this.letter,
    required this.displayPair,
    required this.examples,
    required this.cardColor,
  });

  String spokenText(VowelExample example) => '$letter untuk ${example.word}';
}

const Map<String, VowelInfo> kVowelContent = {
  'A': VowelInfo(
    letter: 'A',
    displayPair: 'A  a',
    cardColor: Color(0xFFFF7043),
    examples: [
      VowelExample(word: 'Apel', emoji: '🍎'),
      VowelExample(word: 'Ayam', emoji: '🐔'),
      VowelExample(word: 'Anggur', emoji: '🍇'),
      VowelExample(word: 'Awan', emoji: '☁️'),
      VowelExample(word: 'Anjing', emoji: '🐶'),
    ],
  ),
  'I': VowelInfo(
    letter: 'I',
    displayPair: 'I  i',
    cardColor: Color(0xFF29B6F6),
    examples: [
      VowelExample(word: 'Ikan', emoji: '🐟'),
      VowelExample(word: 'Itik', emoji: '🦆'),
      VowelExample(word: 'Ibu', emoji: '👩'),
      VowelExample(word: 'Istana', emoji: '🏰'),
      VowelExample(word: 'Ikat', emoji: '🎀'),
    ],
  ),
  'U': VowelInfo(
    letter: 'U',
    displayPair: 'U  u',
    cardColor: Color(0xFF66BB6A),
    examples: [
      VowelExample(word: 'Ular', emoji: '🐍'),
      VowelExample(word: 'Udang', emoji: '🦐'),
      VowelExample(word: 'Ulat', emoji: '🐛'),
      VowelExample(word: 'Ubi', emoji: '🍠'),
      VowelExample(word: 'Unta', emoji: '🐪'),
    ],
  ),
  'E': VowelInfo(
    letter: 'E',
    displayPair: 'E  e',
    cardColor: Color(0xFFFFCA28),
    examples: [
      VowelExample(word: 'Ember', emoji: '🪣'),
      VowelExample(word: 'Elang', emoji: '🦅'),
      VowelExample(word: 'Eskrim', emoji: '🍨'),
      VowelExample(word: 'Ekor', emoji: '🦊'),
      VowelExample(word: 'Enam', emoji: '6️⃣'),
    ],
  ),
  'O': VowelInfo(
    letter: 'O',
    displayPair: 'O  o',
    cardColor: Color(0xFFAB47BC),
    examples: [
      VowelExample(word: 'Obat', emoji: '💊'),
      VowelExample(word: 'Ombak', emoji: '🌊'),
      VowelExample(word: 'Ojek', emoji: '🛵'),
      VowelExample(word: 'Opor', emoji: '🍲'),
      VowelExample(word: 'Opa', emoji: '👴'),
    ],
  ),
};
