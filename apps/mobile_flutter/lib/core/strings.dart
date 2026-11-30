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
  'rx.add': {
    AppLang.hi: 'नया पर्चा जोड़ें',
    AppLang.hiLatn: 'Naya parcha jodein',
    AppLang.en: 'Add a prescription',
    AppLang.mr: 'नवीन चिठ्ठी जोडा',
  },
  'rx.camera': {
    AppLang.hi: 'फ़ोटो लें',
    AppLang.hiLatn: 'Photo lein',
    AppLang.en: 'Take a photo',
    AppLang.mr: 'फोटो काढा',
  },
  'rx.gallery': {
    AppLang.hi: 'गैलरी से चुनें',
    AppLang.hiLatn: 'Gallery se chunein',
    AppLang.en: 'Choose from gallery',
    AppLang.mr: 'गॅलरीतून निवडा',
  },
  'rx.pdf': {
    AppLang.hi: 'PDF चुनें',
    AppLang.hiLatn: 'PDF chunein',
    AppLang.en: 'Choose a PDF',
    AppLang.mr: 'PDF निवडा',
  },
  'rx.reading': {
    AppLang.hi: 'पर्चा पढ़ रहे हैं…',
    AppLang.hiLatn: 'Parcha padh rahe hain…',
    AppLang.en: 'Reading the prescription…',
    AppLang.mr: 'चिठ्ठी वाचत आहोत…',
  },
  'rx.reviewTitle': {
    AppLang.hi: 'पर्चा जाँचें',
    AppLang.hiLatn: 'Parcha jaanchein',
    AppLang.en: 'Check the prescription',
    AppLang.mr: 'चिठ्ठी तपासा',
  },
  'rx.reviewHint': {
    AppLang.hi: 'हर चीज़ अपने पर्चे से मिलाएँ। जो सही है उस पर ✓ दबाएँ।',
    AppLang.hiLatn:
        'Har cheez apne parche se milaayein. Jo sahi hai us par ✓ dabaayein.',
    AppLang.en:
        'Match each item with your paper prescription. Tap ✓ on what is correct.',
    AppLang.mr:
        'प्रत्येक गोष्ट तुमच्या चिठ्ठीशी जुळवा. जे बरोबर आहे त्यावर ✓ दाबा.',
  },
  'rx.explanation': {
    AppLang.hi: 'समझाइश (डॉक्टर का निर्देश नहीं)',
    AppLang.hiLatn: 'Samjhaish (doctor ka nirdesh nahi)',
    AppLang.en: 'Explanation (not a doctor\'s instruction)',
    AppLang.mr: 'स्पष्टीकरण (डॉक्टरांची सूचना नाही)',
  },
  'rx.group.doctor': {
    AppLang.hi: 'डॉक्टर',
    AppLang.hiLatn: 'Doctor',
    AppLang.en: 'Doctor',
    AppLang.mr: 'डॉक्टर',
  },
  'rx.group.medicine': {
    AppLang.hi: 'दवाइयाँ',
    AppLang.hiLatn: 'Dawaiyan',
    AppLang.en: 'Medicines',
    AppLang.mr: 'औषधे',
  },
  'rx.group.test': {
    AppLang.hi: 'जाँचें (Tests)',
    AppLang.hiLatn: 'Tests',
    AppLang.en: 'Tests',
    AppLang.mr: 'तपासण्या (Tests)',
  },
  'rx.group.follow_up': {
    AppLang.hi: 'फिर से दिखाना',
    AppLang.hiLatn: 'Follow-up',
    AppLang.en: 'Follow-up',
    AppLang.mr: 'पुन्हा दाखवणे',
  },
  'rx.group.note': {
    AppLang.hi: 'दूसरी बातें',
    AppLang.hiLatn: 'Doosri baatein',
    AppLang.en: 'Other notes',
    AppLang.mr: 'इतर सूचना',
  },
  'rx.f.doctor_name': {
    AppLang.hi: 'डॉक्टर का नाम',
    AppLang.hiLatn: 'Doctor ka naam',
    AppLang.en: 'Doctor\'s name',
    AppLang.mr: 'डॉक्टरांचे नाव',
  },
  'rx.f.clinic_name': {
    AppLang.hi: 'क्लिनिक / अस्पताल',
    AppLang.hiLatn: 'Clinic / hospital',
    AppLang.en: 'Clinic / hospital',
    AppLang.mr: 'क्लिनिक / रुग्णालय',
  },
  'rx.f.prescription_date': {
    AppLang.hi: 'तारीख़',
    AppLang.hiLatn: 'Tareekh',
    AppLang.en: 'Date',
    AppLang.mr: 'तारीख',
  },
  'rx.f.name': {
    AppLang.hi: 'नाम',
    AppLang.hiLatn: 'Naam',
    AppLang.en: 'Name',
    AppLang.mr: 'नाव',
  },
  'rx.f.strength': {
    AppLang.hi: 'ताक़त (mg)',
    AppLang.hiLatn: 'Strength',
    AppLang.en: 'Strength',
    AppLang.mr: 'ताकद',
  },
  'rx.f.dosage': {
    AppLang.hi: 'मात्रा',
    AppLang.hiLatn: 'Matra',
    AppLang.en: 'Dose',
    AppLang.mr: 'मात्रा',
  },
  'rx.f.frequency': {
    AppLang.hi: 'कब-कब',
    AppLang.hiLatn: 'Kab-kab',
    AppLang.en: 'How often',
    AppLang.mr: 'केव्हा-केव्हा',
  },
  'rx.f.duration': {
    AppLang.hi: 'कितने दिन',
    AppLang.hiLatn: 'Kitne din',
    AppLang.en: 'For how long',
    AppLang.mr: 'किती दिवस',
  },
  'rx.f.instructions': {
    AppLang.hi: 'निर्देश',
    AppLang.hiLatn: 'Nirdesh',
    AppLang.en: 'Instructions',
    AppLang.mr: 'सूचना',
  },
  'rx.f.when': {
    AppLang.hi: 'कब',
    AppLang.hiLatn: 'Kab',
    AppLang.en: 'When',
    AppLang.mr: 'केव्हा',
  },
  'rx.f.text': {
    AppLang.hi: 'बात',
    AppLang.hiLatn: 'Baat',
    AppLang.en: 'Note',
    AppLang.mr: 'सूचना',
  },
  'rx.unclear': {
    AppLang.hi:
        'साफ़ नहीं पढ़ा जा सका — कृपया अपने फ़ार्मासिस्ट/डॉक्टर से पुष्टि करें।',
    AppLang.hiLatn:
        'Saaf nahi padha ja saka — kripya apne pharmacist/doctor se confirm karein.',
    AppLang.en: 'Unable to read — please confirm with your pharmacist/doctor.',
    AppLang.mr:
        'स्पष्ट वाचता आले नाही — कृपया फार्मासिस्ट/डॉक्टरांकडून खात्री करा.',
  },
  'rx.notWritten': {
    AppLang.hi: 'पर्चे में लिखा नहीं है',
    AppLang.hiLatn: 'Parche mein likha nahi hai',
    AppLang.en: 'Not written on the prescription',
    AppLang.mr: 'चिठ्ठीत लिहिलेले नाही',
  },
  'rx.check': {
    AppLang.hi: 'जाँचें',
    AppLang.hiLatn: 'Jaanchein',
    AppLang.en: 'Check',
    AppLang.mr: 'तपासा',
  },
  'rx.ok': {
    AppLang.hi: 'सही',
    AppLang.hiLatn: 'Sahi',
    AppLang.en: 'Correct',
    AppLang.mr: 'बरोबर',
  },
  'rx.edited': {
    AppLang.hi: 'आपने सुधारा',
    AppLang.hiLatn: 'Aapne sudhaara',
    AppLang.en: 'You corrected',
    AppLang.mr: 'तुम्ही दुरुस्त केले',
  },
  'rx.edit': {
    AppLang.hi: 'सुधारें',
    AppLang.hiLatn: 'Sudhaarein',
    AppLang.en: 'Correct it',
    AppLang.mr: 'दुरुस्त करा',
  },
  'rx.markUnclear': {
    AppLang.hi: 'साफ़ नहीं है',
    AppLang.hiLatn: 'Saaf nahi hai',
    AppLang.en: 'Not clear',
    AppLang.mr: 'स्पष्ट नाही',
  },
  'rx.allCorrect': {
    AppLang.hi: 'बाक़ी सब सही है',
    AppLang.hiLatn: 'Baaki sab sahi hai',
    AppLang.en: 'Everything else is correct',
    AppLang.mr: 'बाकी सर्व बरोबर आहे',
  },
  'rx.save': {
    AppLang.hi: 'जाँच पूरी, सेव करें',
    AppLang.hiLatn: 'Jaanch poori, save karein',
    AppLang.en: 'Done checking, save',
    AppLang.mr: 'तपासणी पूर्ण, सेव्ह करा',
  },
  'rx.confirmAllTitle': {
    AppLang.hi: 'ये सब पर्चे से मिलते हैं?',
    AppLang.hiLatn: 'Ye sab parche se milte hain?',
    AppLang.en: 'Do these all match the paper?',
    AppLang.mr: 'हे सर्व चिठ्ठीशी जुळते का?',
  },
  'rx.addToJourney': {
    AppLang.hi: 'इन्हें सफ़र में जोड़ें?',
    AppLang.hiLatn: 'Inhe safar mein jodein?',
    AppLang.en: 'Add these to your journey?',
    AppLang.mr: 'हे प्रवासात जोडायचे?',
  },
  'rx.saved': {
    AppLang.hi: 'पर्चा सेव हो गया',
    AppLang.hiLatn: 'Parcha save ho gaya',
    AppLang.en: 'Prescription saved',
    AppLang.mr: 'चिठ्ठी सेव्ह झाली',
  },
  'rx.err.read': {
    AppLang.hi: 'पर्चा पढ़ा नहीं जा सका। साफ़ रोशनी में फिर से फ़ोटो लें।',
    AppLang.hiLatn:
        'Parcha padha nahi ja saka. Saaf roshni mein phir se photo lein.',
    AppLang.en:
        'Could not read the prescription. Please take the photo again in good light.',
    AppLang.mr: 'चिठ्ठी वाचता आली नाही. चांगल्या उजेडात पुन्हा फोटो काढा.',
  },
  'rx.err.notRx': {
    AppLang.hi: 'यह पर्चा नहीं लग रहा।',
    AppLang.hiLatn: 'Yeh parcha nahi lag raha.',
    AppLang.en: 'This does not look like a prescription.',
    AppLang.mr: 'ही चिठ्ठी वाटत नाही.',
  },
  'rx.err.type': {
    AppLang.hi: 'सिर्फ़ फ़ोटो या PDF (5 MB तक)।',
    AppLang.hiLatn: 'Sirf photo ya PDF (5 MB tak).',
    AppLang.en: 'Only photos or PDFs (up to 5 MB).',
    AppLang.mr: 'फक्त फोटो किंवा PDF (5 MB पर्यंत).',
  },
  'rx.err.highRisk': {
    AppLang.hi: 'पहले दवा और टेस्ट वाली चीज़ें जाँचें।',
    AppLang.hiLatn: 'Pehle dawai aur test wali cheezein jaanchein.',
    AppLang.en: 'Please check the medicine and test items first.',
    AppLang.mr: 'आधी औषध आणि टेस्टच्या गोष्टी तपासा.',
  },
  'rx.status.needs_review': {
    AppLang.hi: 'जाँचना बाक़ी',
    AppLang.hiLatn: 'Jaanchna baaki',
    AppLang.en: 'Needs checking',
    AppLang.mr: 'तपासणे बाकी',
  },
  'rx.status.confirmed': {
    AppLang.hi: 'जाँच लिया',
    AppLang.hiLatn: 'Jaanch liya',
    AppLang.en: 'Checked',
    AppLang.mr: 'तपासले',
  },
  'rx.status.partially_confirmed': {
    AppLang.hi: 'कुछ साफ़ नहीं',
    AppLang.hiLatn: 'Kuch saaf nahi',
    AppLang.en: 'Some parts unclear',
    AppLang.mr: 'काही अस्पष्ट',
  },
  'rx.status.failed': {
    AppLang.hi: 'पढ़ा नहीं गया',
    AppLang.hiLatn: 'Padha nahi gaya',
    AppLang.en: 'Could not read',
    AppLang.mr: 'वाचता आले नाही',
  },
  'rx.counts': {
    AppLang.hi: 'दवाइयाँ · टेस्ट',
    AppLang.hiLatn: 'Dawaiyan · Tests',
    AppLang.en: 'Medicines · Tests',
    AppLang.mr: 'औषधे · टेस्ट',
  },
  'rx.listen': {
    AppLang.hi: 'सुनें',
    AppLang.hiLatn: 'Sunein',
    AppLang.en: 'Listen',
    AppLang.mr: 'ऐका',
  },
  'journey.empty': {
    AppLang.hi: 'अभी कोई कदम नहीं है। पर्चा जोड़ें या माइक से बताएँ।',
    AppLang.hiLatn:
        'Abhi koi kadam nahi hai. Parcha jodein ya mic se batayein.',
    AppLang.en: 'No steps yet. Add a prescription or tell us using the mic.',
    AppLang.mr: 'अजून कोणतीही पायरी नाही. चिठ्ठी जोडा किंवा माइकने सांगा.',
  },
  'journey.allDone': {
    AppLang.hi: 'सब कदम पूरे हो गए।',
    AppLang.hiLatn: 'Sab kadam poore ho gaye.',
    AppLang.en: 'All steps are done.',
    AppLang.mr: 'सर्व पायऱ्या पूर्ण झाल्या.',
  },
  'journey.markDone': {
    AppLang.hi: 'हो गया',
    AppLang.hiLatn: 'Ho gaya',
    AppLang.en: 'Mark as done',
    AppLang.mr: 'झाले',
  },
  'journey.postpone': {
    AppLang.hi: 'आगे बढ़ाएँ',
    AppLang.hiLatn: 'Aage badhayein',
    AppLang.en: 'Postpone',
    AppLang.mr: 'पुढे ढकला',
  },
  'journey.notApplicable': {
    AppLang.hi: 'लागू नहीं',
    AppLang.hiLatn: 'Laagu nahi',
    AppLang.en: 'Not applicable',
    AppLang.mr: 'लागू नाही',
  },
  'journey.reopen': {
    AppLang.hi: 'फिर से बाक़ी करें',
    AppLang.hiLatn: 'Phir se baaki karein',
    AppLang.en: 'Mark as pending again',
    AppLang.mr: 'पुन्हा बाकी करा',
  },
  'journey.newDate': {
    AppLang.hi: 'नई तारीख़',
    AppLang.hiLatn: 'Nayi tareekh',
    AppLang.en: 'New date',
    AppLang.mr: 'नवी तारीख',
  },
  'journey.updated': {
    AppLang.hi: 'बदल दिया',
    AppLang.hiLatn: 'Badal diya',
    AppLang.en: 'Updated',
    AppLang.mr: 'बदलले',
  },
  'journey.noDate': {
    AppLang.hi: 'तारीख़ तय नहीं',
    AppLang.hiLatn: 'Tareekh tay nahi',
    AppLang.en: 'No date set',
    AppLang.mr: 'तारीख ठरलेली नाही',
  },
  'journey.done': {
    AppLang.hi: 'पूरे हुए',
    AppLang.hiLatn: 'Poore hue',
    AppLang.en: 'Done',
    AppLang.mr: 'पूर्ण',
  },
  'welcome.title': {
    AppLang.hi: 'अपना पर्चा समझें। पास में इलाज खोजें।',
    AppLang.hiLatn: 'Apna parcha samjhein. Paas mein ilaaj khojein.',
    AppLang.en: 'Understand your prescription. Find care nearby.',
    AppLang.mr: 'तुमची चिठ्ठी समजून घ्या. जवळ उपचार शोधा.',
  },
  'welcome.f1': {
    AppLang.hi: 'पर्चे की फ़ोटो लें',
    AppLang.hiLatn: 'Parche ki photo lein',
    AppLang.en: 'Take a photo of your prescription',
    AppLang.mr: 'चिठ्ठीचा फोटो काढा',
  },
  'welcome.f2': {
    AppLang.hi: 'अपनी भाषा में बोलकर पूछें',
    AppLang.hiLatn: 'Apni bhasha mein bolkar poochhein',
    AppLang.en: 'Ask questions in your language',
    AppLang.mr: 'तुमच्या भाषेत बोलून विचारा',
  },
  'welcome.f3': {
    AppLang.hi: 'नक्शे पर पास के लैब, अस्पताल, दवा दुकान',
    AppLang.hiLatn: 'Naqshe par paas ke lab, hospital, chemist',
    AppLang.en: 'See labs, hospitals and pharmacies on a map',
    AppLang.mr: 'नकाशावर जवळच्या लॅब, रुग्णालये, औषध दुकाने',
  },
  'welcome.note': {
    AppLang.hi:
        'आरोग्य साथी डॉक्टर की जगह नहीं लेता और इलाज की सलाह नहीं देता।',
    AppLang.hiLatn:
        'Aarogya-Saathi doctor ki jagah nahi leta aur ilaaj ki salah nahi deta.',
    AppLang.en:
        'Aarogya-Saathi does not give medical advice or replace your doctor.',
    AppLang.mr:
        'आरोग्य साथी डॉक्टरांची जागा घेत नाही आणि उपचाराचा सल्ला देत नाही.',
  },
  'welcome.start': {
    AppLang.hi: 'शुरू करें',
    AppLang.hiLatn: 'Shuru karein',
    AppLang.en: 'Get started',
    AppLang.mr: 'सुरू करा',
  },
  'welcome.language': {
    AppLang.hi: 'भाषा',
    AppLang.hiLatn: 'Bhasha',
    AppLang.en: 'Language',
    AppLang.mr: 'भाषा',
  },
  'find.useGps': {
    AppLang.hi: 'मेरी लोकेशन इस्तेमाल करें',
    AppLang.hiLatn: 'Meri location use karein',
    AppLang.en: 'Use my location',
    AppLang.mr: 'माझे लोकेशन वापरा',
  },
  'find.typeArea': {
    AppLang.hi: 'इलाका या पिन कोड लिखें',
    AppLang.hiLatn: 'Ilaaka ya pin code likhein',
    AppLang.en: 'Type an area or PIN code',
    AppLang.mr: 'परिसर किंवा पिन कोड लिहा',
  },
  'find.near': {
    AppLang.hi: 'पास में:',
    AppLang.hiLatn: 'Paas mein:',
    AppLang.en: 'Near:',
    AppLang.mr: 'जवळ:',
  },
  'find.change': {
    AppLang.hi: 'बदलें',
    AppLang.hiLatn: 'Badlein',
    AppLang.en: 'Change',
    AppLang.mr: 'बदला',
  },
  'find.kind.lab': {
    AppLang.hi: 'लैब',
    AppLang.hiLatn: 'Lab',
    AppLang.en: 'Labs',
    AppLang.mr: 'लॅब',
  },
  'find.kind.hospital': {
    AppLang.hi: 'अस्पताल',
    AppLang.hiLatn: 'Hospital',
    AppLang.en: 'Hospitals',
    AppLang.mr: 'रुग्णालये',
  },
  'find.kind.clinic': {
    AppLang.hi: 'क्लिनिक',
    AppLang.hiLatn: 'Clinic',
    AppLang.en: 'Clinics',
    AppLang.mr: 'क्लिनिक',
  },
  'find.kind.pharmacy': {
    AppLang.hi: 'दवा दुकान',
    AppLang.hiLatn: 'Chemist',
    AppLang.en: 'Pharmacies',
    AppLang.mr: 'औषध दुकान',
  },
  'find.forTest': {
    AppLang.hi: 'इस टेस्ट के लिए:',
    AppLang.hiLatn: 'Is test ke liye:',
    AppLang.en: 'For this test:',
    AppLang.mr: 'या टेस्टसाठी:',
  },
  'find.note': {
    AppLang.hi:
        'OpenStreetMap पर दर्ज। टेस्ट, समय और दाम पक्के नहीं — जाने से पहले फ़ोन करें।',
    AppLang.hiLatn:
        'OpenStreetMap par darj. Test, samay aur daam pakke nahi — jaane se pehle phone karein.',
    AppLang.en:
        'Listed on OpenStreetMap. Tests, timings and prices are not verified — please call before going.',
    AppLang.mr:
        'OpenStreetMap वर नोंद. टेस्ट, वेळ आणि किंमत खात्रीशीर नाही — जाण्यापूर्वी फोन करा.',
  },
  'find.approx': {
    AppLang.hi: 'लगभग',
    AppLang.hiLatn: 'Lagbhag',
    AppLang.en: 'approx.',
    AppLang.mr: 'सुमारे',
  },
  'find.call': {
    AppLang.hi: 'फ़ोन करें',
    AppLang.hiLatn: 'Call karein',
    AppLang.en: 'Call',
    AppLang.mr: 'फोन करा',
  },
  'find.directions': {
    AppLang.hi: 'रास्ता',
    AppLang.hiLatn: 'Raasta',
    AppLang.en: 'Directions',
    AppLang.mr: 'रस्ता',
  },
  'find.none': {
    AppLang.hi: 'इस इलाके में कुछ नहीं मिला। दूरी बढ़ाएँ या दूसरा इलाका लिखें।',
    AppLang.hiLatn:
        'Is ilaake mein kuch nahi mila. Doori badhayein ya doosra ilaaka likhein.',
    AppLang.en: 'Nothing found here. Try a bigger distance or another area.',
    AppLang.mr:
        'या परिसरात काही सापडले नाही. अंतर वाढवा किंवा दुसरा परिसर लिहा.',
  },
  'find.noPhone': {
    AppLang.hi: 'फ़ोन नंबर दर्ज नहीं',
    AppLang.hiLatn: 'Phone number darj nahi',
    AppLang.en: 'No phone listed',
    AppLang.mr: 'फोन नंबर नोंदलेला नाही',
  },
  'find.permission': {
    AppLang.hi: 'लोकेशन की अनुमति नहीं मिली। इलाका लिखकर खोजें।',
    AppLang.hiLatn: 'Location ki anumati nahi mili. Ilaaka likhkar khojein.',
    AppLang.en: 'Location permission was not given. Type an area instead.',
    AppLang.mr: 'लोकेशनची परवानगी मिळाली नाही. परिसर लिहून शोधा.',
  },
  'find.searching': {
    AppLang.hi: 'खोज रहे हैं…',
    AppLang.hiLatn: 'Khoj rahe hain…',
    AppLang.en: 'Searching…',
    AppLang.mr: 'शोधत आहोत…',
  },
  'find.unavailable': {
    AppLang.hi: 'नक्शे की सेवा अभी नहीं मिल रही। थोड़ी देर बाद कोशिश करें।',
    AppLang.hiLatn:
        'Naqshe ki seva abhi nahi mil rahi. Thodi der baad koshish karein.',
    AppLang.en: 'The map service is not responding. Please try again shortly.',
    AppLang.mr: 'नकाशा सेवा आत्ता मिळत नाही. थोड्या वेळाने प्रयत्न करा.',
  },
  'find.radius': {
    AppLang.hi: 'दूरी',
    AppLang.hiLatn: 'Doori',
    AppLang.en: 'Distance',
    AppLang.mr: 'अंतर',
  },
  'find.mapsListing': {
    AppLang.hi: 'Google Maps पर नंबर देखें',
    AppLang.hiLatn: 'Google Maps par number dekhein',
    AppLang.en: 'Phone on Google Maps',
    AppLang.mr: 'Google Maps वर नंबर पाहा',
  },
  'find.website': {
    AppLang.hi: 'वेबसाइट',
    AppLang.hiLatn: 'Website',
    AppLang.en: 'Website',
    AppLang.mr: 'वेबसाइट',
  },
  'find.count': {
    AppLang.hi: 'जगहें मिलीं, सबसे पास वाली पहले',
    AppLang.hiLatn: 'jagah mili, sabse paas wali pehle',
    AppLang.en: 'places found, nearest first',
    AppLang.mr: 'ठिकाणे सापडली, सर्वात जवळची आधी',
  },
  'find.osm': {
    AppLang.hi: 'OpenStreetMap',
    AppLang.hiLatn: 'OpenStreetMap',
    AppLang.en: 'OpenStreetMap',
    AppLang.mr: 'OpenStreetMap',
  },
  'settings.title': {
    AppLang.hi: 'सेटिंग्स',
    AppLang.hiLatn: 'Settings',
    AppLang.en: 'Settings',
    AppLang.mr: 'सेटिंग्ज',
  },
  'settings.profile': {
    AppLang.hi: 'मेरी जानकारी',
    AppLang.hiLatn: 'Meri jaankari',
    AppLang.en: 'My details',
    AppLang.mr: 'माझी माहिती',
  },
  'settings.editProfile': {
    AppLang.hi: 'जानकारी बदलें',
    AppLang.hiLatn: 'Jaankari badlein',
    AppLang.en: 'Edit my details',
    AppLang.mr: 'माहिती बदला',
  },
  'settings.display': {
    AppLang.hi: 'दिखावट',
    AppLang.hiLatn: 'Dikhawat',
    AppLang.en: 'Display',
    AppLang.mr: 'दिसणे',
  },
  'settings.textSize': {
    AppLang.hi: 'अक्षर का आकार',
    AppLang.hiLatn: 'Akshar ka aakaar',
    AppLang.en: 'Text size',
    AppLang.mr: 'अक्षरांचा आकार',
  },
  'settings.voice': {
    AppLang.hi: 'आवाज़',
    AppLang.hiLatn: 'Awaaz',
    AppLang.en: 'Voice',
    AppLang.mr: 'आवाज',
  },
  'settings.spoken': {
    AppLang.hi: 'जवाब बोलकर सुनाएँ',
    AppLang.hiLatn: 'Jawab bolkar sunayein',
    AppLang.en: 'Read replies aloud',
    AppLang.mr: 'उत्तर बोलून ऐकवा',
  },
  'settings.speaker': {
    AppLang.hi: 'आवाज़ का प्रकार',
    AppLang.hiLatn: 'Awaaz ka prakaar',
    AppLang.en: 'Voice type',
    AppLang.mr: 'आवाजाचा प्रकार',
  },
  'settings.female': {
    AppLang.hi: 'महिला',
    AppLang.hiLatn: 'Mahila',
    AppLang.en: 'Female',
    AppLang.mr: 'स्त्री',
  },
  'settings.male': {
    AppLang.hi: 'पुरुष',
    AppLang.hiLatn: 'Purush',
    AppLang.en: 'Male',
    AppLang.mr: 'पुरुष',
  },
  'settings.pace': {
    AppLang.hi: 'बोलने की रफ़्तार',
    AppLang.hiLatn: 'Bolne ki raftaar',
    AppLang.en: 'Speaking speed',
    AppLang.mr: 'बोलण्याचा वेग',
  },
  'settings.slow': {
    AppLang.hi: 'धीमी',
    AppLang.hiLatn: 'Dheemi',
    AppLang.en: 'Slow',
    AppLang.mr: 'हळू',
  },
  'settings.normal': {
    AppLang.hi: 'सामान्य',
    AppLang.hiLatn: 'Saamaanya',
    AppLang.en: 'Normal',
    AppLang.mr: 'सामान्य',
  },
  'settings.fast': {
    AppLang.hi: 'तेज़',
    AppLang.hiLatn: 'Tez',
    AppLang.en: 'Fast',
    AppLang.mr: 'जलद',
  },
  'settings.handsFree': {
    AppLang.hi: 'माइक अपने-आप खुले',
    AppLang.hiLatn: 'Mic apne-aap khule',
    AppLang.en: 'Open the mic automatically',
    AppLang.mr: 'माइक आपोआप उघडा',
  },
  'settings.pause': {
    AppLang.hi: 'चुप रहने पर भेजें (सेकंड)',
    AppLang.hiLatn: 'Chup rehne par bhejein (second)',
    AppLang.en: 'Send after a pause of (seconds)',
    AppLang.mr: 'थांबल्यावर पाठवा (सेकंद)',
  },
  'settings.reminders': {
    AppLang.hi: 'रिमाइंडर',
    AppLang.hiLatn: 'Reminder',
    AppLang.en: 'Reminders',
    AppLang.mr: 'रिमाइंडर',
  },
  'settings.reminderTime': {
    AppLang.hi: 'रिमाइंडर का समय',
    AppLang.hiLatn: 'Reminder ka samay',
    AppLang.en: 'Default reminder time',
    AppLang.mr: 'रिमाइंडरची वेळ',
  },
  'settings.location': {
    AppLang.hi: 'लोकेशन',
    AppLang.hiLatn: 'Location',
    AppLang.en: 'Location',
    AppLang.mr: 'लोकेशन',
  },
  'settings.useGps': {
    AppLang.hi: 'खोज के लिए GPS इस्तेमाल करें',
    AppLang.hiLatn: 'Khoj ke liye GPS use karein',
    AppLang.en: 'Use GPS for search',
    AppLang.mr: 'शोधासाठी GPS वापरा',
  },
  'settings.saved': {
    AppLang.hi: 'सेव हो गया',
    AppLang.hiLatn: 'Save ho gaya',
    AppLang.en: 'Saved',
    AppLang.mr: 'सेव्ह झाले',
  },
  'settings.about': {
    AppLang.hi: 'यह ऐप डॉक्टर की जगह नहीं है। आपातकाल में 112 पर कॉल करें।',
    AppLang.hiLatn:
        'Yeh app doctor ki jagah nahi hai. Emergency mein 112 par call karein.',
    AppLang.en: 'This app does not replace a doctor. In an emergency call 112.',
    AppLang.mr:
        'हे ॲप डॉक्टरांची जागा घेत नाही. आपत्कालीन स्थितीत 112 वर कॉल करा.',
  },
  'reminder.set': {
    AppLang.hi: 'रिमाइंडर लगाएँ',
    AppLang.hiLatn: 'Reminder lagayein',
    AppLang.en: 'Set a reminder',
    AppLang.mr: 'रिमाइंडर लावा',
  },
  'reminder.list': {
    AppLang.hi: 'रिमाइंडर',
    AppLang.hiLatn: 'Reminders',
    AppLang.en: 'Reminders',
    AppLang.mr: 'रिमाइंडर',
  },
  'reminder.none': {
    AppLang.hi: 'कोई रिमाइंडर नहीं।',
    AppLang.hiLatn: 'Koi reminder nahi.',
    AppLang.en: 'No reminders.',
    AppLang.mr: 'कोणताही रिमाइंडर नाही.',
  },
  'reminder.cancel': {
    AppLang.hi: 'रिमाइंडर हटाएँ',
    AppLang.hiLatn: 'Reminder hatayein',
    AppLang.en: 'Cancel reminder',
    AppLang.mr: 'रिमाइंडर काढा',
  },
  'reminder.when': {
    AppLang.hi: 'कब',
    AppLang.hiLatn: 'Kab',
    AppLang.en: 'When',
    AppLang.mr: 'केव्हा',
  },
  'reminder.saved': {
    AppLang.hi: 'रिमाइंडर लग गया',
    AppLang.hiLatn: 'Reminder lag gaya',
    AppLang.en: 'Reminder set',
    AppLang.mr: 'रिमाइंडर लावला',
  },
  'reminder.cancelled': {
    AppLang.hi: 'रिमाइंडर हटा दिया',
    AppLang.hiLatn: 'Reminder hata diya',
    AppLang.en: 'Reminder cancelled',
    AppLang.mr: 'रिमाइंडर काढला',
  },
  'reminder.noPermission': {
    AppLang.hi:
        'सूचना (notification) की अनुमति नहीं है, इसलिए फ़ोन पर रिमाइंडर नहीं बजेगा। सूची में दिखेगा।',
    AppLang.hiLatn:
        'Notification ki anumati nahi hai, isliye phone par reminder nahi bajega. List mein dikhega.',
    AppLang.en:
        'Notifications are not allowed, so the phone will not ring for this reminder. It stays in the list.',
    AppLang.mr:
        'Notification ची परवानगी नाही, त्यामुळे फोनवर रिमाइंडर वाजणार नाही. यादीत दिसेल.',
  },
  'reminder.body': {
    AppLang.hi: 'क्या यह हो गया? माइक दबाकर बताएँ।',
    AppLang.hiLatn: 'Kya yeh ho gaya? Mic dabakar batayein.',
    AppLang.en: 'Is this done? Tap the mic and tell us.',
    AppLang.mr: 'हे झाले का? माइक दाबून सांगा.',
  },
  'reminder.past': {
    AppLang.hi: 'यह समय निकल चुका है। आगे का समय चुनें।',
    AppLang.hiLatn: 'Yeh samay nikal chuka hai. Aage ka samay chunein.',
    AppLang.en: 'That time has passed. Please pick a later time.',
    AppLang.mr: 'ही वेळ गेली आहे. पुढची वेळ निवडा.',
  },
  'time.morning': {
    AppLang.hi: 'सुबह',
    AppLang.hiLatn: 'subah',
    AppLang.en: 'morning',
    AppLang.mr: 'सकाळी',
  },
  'time.afternoon': {
    AppLang.hi: 'दोपहर',
    AppLang.hiLatn: 'dopahar',
    AppLang.en: 'afternoon',
    AppLang.mr: 'दुपारी',
  },
  'time.evening': {
    AppLang.hi: 'शाम',
    AppLang.hiLatn: 'shaam',
    AppLang.en: 'evening',
    AppLang.mr: 'संध्याकाळी',
  },
  'time.night': {
    AppLang.hi: 'रात',
    AppLang.hiLatn: 'raat',
    AppLang.en: 'night',
    AppLang.mr: 'रात्री',
  },
  'report.add': {
    AppLang.hi: 'रिपोर्ट जोड़ें',
    AppLang.hiLatn: 'Report jodein',
    AppLang.en: 'Add a lab report',
    AppLang.mr: 'रिपोर्ट जोडा',
  },
  'report.reading': {
    AppLang.hi: 'रिपोर्ट देख रहे हैं…',
    AppLang.hiLatn: 'Report dekh rahe hain…',
    AppLang.en: 'Reading the report…',
    AppLang.mr: 'रिपोर्ट पाहत आहोत…',
  },
  'report.title': {
    AppLang.hi: 'रिपोर्ट',
    AppLang.hiLatn: 'Report',
    AppLang.en: 'Report',
    AppLang.mr: 'रिपोर्ट',
  },
  'report.tests': {
    AppLang.hi: 'इसमें ये टेस्ट हैं',
    AppLang.hiLatn: 'Ismein ye tests hain',
    AppLang.en: 'Tests in this report',
    AppLang.mr: 'यात हे टेस्ट आहेत',
  },
  'report.lab': {
    AppLang.hi: 'लैब',
    AppLang.hiLatn: 'Lab',
    AppLang.en: 'Lab',
    AppLang.mr: 'लॅब',
  },
  'report.date': {
    AppLang.hi: 'तारीख़',
    AppLang.hiLatn: 'Tareekh',
    AppLang.en: 'Date',
    AppLang.mr: 'तारीख',
  },
  'report.doctorNote': {
    AppLang.hi:
        'रिपोर्ट के नतीजे अपने डॉक्टर को दिखाएँ। यह ऐप नतीजों का मतलब नहीं बताता।',
    AppLang.hiLatn:
        'Report ke nateeje apne doctor ko dikhayein. Yeh app nateejon ka matlab nahi batata.',
    AppLang.en:
        'Show the results to your doctor. This app does not interpret results.',
    AppLang.mr:
        'रिपोर्टचे निकाल डॉक्टरांना दाखवा. हे ॲप निकालांचा अर्थ सांगत नाही.',
  },
  'report.markDone': {
    AppLang.hi: 'ये कदम पूरे करें और रिपोर्ट जोड़ें?',
    AppLang.hiLatn: 'Ye kadam poore karein aur report jodein?',
    AppLang.en: 'Mark these steps done and attach the report?',
    AppLang.mr: 'या पायऱ्या पूर्ण करून रिपोर्ट जोडायचा?',
  },
  'report.saved': {
    AppLang.hi: 'रिपोर्ट सेव हो गई',
    AppLang.hiLatn: 'Report save ho gayi',
    AppLang.en: 'Report saved',
    AppLang.mr: 'रिपोर्ट सेव्ह झाला',
  },
  'report.err.notReport': {
    AppLang.hi: 'यह मेडिकल रिपोर्ट नहीं लग रही।',
    AppLang.hiLatn: 'Yeh medical report nahi lag rahi.',
    AppLang.en: 'This does not look like a medical report.',
    AppLang.mr: 'हा वैद्यकीय रिपोर्ट वाटत नाही.',
  },
  'report.linked': {
    AppLang.hi: 'सफ़र के कदम से जुड़ी',
    AppLang.hiLatn: 'Safar ke kadam se judi',
    AppLang.en: 'Linked to a journey step',
    AppLang.mr: 'प्रवासाच्या पायरीशी जोडले',
  },
  'doc.open': {
    AppLang.hi: 'असली कागज़ देखें',
    AppLang.hiLatn: 'Asli kaagaz dekhein',
    AppLang.en: 'View the original',
    AppLang.mr: 'मूळ कागद पहा',
  },
  'records.all': {
    AppLang.hi: 'सब',
    AppLang.hiLatn: 'Sab',
    AppLang.en: 'All',
    AppLang.mr: 'सर्व',
  },
  'records.rx': {
    AppLang.hi: 'पर्चे',
    AppLang.hiLatn: 'Parche',
    AppLang.en: 'Prescriptions',
    AppLang.mr: 'चिठ्ठ्या',
  },
  'records.reports': {
    AppLang.hi: 'रिपोर्ट',
    AppLang.hiLatn: 'Reports',
    AppLang.en: 'Reports',
    AppLang.mr: 'रिपोर्ट',
  },
  'family.title': {
    AppLang.hi: 'परिवार की मदद',
    AppLang.hiLatn: 'Parivaar ki madad',
    AppLang.en: 'Family help',
    AppLang.mr: 'कुटुंबाची मदत',
  },
  'family.invite': {
    AppLang.hi: 'परिवार के सदस्य को जोड़ें',
    AppLang.hiLatn: 'Parivaar ke sadasya ko jodein',
    AppLang.en: 'Invite a family member',
    AppLang.mr: 'कुटुंबातील सदस्याला जोडा',
  },
  'family.invite.what': {
    AppLang.hi: 'वे क्या देख सकें?',
    AppLang.hiLatn: 'Ve kya dekh sakein?',
    AppLang.en: 'What can they see?',
    AppLang.mr: 'ते काय पाहू शकतील?',
  },
  'family.perm.journey': {
    AppLang.hi: 'बाक़ी टेस्ट और कदम',
    AppLang.hiLatn: 'Baaki tests aur kadam',
    AppLang.en: 'Pending tests and steps',
    AppLang.mr: 'बाकी टेस्ट आणि पायऱ्या',
  },
  'family.perm.reminders': {
    AppLang.hi: 'रिमाइंडर',
    AppLang.hiLatn: 'Reminders',
    AppLang.en: 'Reminders',
    AppLang.mr: 'रिमाइंडर',
  },
  'family.perm.documents': {
    AppLang.hi: 'पर्चे और रिपोर्ट',
    AppLang.hiLatn: 'Parche aur reports',
    AppLang.en: 'Prescriptions and reports',
    AppLang.mr: 'चिठ्ठ्या आणि रिपोर्ट',
  },
  'family.makeCode': {
    AppLang.hi: 'कोड बनाएँ',
    AppLang.hiLatn: 'Code banayein',
    AppLang.en: 'Create code',
    AppLang.mr: 'कोड तयार करा',
  },
  'family.code': {
    AppLang.hi: 'यह कोड अपने परिवार के सदस्य को बताएँ',
    AppLang.hiLatn: 'Yeh code apne parivaar ke sadasya ko batayein',
    AppLang.en: 'Share this code with your family member',
    AppLang.mr: 'हा कोड कुटुंबातील सदस्याला सांगा',
  },
  'family.codeValid': {
    AppLang.hi: '24 घंटे तक चलेगा। वे सिर्फ़ देख सकेंगे, बदल नहीं सकेंगे।',
    AppLang.hiLatn:
        '24 ghante tak chalega. Ve sirf dekh sakenge, badal nahi sakenge.',
    AppLang.en: 'Valid for 24 hours. They can only view, not change anything.',
    AppLang.mr: '24 तास चालेल. ते फक्त पाहू शकतील, बदलू शकणार नाहीत.',
  },
  'family.myHelpers': {
    AppLang.hi: 'मेरी मदद करने वाले',
    AppLang.hiLatn: 'Meri madad karne wale',
    AppLang.en: 'People who help me',
    AppLang.mr: 'माझी मदत करणारे',
  },
  'family.iHelp': {
    AppLang.hi: 'मैं इनकी मदद करता/करती हूँ',
    AppLang.hiLatn: 'Main inki madad karta/karti hoon',
    AppLang.en: 'People I help',
    AppLang.mr: 'मी यांना मदत करतो/करते',
  },
  'family.pending': {
    AppLang.hi: 'कोड का इंतज़ार',
    AppLang.hiLatn: 'Code ka intezaar',
    AppLang.en: 'Waiting for code',
    AppLang.mr: 'कोडची वाट',
  },
  'family.revoke': {
    AppLang.hi: 'हटाएँ',
    AppLang.hiLatn: 'Hatayein',
    AppLang.en: 'Remove access',
    AppLang.mr: 'प्रवेश काढा',
  },
  'family.revoked': {
    AppLang.hi: 'पहुँच हटा दी',
    AppLang.hiLatn: 'Pahunch hata di',
    AppLang.en: 'Access removed',
    AppLang.mr: 'प्रवेश काढला',
  },
  'family.enterCode': {
    AppLang.hi: 'किसी की मदद करें: कोड डालें',
    AppLang.hiLatn: 'Kisi ki madad karein: code daalein',
    AppLang.en: 'Help someone: enter their code',
    AppLang.mr: 'कोणाची तरी मदत करा: कोड टाका',
  },
  'family.join': {
    AppLang.hi: 'जुड़ें',
    AppLang.hiLatn: 'Judein',
    AppLang.en: 'Join',
    AppLang.mr: 'जोडा',
  },
  'family.joined': {
    AppLang.hi: 'जुड़ गए',
    AppLang.hiLatn: 'Jud gaye',
    AppLang.en: 'Joined',
    AppLang.mr: 'जोडले',
  },
  'family.badCode': {
    AppLang.hi: 'कोड सही नहीं है या समय निकल गया।',
    AppLang.hiLatn: 'Code sahi nahi hai ya samay nikal gaya.',
    AppLang.en: 'That code is wrong or has expired.',
    AppLang.mr: 'कोड चुकीचा आहे किंवा वेळ संपली.',
  },
  'family.me': {
    AppLang.hi: 'मेरा',
    AppLang.hiLatn: 'Mera',
    AppLang.en: 'Mine',
    AppLang.mr: 'माझे',
  },
  'family.viewing': {
    AppLang.hi: 'आप देख रहे हैं (सिर्फ़ देखने के लिए):',
    AppLang.hiLatn: 'Aap dekh rahe hain (sirf dekhne ke liye):',
    AppLang.en: 'You are viewing (read-only):',
    AppLang.mr: 'तुम्ही पाहत आहात (फक्त पाहण्यासाठी):',
  },
  'family.someone': {
    AppLang.hi: 'परिवार का सदस्य',
    AppLang.hiLatn: 'Parivaar ka sadasya',
    AppLang.en: 'Family member',
    AppLang.mr: 'कुटुंबातील सदस्य',
  },
  'tab.reminders': {
    AppLang.hi: 'रिमाइंडर',
    AppLang.hiLatn: 'Reminder',
    AppLang.en: 'Reminders',
    AppLang.mr: 'रिमाइंडर',
  },
  'reminders.title': {
    AppLang.hi: 'रिमाइंडर',
    AppLang.hiLatn: 'Reminders',
    AppLang.en: 'Reminders',
    AppLang.mr: 'रिमाइंडर',
  },
  'reminders.upcoming': {
    AppLang.hi: 'आने वाले',
    AppLang.hiLatn: 'Aane wale',
    AppLang.en: 'Coming up',
    AppLang.mr: 'येणारे',
  },
  'reminders.past': {
    AppLang.hi: 'पिछले',
    AppLang.hiLatn: 'Pichhle',
    AppLang.en: 'Earlier',
    AppLang.mr: 'मागील',
  },
  'reminders.empty': {
    AppLang.hi:
        'कोई रिमाइंडर नहीं। किसी कदम के लिए रिमाइंडर लगाएँ या माइक से कहें "कल सुबह याद दिलाना"।',
    AppLang.hiLatn:
        'Koi reminder nahi. Kisi step ke liye reminder lagayein ya mic se kahein "kal subah yaad dilana".',
    AppLang.en:
        'No reminders yet. Add one for a step, or say "remind me tomorrow morning".',
    AppLang.mr:
        'कोणतेही रिमाइंडर नाहीत. एखाद्या टप्प्यासाठी रिमाइंडर लावा किंवा माइकवर सांगा "उद्या सकाळी आठवण करा".',
  },
  'reminders.add': {
    AppLang.hi: 'रिमाइंडर लगाएँ',
    AppLang.hiLatn: 'Reminder lagayein',
    AppLang.en: 'Add reminder',
    AppLang.mr: 'रिमाइंडर लावा',
  },
  'reminders.pick': {
    AppLang.hi: 'किसके लिए?',
    AppLang.hiLatn: 'Kiske liye?',
    AppLang.en: 'What is it for?',
    AppLang.mr: 'कशासाठी?',
  },
  'reminders.other': {
    AppLang.hi: 'कुछ और (खुद लिखें)',
    AppLang.hiLatn: 'Kuch aur (khud likhein)',
    AppLang.en: 'Something else (type it)',
    AppLang.mr: 'दुसरे काही (स्वतः लिहा)',
  },
  'reminders.titleHint': {
    AppLang.hi: 'जैसे: रिपोर्ट लेने जाना',
    AppLang.hiLatn: 'Jaise: report lene jaana',
    AppLang.en: 'e.g. Collect the report',
    AppLang.mr: 'उदा. रिपोर्ट घ्यायला जाणे',
  },
  'reminders.next': {
    AppLang.hi: 'अगला रिमाइंडर',
    AppLang.hiLatn: 'Agla reminder',
    AppLang.en: 'Next reminder',
    AppLang.mr: 'पुढचे रिमाइंडर',
  },
  'reminders.markDone': {
    AppLang.hi: 'हो गया',
    AppLang.hiLatn: 'Ho gaya',
    AppLang.en: 'Done',
    AppLang.mr: 'झाले',
  },
  'reminder.status.completed': {
    AppLang.hi: 'हो गया',
    AppLang.hiLatn: 'Ho gaya',
    AppLang.en: 'Done',
    AppLang.mr: 'झाले',
  },
  'reminder.status.cancelled': {
    AppLang.hi: 'रद्द',
    AppLang.hiLatn: 'Radd',
    AppLang.en: 'Cancelled',
    AppLang.mr: 'रद्द',
  },
  'reminder.status.missed': {
    AppLang.hi: 'छूट गया',
    AppLang.hiLatn: 'Chhoot gaya',
    AppLang.en: 'Missed',
    AppLang.mr: 'चुकले',
  },
  'reminder.status.permission_unavailable': {
    AppLang.hi: 'फ़ोन पर सूचना बंद',
    AppLang.hiLatn: 'Phone par soochna band',
    AppLang.en: 'Notifications off on this phone',
    AppLang.mr: 'फोनवर सूचना बंद',
  },
  'family.section': {
    AppLang.hi: 'परिवार की देखभाल',
    AppLang.hiLatn: 'Parivaar ki dekhbhaal',
    AppLang.en: 'Family care',
    AppLang.mr: 'कुटुंबाची काळजी',
  },
  'family.helpingTitle': {
    AppLang.hi: 'जिनकी आप मदद करते हैं',
    AppLang.hiLatn: 'Jinki aap madad karte hain',
    AppLang.en: 'People you help',
    AppLang.mr: 'ज्यांना तुम्ही मदत करता',
  },
  'family.noneHelping': {
    AppLang.hi:
        'अभी आप किसी की मदद नहीं कर रहे। परिवार से 6 अंकों का कोड लेकर नीचे डालें।',
    AppLang.hiLatn:
        'Abhi aap kisi ki madad nahi kar rahe. Parivaar se 6 ank ka code lekar neeche daalein.',
    AppLang.en:
        'You are not helping anyone yet. Ask your family member for their 6-digit code and enter it below.',
    AppLang.mr:
        'तुम्ही अजून कोणाला मदत करत नाही. कुटुंबातील व्यक्तीकडून 6 अंकी कोड घेऊन खाली टाका.',
  },
  'family.readOnly': {
    AppLang.hi: 'सिर्फ़ देख सकते हैं — उन्होंने यह आपके साथ साझा किया है',
    AppLang.hiLatn:
        'Sirf dekh sakte hain — unhone yeh aapke saath share kiya hai',
    AppLang.en: 'View only — shared with you by them',
    AppLang.mr: 'फक्त पाहू शकता — त्यांनी हे तुमच्याशी शेअर केले आहे',
  },
  'family.notShared': {
    AppLang.hi: 'आपके साथ साझा नहीं किया गया',
    AppLang.hiLatn: 'Aapke saath share nahi kiya gaya',
    AppLang.en: 'Not shared with you',
    AppLang.mr: 'तुमच्याशी शेअर केलेले नाही',
  },
  'family.pendingCount': {
    AppLang.hi: 'बाकी',
    AppLang.hiLatn: 'baaki',
    AppLang.en: 'pending',
    AppLang.mr: 'बाकी',
  },
  'family.overdue': {
    AppLang.hi: 'समय निकल गया',
    AppLang.hiLatn: 'Samay nikal gaya',
    AppLang.en: 'Overdue',
    AppLang.mr: 'वेळ उलटून गेली',
  },
  'family.manage': {
    AppLang.hi: 'आपकी मदद करने वाले',
    AppLang.hiLatn: 'Aapki madad karne wale',
    AppLang.en: 'Who helps you',
    AppLang.mr: 'तुम्हाला मदत करणारे',
  },
  'family.noSteps': {
    AppLang.hi: 'कोई कदम नहीं',
    AppLang.hiLatn: 'Koi step nahi',
    AppLang.en: 'No steps yet',
    AppLang.mr: 'कोणतेही टप्पे नाहीत',
  },
  'family.noDocs': {
    AppLang.hi: 'कोई दस्तावेज़ नहीं',
    AppLang.hiLatn: 'Koi document nahi',
    AppLang.en: 'No documents yet',
    AppLang.mr: 'कोणतेही दस्तऐवज नाहीत',
  },
  'family.docs': {
    AppLang.hi: 'पर्चे और रिपोर्ट',
    AppLang.hiLatn: 'Parche aur reports',
    AppLang.en: 'Prescriptions and reports',
    AppLang.mr: 'प्रिस्क्रिप्शन आणि रिपोर्ट',
  },
  'family.prescription': {
    AppLang.hi: 'पर्चा',
    AppLang.hiLatn: 'Parcha',
    AppLang.en: 'Prescription',
    AppLang.mr: 'प्रिस्क्रिप्शन',
  },
  'family.report': {
    AppLang.hi: 'रिपोर्ट',
    AppLang.hiLatn: 'Report',
    AppLang.en: 'Report',
    AppLang.mr: 'रिपोर्ट',
  },
  'notif.title': {
    AppLang.hi: 'सूचनाएँ',
    AppLang.hiLatn: 'Soochnayein',
    AppLang.en: 'Notifications',
    AppLang.mr: 'सूचना',
  },
  'notif.empty': {
    AppLang.hi: 'अभी कोई सूचना नहीं। सब ठीक है।',
    AppLang.hiLatn: 'Abhi koi soochna nahi. Sab theek hai.',
    AppLang.en: 'Nothing new right now.',
    AppLang.mr: 'आत्ता कोणतीही सूचना नाही.',
  },
  'notif.step_overdue': {
    AppLang.hi: 'समय निकल गया:',
    AppLang.hiLatn: 'Samay nikal gaya:',
    AppLang.en: 'Overdue:',
    AppLang.mr: 'वेळ उलटून गेली:',
  },
  'notif.step_due_soon': {
    AppLang.hi: 'जल्द करना है:',
    AppLang.hiLatn: 'Jaldi karna hai:',
    AppLang.en: 'Due soon:',
    AppLang.mr: 'लवकर करायचे:',
  },
  'notif.reminder_soon': {
    AppLang.hi: 'रिमाइंडर:',
    AppLang.hiLatn: 'Reminder:',
    AppLang.en: 'Reminder:',
    AppLang.mr: 'रिमाइंडर:',
  },
  'notif.reminder_missed': {
    AppLang.hi: 'छूटा रिमाइंडर:',
    AppLang.hiLatn: 'Chhoota reminder:',
    AppLang.en: 'Missed reminder:',
    AppLang.mr: 'चुकलेले रिमाइंडर:',
  },
  'notif.report_saved': {
    AppLang.hi: 'नई रिपोर्ट सेव हुई',
    AppLang.hiLatn: 'Nayi report save hui',
    AppLang.en: 'A new report was saved',
    AppLang.mr: 'नवीन रिपोर्ट सेव्ह झाली',
  },
  'notif.prescription_saved': {
    AppLang.hi: 'नया पर्चा सेव हुआ',
    AppLang.hiLatn: 'Naya parcha save hua',
    AppLang.en: 'A new prescription was saved',
    AppLang.mr: 'नवीन प्रिस्क्रिप्शन सेव्ह झाले',
  },
  'notif.awaiting_confirm': {
    AppLang.hi: 'आपकी "हाँ" का इंतज़ार — सेव करने से पहले पुष्टि करें',
    AppLang.hiLatn:
        'Aapki "haan" ka intezaar — save karne se pehle confirm karein',
    AppLang.en: 'Waiting for your "yes" before saving',
    AppLang.mr: 'तुमच्या "हो" ची वाट — सेव्ह करण्यापूर्वी खात्री करा',
  },
  'notif.helper_joined': {
    AppLang.hi: 'परिवार से जुड़े:',
    AppLang.hiLatn: 'Parivaar se jude:',
    AppLang.en: 'Joined as your family helper:',
    AppLang.mr: 'कुटुंबातून जोडले:',
  },
  'notif.family_step_overdue': {
    AppLang.hi: 'समय निकल गया',
    AppLang.hiLatn: 'Samay nikal gaya',
    AppLang.en: 'overdue',
    AppLang.mr: 'वेळ उलटून गेली',
  },
  'notif.family_step_due_soon': {
    AppLang.hi: 'जल्द करना है',
    AppLang.hiLatn: 'Jaldi karna hai',
    AppLang.en: 'due soon',
    AppLang.mr: 'लवकर करायचे',
  },
};

String tr(AppLang lang, String key) =>
    _s[key]?[lang] ?? _s[key]?[AppLang.en] ?? key;
