import 'dart:convert';

import 'package:flutter/services.dart';

class DialogueText {
  final List<String> _translations;

  DialogueText(List<dynamic> translations)
      : _translations = List<String>.from(translations);

  String inLanguage(bool english) => _translations[english ? 1 : 0];
}

class MandarinLine {
  final String hanzi;
  final String pinyin;

  const MandarinLine(this.hanzi, this.pinyin);
}

class DialogueDrill {
  final DialogueText scene;
  final MandarinLine prompt;
  final bool reading;
  final DialogueText? question;
  final List<DialogueText> meanings;
  final int meaningIndex;
  final List<MandarinLine> replies;
  final int replyIndex;
  final DialogueText replyMeaning;
  final DialogueText explanation;
  final List<String> fragments;

  DialogueDrill.fromJson(Map<String, dynamic> json)
      : scene = DialogueText(json['scene']),
        prompt = MandarinLine(json['hanzi'], json['pinyin']),
        reading = json['reading'] == true,
        question =
            json['question'] == null ? null : DialogueText(json['question']),
        meanings = (json['meanings'] as List)
            .map((item) => DialogueText(item))
            .toList(),
        meaningIndex = json['meaningIndex'],
        replies = (json['replies'] as List)
            .map((item) => MandarinLine(item[0], item[1]))
            .toList(),
        replyIndex = json['replyIndex'],
        replyMeaning = DialogueText(json['replyMeaning']),
        explanation = DialogueText(json['why']),
        fragments = List<String>.from(json['fragments'] ?? const []);
}

class DialogueUnit {
  final String id;
  final DialogueText title;
  final DialogueText goal;
  final List<DialogueDrill> drills;

  DialogueUnit.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        title = DialogueText(json['title']),
        goal = DialogueText(json['goal']),
        drills = (json['drills'] as List)
            .map((item) => DialogueDrill.fromJson(item))
            .toList();

  int get questionCount => drills.length * 2;
}

class DialogueTrack {
  final String id;
  final DialogueText title;
  final List<DialogueUnit> units;
  final bool pinyinOnDemand;

  DialogueTrack._(this.id, Map<String, dynamic> json)
      : title = DialogueText(json['title']),
        pinyinOnDemand = json['pinyinOnDemand'] == true,
        units = (json['units'] as List)
            .map((item) => DialogueUnit.fromJson(item))
            .toList();

  static Future<DialogueTrack> load(String id, {AssetBundle? bundle}) async {
    final source =
        await (bundle ?? rootBundle).loadString('assets/lessons/$id.json');
    return DialogueTrack._(id, jsonDecode(source));
  }

  String scoreKey(DialogueUnit unit) => 'nh_dialogue_best_${id}_${unit.id}';

  String audioId(DialogueUnit unit, int drillIndex, {bool reply = false}) =>
      '${id}_${unit.id}_${drillIndex + 1}_${reply ? 'reply' : 'prompt'}';
}
