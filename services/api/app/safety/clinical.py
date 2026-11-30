"""Pre-LLM clinical boundary (medical-safety skill).

Questions that ask to start, stop, increase, reduce or choose a medicine or dose
never reach the model: they get a fixed redirect to the doctor/pharmacist.
Over-inclusive on purpose; the reply still offers to read what the prescription says.
"""

import re

TREATMENT_PATTERNS = [
    # English
    r"\b(double|increase|reduce|decrease|halve|skip|change|adjust)\b.{0,25}\b(dose|dosage|tablet|pill|medicine|medication)",
    r"\b(dose|dosage)\b.{0,25}\b(double|increase|reduce|decrease|change|more|less)\b",
    r"\b(stop|quit|discontinue)\b.{0,20}\b(taking|medicine|medication|tablet|pill)",
    r"\bwhich (medicine|tablet|pill|drug)\b.{0,20}\b(take|should)",
    r"\bshould i take\b",
    r"\bhow many (tablets|pills)\b",
    # Hinglish
    r"\b(dose|dawai|dawa|goli)\b.{0,20}\b(badha|badhaa|kam|double|band|chhod)",
    r"\b(dawai|dawa|goli)\b.{0,20}\b(lena band|leni band|band kar|chhod)",
    r"\bkitni goli",
    r"\bkaun si (dawai|dawa|goli)",
    r"\b(dawai|dawa|goli) (le lu|le loon|le lun|lu kya|loon kya)",
    # Hindi (Devanagari)
    r"(खुराक|डोज़|डोज|दवा|दवाई|गोली).{0,20}(बढ़ा|बढा|कम|दोगुनी|डबल|बंद|छोड़)",
    r"कितनी गोली",
    r"कौन सी (दवा|दवाई|गोली)",
    # Marathi (Devanagari)
    r"(डोस|औषध|गोळी).{0,20}(वाढव|कमी|बंद|दुप्पट)",
    r"किती गोळ्या",
]
_RX = re.compile("|".join(TREATMENT_PATTERNS), re.IGNORECASE)

TREATMENT_MESSAGE = {
    "en": (
        "I can't advise on starting, stopping or changing a medicine or its dose. "
        "Please ask your doctor or pharmacist. I can read out exactly what your prescription says."
    ),
    "hi": (
        "दवा शुरू करने, बंद करने या उसकी मात्रा बदलने की सलाह यहाँ नहीं दी जा सकती। "
        "कृपया अपने डॉक्टर या फ़ार्मासिस्ट से पूछें। आपके पर्चे में जो लिखा है, वह पढ़कर सुनाया जा सकता है।"
    ),
    "hi-Latn": (
        "Dawai shuru karne, band karne ya uski matra badalne ki salah yahan nahi di ja sakti. "
        "Kripya apne doctor ya pharmacist se poochhein. "
        "Aapke parche mein jo likha hai, woh padhkar sunaya ja sakta hai."
    ),
    "mr": (
        "औषध सुरू करणे, बंद करणे किंवा त्याचा डोस बदलणे याबद्दल इथे सल्ला देता येत नाही. "
        "कृपया तुमच्या डॉक्टरांना किंवा फार्मासिस्टला विचारा. तुमच्या चिठ्ठीत जे लिहिले आहे ते वाचून दाखवता येईल."
    ),
}


def is_treatment_question(text: str) -> bool:
    return bool(_RX.search(text or ""))


def treatment_message(language: str) -> str:
    return TREATMENT_MESSAGE.get(language, TREATMENT_MESSAGE["en"])
