import 'package:flutter/material.dart';

class VowelInfo {
  final String letter;
  final String displayPair;
  final String spokenName;
  final String exampleWord;
  final String exampleEmoji;
  final Color cardColor;

  const VowelInfo({
    required this.letter,
    required this.displayPair,
    required this.spokenName,
    required this.exampleWord,
    required this.exampleEmoji,
    required this.cardColor,
  });
}

const Map<String, VowelInfo> kVowelContent = {
  'A': VowelInfo(
    letter: 'A',
    displayPair: 'A  a',
    spokenName: 'A. A untuk Apel.',
    exampleWord: 'Apel',
    exampleEmoji: '🍎',
    cardColor: Color(0xFFFF7043),
  ),
  'I': VowelInfo(
    letter: 'I',
    displayPair: 'I  i',
    spokenName: 'I. I untuk Ikan.',
    exampleWord: 'Ikan',
    exampleEmoji: '🐟',
    cardColor: Color(0xFF29B6F6),
  ),
  'U': VowelInfo(
    letter: 'U',
    displayPair: 'U  u',
    spokenName: 'U. U untuk Ular.',
    exampleWord: 'Ular',
    exampleEmoji: '🐍',
    cardColor: Color(0xFF66BB6A),
  ),
  'E': VowelInfo(
    letter: 'E',
    displayPair: 'E  e',
    spokenName: 'E. E untuk Ember.',
    exampleWord: 'Ember',
    exampleEmoji: '🪣',
    cardColor: Color(0xFFFFCA28),
  ),
  'O': VowelInfo(
    letter: 'O',
    displayPair: 'O  o',
    spokenName: 'O. O untuk Obat.',
    exampleWord: 'Obat',
    exampleEmoji: '💊',
    cardColor: Color(0xFFAB47BC),
  ),
};
