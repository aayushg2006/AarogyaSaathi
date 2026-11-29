import 'package:flutter_riverpod/flutter_riverpod.dart';

/// App languages. `hiLatn` is Hinglish (romanized Hindi).
enum AppLang { hi, hiLatn, en, mr }

extension AppLangCode on AppLang {
  String get code => switch (this) {
    AppLang.hi => 'hi',
    AppLang.hiLatn => 'hi-Latn',
    AppLang.en => 'en',
    AppLang.mr => 'mr',
  };
  String get nativeName => switch (this) {
    AppLang.hi => 'हिंदी',
    AppLang.hiLatn => 'Hinglish',
    AppLang.en => 'English',
    AppLang.mr => 'मराठी',
  };
}

class LangNotifier extends Notifier<AppLang> {
  @override
  AppLang build() => AppLang.hi;
  void set(AppLang lang) => state = lang;
}

final langProvider = NotifierProvider<LangNotifier, AppLang>(LangNotifier.new);

/// Minimal string table. Copy is written to sound like a helpful chemist or
/// nurse — respectful "aap", short, never chirpy. Medical terms stay in English.
/// TODO(T-M3): migrate to .arb + gen-l10n once screens stabilise.
const _s = <String, Map<AppLang, String>>{
  'tab.today': {
    AppLang.hi: 'आज',
    AppLang.hiLatn: 'Aaj',
    AppLang.en: 'Today',
    AppLang.mr: 'आज',
  },
  'tab.journey': {
    AppLang.hi: 'सफ़र',
    AppLang.hiLatn: 'Safar',
    AppLang.en: 'Journey',
    AppLang.mr: 'प्रवास',
  },
  'tab.records': {
    AppLang.hi: 'पर्चे',
    AppLang.hiLatn: 'Parche',
    AppLang.en: 'Records',
    AppLang.mr: 'चिठ्ठ्या',
  },
  'tab.find': {
    AppLang.hi: 'खोजें',
    AppLang.hiLatn: 'Khojein',
    AppLang.en: 'Find',
    AppLang.mr: 'शोधा',
  },
  'greet': {
    AppLang.hi: 'नमस्ते',
    AppLang.hiLatn: 'Namaste',
    AppLang.en: 'Namaste',
    AppLang.mr: 'नमस्कार',
  },
  'next.title': {
    AppLang.hi: 'अगला क़दम',
    AppLang.hiLatn: 'Agla kadam',
    AppLang.en: 'Your next step',
    AppLang.mr: 'पुढचे पाऊल',
  },
  'pending.title': {
    AppLang.hi: 'बाक़ी काम',
    AppLang.hiLatn: 'Baaki kaam',
    AppLang.en: 'Still to do',
    AppLang.mr: 'बाकी कामे',
  },
  'mic.hint': {
    AppLang.hi: 'बोलने के लिए दबाएँ',
    AppLang.hiLatn: 'Bolne ke liye dabaayein',
    AppLang.en: 'Tap to speak',
    AppLang.mr: 'बोलण्यासाठी दाबा',
  },
  'mic.listening': {
    AppLang.hi: 'सुन रहे हैं…',
    AppLang.hiLatn: 'Sun rahe hain…',
    AppLang.en: 'Listening…',
    AppLang.mr: 'ऐकत आहोत…',
  },
  'mic.ask.example': {
    AppLang.hi: '“अब मुझे क्या करना है?”',
    AppLang.hiLatn: '“Ab mujhe kya karna hai?”',
    AppLang.en: '“What should I do next?”',
    AppLang.mr: '“आता मला काय करायचं आहे?”',
  },
  'scan.cta': {
    AppLang.hi: 'पर्चा स्कैन करें',
    AppLang.hiLatn: 'Parcha scan karein',
    AppLang.en: 'Scan a prescription',
    AppLang.mr: 'चिठ्ठी स्कॅन करा',
  },
  'records.empty': {
    AppLang.hi:
        'अभी कोई पर्चा नहीं है। डॉक्टर का पर्चा स्कैन करें, हम उसे आसान भाषा में समझाएँगे।',
    AppLang.hiLatn:
        'Abhi koi parcha nahi hai. Doctor ka parcha scan karein, hum use aasaan bhasha mein samjhayenge.',
    AppLang.en:
        'No prescriptions yet. Scan one and we will explain it in simple words.',
    AppLang.mr:
        'अजून कोणतीही चिठ्ठी नाही. डॉक्टरांची चिठ्ठी स्कॅन करा, आम्ही सोप्या भाषेत समजावू.',
  },
  'find.title': {
    AppLang.hi: 'पास में कहाँ जाएँ',
    AppLang.hiLatn: 'Paas mein kahan jaayein',
    AppLang.en: 'Places near you',
    AppLang.mr: 'जवळपास कुठे जावे',
  },
  'demo.mode': {
    AppLang.hi: 'डेमो मोड — keys सेट नहीं हैं, नमूना डेटा दिख रहा है',
    AppLang.hiLatn: 'Demo mode — keys set nahi hain, sample data dikh raha hai',
    AppLang.en: 'Demo mode — keys not set, showing sample data',
    AppLang.mr: 'डेमो मोड — keys सेट नाहीत, नमुना डेटा दिसत आहे',
  },
  'demo.badge': {
    AppLang.hi: 'डेमो',
    AppLang.hiLatn: 'Demo',
    AppLang.en: 'Demo',
    AppLang.mr: 'डेमो',
  },
  'status.pending': {
    AppLang.hi: 'बाक़ी',
    AppLang.hiLatn: 'Baaki',
    AppLang.en: 'Pending',
    AppLang.mr: 'बाकी',
  },
  'status.done': {
    AppLang.hi: 'हो गया',
    AppLang.hiLatn: 'Ho gaya',
    AppLang.en: 'Done',
    AppLang.mr: 'झाले',
  },
  'status.unclear': {
    AppLang.hi: 'साफ़ नहीं',
    AppLang.hiLatn: 'Saaf nahi',
    AppLang.en: 'Unclear',
    AppLang.mr: 'स्पष्ट नाही',
  },
  'source.prescription': {
    AppLang.hi: 'पर्चे से',
    AppLang.hiLatn: 'Parche se',
    AppLang.en: 'From prescription',
    AppLang.mr: 'चिठ्ठीतून',
  },
};

String tr(AppLang lang, String key) =>
    _s[key]?[lang] ?? _s[key]?[AppLang.en] ?? key;
