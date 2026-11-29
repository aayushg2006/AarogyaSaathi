import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session.dart' show saveLang;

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
  /// Set in main() from the language saved on this device.
  static AppLang initial = AppLang.hi;

  @override
  AppLang build() => initial;

  void set(AppLang lang) {
    state = lang;
    saveLang(lang);
  }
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
  'onb.lang.title': {
    AppLang.hi: 'अपनी भाषा चुनें',
    AppLang.hiLatn: 'Apni bhasha chunein',
    AppLang.en: 'Choose your language',
    AppLang.mr: 'तुमची भाषा निवडा',
  },
  'onb.lang.sub': {
    AppLang.hi: 'बाद में Profile में बदल सकते हैं।',
    AppLang.hiLatn: 'Baad mein Profile mein badal sakte hain.',
    AppLang.en: 'You can change this later in Profile.',
    AppLang.mr: 'नंतर Profile मध्ये बदलू शकता.',
  },
  'onb.phone.title': {
    AppLang.hi: 'आपका मोबाइल नंबर',
    AppLang.hiLatn: 'Aapka mobile number',
    AppLang.en: 'Your mobile number',
    AppLang.mr: 'तुमचा मोबाइल नंबर',
  },
  'onb.phone.sub': {
    AppLang.hi: 'इसी नंबर पर SMS से 6 अंकों का कोड आएगा।',
    AppLang.hiLatn: 'Isi number par SMS se 6 ank ka code aayega.',
    AppLang.en: 'We will send a 6-digit code to this number by SMS.',
    AppLang.mr: 'याच नंबरवर SMS ने 6 अंकी कोड येईल.',
  },
  'onb.phone.hint': {
    AppLang.hi: '10 अंकों का नंबर',
    AppLang.hiLatn: '10 ank ka number',
    AppLang.en: '10-digit number',
    AppLang.mr: '10 अंकी नंबर',
  },
  'onb.phone.send': {
    AppLang.hi: 'कोड भेजें',
    AppLang.hiLatn: 'Code bhejein',
    AppLang.en: 'Send code',
    AppLang.mr: 'कोड पाठवा',
  },
  'onb.otp.title': {
    AppLang.hi: 'SMS में आया कोड डालें',
    AppLang.hiLatn: 'SMS mein aaya code daalein',
    AppLang.en: 'Enter the code from SMS',
    AppLang.mr: 'SMS मध्ये आलेला कोड टाका',
  },
  'onb.otp.sentTo': {
    AppLang.hi: 'कोड भेजा गया:',
    AppLang.hiLatn: 'Code bheja gaya:',
    AppLang.en: 'Code sent to',
    AppLang.mr: 'कोड पाठवला:',
  },
  'onb.otp.verify': {
    AppLang.hi: 'आगे बढ़ें',
    AppLang.hiLatn: 'Aage badhein',
    AppLang.en: 'Continue',
    AppLang.mr: 'पुढे जा',
  },
  'onb.otp.change': {
    AppLang.hi: 'नंबर बदलें',
    AppLang.hiLatn: 'Number badlein',
    AppLang.en: 'Change number',
    AppLang.mr: 'नंबर बदला',
  },
  'onb.otp.resend': {
    AppLang.hi: 'कोड फिर से भेजें',
    AppLang.hiLatn: 'Code phir se bhejein',
    AppLang.en: 'Resend code',
    AppLang.mr: 'कोड पुन्हा पाठवा',
  },
  'onb.err.phone': {
    AppLang.hi: 'कृपया सही 10 अंकों का नंबर डालें।',
    AppLang.hiLatn: 'Kripya sahi 10 ank ka number daalein.',
    AppLang.en: 'Please enter a valid 10-digit number.',
    AppLang.mr: 'कृपया योग्य 10 अंकी नंबर टाका.',
  },
  'onb.err.otp': {
    AppLang.hi: 'कोड सही नहीं है या समय निकल गया। फिर से कोशिश करें।',
    AppLang.hiLatn:
        'Code sahi nahi hai ya samay nikal gaya. Phir se koshish karein.',
    AppLang.en: 'That code is wrong or has expired. Please try again.',
    AppLang.mr: 'कोड चुकीचा आहे किंवा वेळ संपली. पुन्हा प्रयत्न करा.',
  },
  'onb.err.send': {
    AppLang.hi: 'अभी कोड नहीं भेज पाए। थोड़ी देर बाद कोशिश करें।',
    AppLang.hiLatn: 'Abhi code nahi bhej paaye. Thodi der baad koshish karein.',
    AppLang.en: 'Could not send the code right now. Please try again shortly.',
    AppLang.mr: 'आत्ता कोड पाठवता आला नाही. थोड्या वेळाने प्रयत्न करा.',
  },
  'onb.profile.title': {
    AppLang.hi: 'अपने बारे में बताइए',
    AppLang.hiLatn: 'Apne baare mein bataiye',
    AppLang.en: 'Tell us about yourself',
    AppLang.mr: 'तुमच्याबद्दल सांगा',
  },
  'onb.profile.sub': {
    AppLang.hi:
        'यह जानकारी सिर्फ़ आपके account में रहती है। Aarogya-Saathi निदान नहीं करता; यह डॉक्टर के लिखे निर्देश याद रखने में मदद करता है।',
    AppLang.hiLatn:
        'Yeh jaankari sirf aapke account mein rehti hai. Aarogya-Saathi diagnosis nahi karta; yeh doctor ke likhe nirdesh yaad rakhne mein madad karta hai.',
    AppLang.en:
        'This stays in your account only. Aarogya-Saathi does not diagnose; it helps you keep track of what your doctor wrote.',
    AppLang.mr:
        'ही माहिती फक्त तुमच्या account मध्ये राहते. Aarogya-Saathi निदान करत नाही; डॉक्टरांनी लिहिलेल्या सूचना लक्षात ठेवायला मदत करते.',
  },
  'onb.profile.name': {
    AppLang.hi: 'आपका नाम',
    AppLang.hiLatn: 'Aapka naam',
    AppLang.en: 'Your name',
    AppLang.mr: 'तुमचे नाव',
  },
  'onb.profile.age': {
    AppLang.hi: 'उम्र (साल)',
    AppLang.hiLatn: 'Umar (saal)',
    AppLang.en: 'Age (years)',
    AppLang.mr: 'वय (वर्षे)',
  },
  'onb.profile.city': {
    AppLang.hi: 'शहर / इलाका',
    AppLang.hiLatn: 'Shehar / ilaaka',
    AppLang.en: 'City / area',
    AppLang.mr: 'शहर / परिसर',
  },
  'onb.profile.ecName': {
    AppLang.hi: 'आपातकाल में किसे बताएँ (वैकल्पिक)',
    AppLang.hiLatn: 'Emergency mein kise batayein (optional)',
    AppLang.en: 'Emergency contact name (optional)',
    AppLang.mr: 'आपत्कालीन संपर्क नाव (ऐच्छिक)',
  },
  'onb.profile.ecPhone': {
    AppLang.hi: 'उनका मोबाइल नंबर (वैकल्पिक)',
    AppLang.hiLatn: 'Unka mobile number (optional)',
    AppLang.en: 'Their mobile number (optional)',
    AppLang.mr: 'त्यांचा मोबाइल नंबर (ऐच्छिक)',
  },
  'onb.profile.review': {
    AppLang.hi: 'देखें और सेव करें',
    AppLang.hiLatn: 'Dekhein aur save karein',
    AppLang.en: 'Review and save',
    AppLang.mr: 'पहा आणि सेव्ह करा',
  },
  'onb.err.name': {
    AppLang.hi: 'कृपया अपना नाम लिखें।',
    AppLang.hiLatn: 'Kripya apna naam likhein.',
    AppLang.en: 'Please enter your name.',
    AppLang.mr: 'कृपया तुमचे नाव लिहा.',
  },
  'onb.err.age': {
    AppLang.hi: 'उम्र 1 से 120 के बीच लिखें।',
    AppLang.hiLatn: 'Umar 1 se 120 ke beech likhein.',
    AppLang.en: 'Enter an age between 1 and 120.',
    AppLang.mr: 'वय 1 ते 120 दरम्यान लिहा.',
  },
  'onb.err.save': {
    AppLang.hi: 'अभी सेव नहीं हो पाया। फिर से कोशिश करें।',
    AppLang.hiLatn: 'Abhi save nahi ho paaya. Phir se koshish karein.',
    AppLang.en: 'Could not save right now. Please try again.',
    AppLang.mr: 'आत्ता सेव्ह झाले नाही. पुन्हा प्रयत्न करा.',
  },
  'confirm.title': {
    AppLang.hi: 'क्या यह सही है?',
    AppLang.hiLatn: 'Kya yeh sahi hai?',
    AppLang.en: 'Is this correct?',
    AppLang.mr: 'हे बरोबर आहे का?',
  },
  'confirm.yes': {
    AppLang.hi: 'हाँ, सेव करें',
    AppLang.hiLatn: 'Haan, save karein',
    AppLang.en: 'Yes, save',
    AppLang.mr: 'हो, सेव्ह करा',
  },
  'confirm.no': {
    AppLang.hi: 'नहीं, बदलें',
    AppLang.hiLatn: 'Nahi, badlein',
    AppLang.en: 'No, edit',
    AppLang.mr: 'नाही, बदला',
  },
  'source.you': {
    AppLang.hi: 'आपने बताया',
    AppLang.hiLatn: 'Aapne bataya',
    AppLang.en: 'You told us',
    AppLang.mr: 'तुम्ही सांगितले',
  },
  'profile.signOut': {
    AppLang.hi: 'लॉग आउट',
    AppLang.hiLatn: 'Log out',
    AppLang.en: 'Sign out',
    AppLang.mr: 'लॉग आउट',
  },
  'voice.transcribing': {
    AppLang.hi: 'लिख रहे हैं…',
    AppLang.hiLatn: 'Likh rahe hain…',
    AppLang.en: 'Writing it down…',
    AppLang.mr: 'लिहित आहोत…',
  },
  'voice.thinking': {
    AppLang.hi: 'देख रहे हैं…',
    AppLang.hiLatn: 'Dekh rahe hain…',
    AppLang.en: 'Checking…',
    AppLang.mr: 'पाहत आहोत…',
  },
  'voice.send': {
    AppLang.hi: 'भेजें',
    AppLang.hiLatn: 'Bhejein',
    AppLang.en: 'Send',
    AppLang.mr: 'पाठवा',
  },
  'voice.replay': {
    AppLang.hi: 'फिर से सुनें',
    AppLang.hiLatn: 'Phir se sunein',
    AppLang.en: 'Play again',
    AppLang.mr: 'पुन्हा ऐका',
  },
  'voice.editHint': {
    AppLang.hi: 'यहाँ ठीक कर सकते हैं',
    AppLang.hiLatn: 'Yahan theek kar sakte hain',
    AppLang.en: 'You can correct it here',
    AppLang.mr: 'इथे दुरुस्त करू शकता',
  },
  'voice.typeHint': {
    AppLang.hi: 'या यहाँ लिखें',
    AppLang.hiLatn: 'Ya yahan likhein',
    AppLang.en: 'Or type here',
    AppLang.mr: 'किंवा इथे लिहा',
  },
  'voice.err.mic': {
    AppLang.hi: 'माइक की अनुमति नहीं मिली। Settings में अनुमति दें।',
    AppLang.hiLatn: 'Mic ki anumati nahi mili. Settings mein anumati dein.',
    AppLang.en:
        'Microphone permission was not given. Please allow it in Settings.',
    AppLang.mr: 'माइकची परवानगी मिळाली नाही. Settings मध्ये परवानगी द्या.',
  },
  'voice.err.heard': {
    AppLang.hi: 'आवाज़ साफ़ नहीं आई। फिर से बोलें या लिखें।',
    AppLang.hiLatn: 'Awaaz saaf nahi aayi. Phir se bolein ya likhein.',
    AppLang.en: 'Could not catch that. Please speak again or type.',
    AppLang.mr: 'आवाज स्पष्ट आला नाही. पुन्हा बोला किंवा लिहा.',
  },
  'voice.err.network': {
    AppLang.hi: 'अभी server से जुड़ नहीं पा रहे। थोड़ी देर बाद कोशिश करें।',
    AppLang.hiLatn:
        'Abhi server se jud nahi pa rahe. Thodi der baad koshish karein.',
    AppLang.en: 'Can not reach the server right now. Please try again shortly.',
    AppLang.mr: 'आत्ता server शी जोडता येत नाही. थोड्या वेळाने प्रयत्न करा.',
  },
  'voice.keyNotSet': {
    AppLang.hi: 'डेमो मोड: बातचीत के लिए keys सेट नहीं हैं।',
    AppLang.hiLatn: 'Demo mode: baatcheet ke liye keys set nahi hain.',
    AppLang.en: 'Demo mode: keys for conversation are not set.',
    AppLang.mr: 'डेमो मोड: संवादासाठी keys सेट नाहीत.',
  },
  'voice.confirmQ': {
    AppLang.hi: 'क्या इसे सेव करें?',
    AppLang.hiLatn: 'Kya ise save karein?',
    AppLang.en: 'Save this?',
    AppLang.mr: 'हे सेव्ह करायचे?',
  },
  'voice.sayHaan': {
    AppLang.hi: 'या बोलकर “हाँ” कहें',
    AppLang.hiLatn: 'Ya bolkar “haan” kahein',
    AppLang.en: 'Or just say “haan”',
    AppLang.mr: 'किंवा बोलून “हो” म्हणा',
  },
  'voice.saved': {
    AppLang.hi: 'सेव हो गया',
    AppLang.hiLatn: 'Save ho gaya',
    AppLang.en: 'Saved',
    AppLang.mr: 'सेव्ह झाले',
  },
  'voice.notSaved': {
    AppLang.hi: 'कुछ सेव नहीं किया',
    AppLang.hiLatn: 'Kuch save nahi kiya',
    AppLang.en: 'Nothing was saved',
    AppLang.mr: 'काहीही सेव्ह केले नाही',
  },
  'voice.you': {
    AppLang.hi: 'आपने कहा',
    AppLang.hiLatn: 'Aapne kaha',
    AppLang.en: 'You said',
    AppLang.mr: 'तुम्ही म्हणालात',
  },
  'voice.saathi': {
    AppLang.hi: 'आरोग्य साथी',
    AppLang.hiLatn: 'Aarogya-Saathi',
    AppLang.en: 'Aarogya-Saathi',
    AppLang.mr: 'आरोग्य साथी',
  },
  'emergency.call': {
    AppLang.hi: '112 पर कॉल करें',
    AppLang.hiLatn: '112 par call karein',
    AppLang.en: 'Call 112',
    AppLang.mr: '112 वर कॉल करा',
  },
  'action.step': {
    AppLang.hi: 'सफ़र में जोड़ें',
    AppLang.hiLatn: 'Safar mein jodein',
    AppLang.en: 'Add to journey',
    AppLang.mr: 'प्रवासात जोडा',
  },
  'action.status': {
    AppLang.hi: 'स्थिति बदलें',
    AppLang.hiLatn: 'Sthiti badlein',
    AppLang.en: 'Update status',
    AppLang.mr: 'स्थिती बदला',
  },
  'action.reminder': {
    AppLang.hi: 'रिमाइंडर लगाएँ',
    AppLang.hiLatn: 'Reminder lagayein',
    AppLang.en: 'Set reminder',
    AppLang.mr: 'रिमाइंडर लावा',
  },
  'action.profile': {
    AppLang.hi: 'प्रोफ़ाइल सुधारें',
    AppLang.hiLatn: 'Profile sudhaarein',
    AppLang.en: 'Correct profile',
    AppLang.mr: 'प्रोफाइल दुरुस्त करा',
  },
  'action.due': {
    AppLang.hi: 'तारीख़',
    AppLang.hiLatn: 'Tareekh',
    AppLang.en: 'Date',
    AppLang.mr: 'तारीख',
  },
  'status.postponed': {
    AppLang.hi: 'आगे बढ़ाया',
    AppLang.hiLatn: 'Aage badhaya',
    AppLang.en: 'Postponed',
    AppLang.mr: 'पुढे ढकलले',
  },
  'status.notApplicable': {
    AppLang.hi: 'लागू नहीं',
    AppLang.hiLatn: 'Laagu nahi',
    AppLang.en: 'Not applicable',
    AppLang.mr: 'लागू नाही',
  },
};

String tr(AppLang lang, String key) =>
    _s[key]?[lang] ?? _s[key]?[AppLang.en] ?? key;
