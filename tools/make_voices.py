"""Voices: every say()/bark() line in the story. Qwen3-TTS designs one voice for each character from a description, then speaks all
of that character's lines with it.

In the Python that has qwen-tts and a graphics card:
  make_voices.py design <VoiceDesign model> <work dir>          one sample per character, in work/ref
  make_voices.py speak <Base model> <work dir>                  raw lines, in work/raw; run again after deleting any to redo them
  make_voices.py check <whisper model> <work dir>               listens to every line, and removes those that say something else
In any Python with kokoro-onnx (only its pronouncing dictionary is used) and soundfile:
  make_voices.py finish <kokoro.onnx> <voices.bin> <work dir> <game/assets/voice>
"""
import hashlib
import json
import re
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "game" / "scripts"
VOICE = ROOT / "game" / "assets" / "voice"

# who: (how the voice is described to the designer, what it says as its sample, pitch, treatment)
CAST = {
    "matthias": ("A weary man in his late forties with a low, gravelly baritone and a slight British accent. A former soldier and a widower. He speaks slowly, close to the microphone, restrained, tired, with grief underneath. Natural film acting, not a narrator.", "I came home in the snow, and there was a light in the window. I stood outside for a long time. I did not know what I would say to her.", 1.0, ""),
    "liesl": ("An eight year old girl with a clear, small, honest voice and a slight British accent. Curious and a little brave, a natural child actor, never cartoonish.", "Papa, are you awake? I heard something on the roof again. I am not frightened. I only wanted to tell you, that is all.", 1.0, ""),
    "benedikt": ("A kindly old priest in his seventies with a warm, soft, breathy tenor and a refined British accent. Gentle, patient, fatherly, with small smiles in the voice. Natural film acting.", "Sit down by the fire, my son. You have walked a long way in the dark. There is bread, and there is time. Tell me what you have seen.", .90, ""),
    "stranger": ("", "", .88, "dream"),
    "saint": ("", "", .82, "holy"),
    "hanne": ("A dry, blunt woman in her fifties with a low, slightly hoarse alto voice and a northern English accent. A village healer who has seen too much. Unsentimental and tired, but caring underneath. Natural film acting.", "Hold still. It will hurt, and then it will hurt less. I have sewn up better men than you, and most of them complained more.", 1.0, ""),
    "korbinian": ("A big, burly blacksmith in his fifties with a deep, rough, booming bass voice and a gruff rural English accent. Warm-hearted and blunt, with rumbling humour. Natural film acting.", "Thirty winters I have stood at this forge, and it has never once been warm enough. Hand me that hammer. No, the heavy one. The heavy one.", 1.0, ""),
    "voss": ("A nervous, smooth town mayor in his fifties with a nasal, educated British accent. Speaks politely and a little too quickly, frightened beneath the manners. Natural film acting.", "I assure you, everything has been done that can be done. We have rules here, and we have always had them. Please, lower your voice.", 1.0, ""),
    "reiss": ("A charming, dangerous mercenary captain in his sixties with a dry, smoky baritone and a cultured accent. Amused, unhurried, cruelly friendly. Natural film acting.", "You and I are the last honest men in this valley, my friend. I tell people exactly what I am going to do to them. And then I do it.", 1.0, ""),
    "ottilie": ("A lively innkeeper in her thirties with a bright, earthy mezzo voice and a warm Irish-tinged accent. Quick, sharp-tongued, worried. Natural film acting.", "If you are coming in, then wipe your boots, and if you are bringing bad news, then at least shut the door behind it. There is soup.", 1.0, ""),
    "veit": ("A very old gravedigger, past eighty, with a thin, cracked, wheezing voice and a rural English accent. He mumbles slightly, and pauses for breath. Wry and sad. Natural film acting.", "I have dug for everyone in this valley. The good ones, and the other ones. The ground does not mind. It takes the same spade.", 1.0, ""),
    "perchta": ("An ageless, regal woman with a cold, velvety, whispering contralto. Slow, hypnotic, beautiful and threatening. Every word is placed like a knife on a table. Natural film acting.", "Come closer, little one, and let me see your hands. Have they been idle? I always know. I have such a long table, and so many empty chairs.", 1.0, "ice"),
    "krampus": ("An enormous, ancient, sorrowful man with an extremely deep, slow, rumbling bass voice, hoarse from disuse. Heavy breath between phrases. Menacing at first, but tired and full of grief. Natural film acting.", "I have walked this mountain for two hundred winters. I remember every one of them. Turn around, little man. Go home, while you still have one.", .86, "beast"),
    "marta": ("A gentle woman in her forties, badly hurt, with a weak, breathy, trembling voice and a rural English accent. Confused and tender, as if waking from a long dream. Natural film acting.", "Is somebody there? I left the bread in the oven. I must have been gone such a long while. Is it still snowing outside?", 1.0, ""),
    "man_1": ("An adult man, a farmer of thirty, with a medium-low, masculine baritone voice and a rural English accent. Tense, worried, a little out of breath, speaking quietly. Natural film acting.", "I saw it by the fence, I swear to you. It stood there and it looked at the house. My brother went out with a lamp, and he did not come back.", 1.0, ""),
    "man_2": ("A gruff old villager in his seventies with a dry, creaking voice and a rural English accent. Bitter and resigned. Natural film acting.", "We used to be forty houses. Now count the chimneys that smoke. Go on, count them. It will not take you long.", 1.0, ""),
    "woman_1": ("A terrified young village woman with a clear, urgent soprano voice and a rural English accent, calling out over a noise. Natural film acting.", "Get the children inside! Leave it, leave everything, just get them inside and bar the door! They are coming up the lane!", 1.0, ""),
    "child_1": ("A seven year old boy with a husky, matter-of-fact little voice and a slight British accent. A natural child actor, never cartoonish.", "I had a dog, but he was old. We are not allowed to go outside when it is dark. I know a place where you can see the whole valley.", 1.0, ""),
    "child_2": ("A tiny five year old girl with a soft, high, slightly lisping voice and a slight British accent. Shy and serious. A natural child actor, never cartoonish.", "My mama makes the soup. I can count to twenty, but I always forget the one after twelve. Are you a soldier? You smell like a horse.", 1.0, ""),
    "child_3": ("A fierce eleven year old girl with a strong, slightly rough voice and a British accent. Protective, stubborn, afraid but hiding it. A natural child actor, never cartoonish.", "Do not touch him! He is with me, and he is only little. If you want to come past, then you have to talk to me first.", 1.0, ""),
    "carver": ("An old man in his sixties, a woodcarver, with a dry, reedy, low male voice and a slight rural accent. Quietly delighted and unhinged, lingering on words, almost whispering, never shouting. Natural film acting.", "Look at the grain, look at it! You must never hurry the wood. It tells you whose face it wants to be. And then, you only have to find him.", 1.0, ""),
    "ruprecht": ("A huge man with a slow, flat, very deep voice, dull and obedient, humming with menace, like a child in the body of a giant. Hollow and muffled. Natural film acting.", "I count them when I put them in. I count them when I take them out. The number is always right. He says that I am good. He says that I am very good.", .92, "mask"),
    "jost": ("A quiet young man of about twenty with a soft, fragile, bewildered voice and a slight British accent, close to tears, like someone who has not spoken as himself for years. Natural film acting.", "I do not know how long I was asleep. There was a cart, and there was a man who sang. I think that he was my father. I cannot see his face.", 1.0, ""),
    "agnes": ("A plain-spoken, steady woman of twenty-five with a warm, low, unafraid voice and a slight British accent. Natural film acting.", "I am not going to run. I have been running since the morning, and I have lost a shoe. If you are going to do it, then do it. If not, then help me up.", 1.0, ""),
    "soldier": ("", "", .97, "rough"),
    "trooper": ("A coarse, shouting soldier in his thirties with a harsh, hoarse voice and a working-class English accent, yelling across a battlefield. Natural film acting.", "Hold the line, you dogs! Nobody gets out through this street! I want that gate open before the bells ring again!", 1.0, ""),
    "brine": ("A faint, distant seven year old boy with a pale, whispering, sorrowful voice and a slight British accent. Very still and very slow. A natural child actor, never cartoonish.", "It is dark in here, and it is always cold. We used to be three. Sometimes somebody comes down the stairs, and then they go away again.", 1.0, "dream"),
    "percht": ("A hoarse, confused man in his forties speaking from inside a wooden mask, a low strained whisper, in pain, half awake. Natural film acting.", "Somebody is in the way. I was going somewhere. I had a name when I came up here. I had it with me. Where did I put it?", .94, "mask"),
    "huntsman": ("A dead nobleman of the old wars, about sixty, with a grand, hollow, ringing bass-baritone and an aristocratic British accent. Amused, proud, weary of riding, like a king calling across a frozen moor. Natural film acting, not a narrator.", "I have ridden down kings on this moor, and they all said the same thing. They said, not yet. Tell me, woodcutter, what is it that you will say?", .93, "holy"),
    "anselm": ("A timid monk in his forties with a dry, light, trembling tenor voice and an educated British accent. Whispering, exact, ashamed, as if he were reading out his own sentence. Natural film acting.", "I kept the accounts for him. I was very careful with the figures. I never once wrote down what it was that we were counting.", 1.0, ""),
    "cellarer": ("An enormously fat, jovial monk in his fifties with a rich, wet, plummy bass voice and a hearty British accent. A greedy host, delighted with his table, smacking his lips, with menace under the laughter. Natural film acting.", "Come in, come in, there is always room for one more! Sit down, my dear fellow. You have hardly touched your plate, and there are nine more courses to come!", .95, ""),
    "walburga": ("A very old midwife, past eighty, with a thin, warm, cracked alto voice and a northern English accent. Practical, wry and tender, short of breath, drifting in and out. Natural film acting.", "Push, girl, and do not look at the door, he is no use to you now. There. There she is. Ten fingers, I have counted them. Somebody put the kettle on.", 1.0, ""),
    "smuggler": ("A thin man in his forties with a hushed, hoarse, half-whispering tenor and a rough London accent. Quick, wry and secretive, speaking close to the ear, amused by the danger. Natural film acting.", "Keep walking, do not look at me. What you want is under my left arm, and the watchman is having his soup.", 1.0, ""),
    "peddler": ("A wiry travelling peddler in his fifties with a quick, bright, slightly hoarse tenor and a Welsh accent. Sly, good-humoured and talkative, always half selling something, tired under the cheer. Natural film acting.", "Come closer, it costs nothing to look. The looking is free, the breathing is free, and after that we talk like honest men.", 1.0, ""),
    "kunz": ("A stout miller in his fifties with a husky, flour-dry baritone and a rural West Country English accent. Slow, plain, holding himself together. Natural film acting.", "The wheel goes round and round, and nobody is feeding it. I lie awake and I listen, and I tell my wife that it is only the wind.", 1, ""),
    "rosa": ("A big-hearted, tired innkeeper in her late forties with a full, throaty contralto and a warm Yorkshire accent. Ironic, generous, quick. Natural film acting.", "There are four to a bed and two under the stairs, and somebody has brought a goat. Wipe your feet, love, and mind the goat.", 1, ""),
    "lorenz": ("A wealthy, careful merchant in his late fifties with a dry, measured, educated tenor and a slight Scottish accent. Precise and guarded. Natural film acting.", "I count everything twice. It is not that I do not trust people. It is that I have been a merchant for thirty years.", 1, ""),
    "gretl": ("A tiny, very old woman of almost ninety with a light, quavering, musical voice and a soft rural Irish accent. Sweet, dreamy, sharper than she seems. Natural film acting.", "I was the prettiest girl on the whole moor, you know. There were only two of us, but still. It counts, my dear, it counts.", 1, ""),
    "ambros": ("A scholarly old monk in his seventies with a thin, silvery, precise voice and a refined British accent. Calm, ironic, quietly brave, speaking softly as in a library. Natural film acting.", "One must be exact with the dead. They cannot correct us. I have always felt that it obliges one to be polite, and to check the spelling.", 1, ""),
    "barbara": ("A tall, brisk bath-keeper in her forties with a clear, cool mezzo voice and a Welsh accent. Direct, efficient, dryly kind, like an army nurse. Natural film acting.", "Put your hand in the water and tell me when you can feel it. No, do not be brave. Brave people lose their fingers, and I sweep them up.", 1, ""),
    "dorn": ("A stiff old fortress captain in his sixties with a hard, clipped, parade-ground baritone and a military British accent, exhausted underneath. Natural film acting.", "We have bread for nine days and powder for one. Nobody has given me an order since the spring. So I am keeping the last one I was given.", 1, ""),
    "ilse": ("A young innkeeper of about thirty with a smooth, low, amused voice and a London accent. Curious, restless, a good storyteller. Natural film acting.", "Everybody who goes south stops here, and everybody who comes back stops here too. You would be surprised how different those two lists are.", 1, ""),
    "matz": ("A cheerful, loud bell-founder of about forty with a bright, ringing baritone and a Liverpool accent. Enthusiastic, slightly deaf, speaking a little too loudly. Natural film acting.", "What? Speak up, I have had my head in a bell since Tuesday! She cracked twice, the darling, but I think the third time she means it!", 1, ""),
    "traudl": ("A hard-working mine forewoman in her fifties with a rough, smoky, low voice and a Geordie accent. Sober, blunt, unafraid of the dark. Natural film acting.", "You do not whistle down here and you do not say goodbye. You say, see you above. And then you count them when they come up.", 1, ""),
    "urban": ("A lonely old shepherd in his seventies with a soft, slow, woolly bass voice and a Scottish Highland accent. Gentle, pauses often, talks as if to animals. Natural film acting.", "They know me by my cough. If I cough in the morning they all look up, all of them, the same way. It is good company, sheep.", 1, ""),
    "zenta": ("A tough mountain guide in her early thirties with a firm, clear, slightly hoarse alto voice and a Northern Irish accent. Few words, controlled grief. Natural film acting.", "Walk where I walk, stop when I stop. If I am gone, look at the rope and not at the hole. Did you understand that? Then say it back to me.", 1, ""),
    "severin": ("A very old farmer near ninety with a deep, warm, worn-out bass voice and a rural Devon accent. Serene, smiling, slightly deaf, at peace. Natural film acting.", "I put out the bowl, and I put out the spoon. The cat looks at me as if I were an old fool. Well, the cat has been wrong before.", 1, ""),
    "franzi": ("A bright, bossy nine year old girl with a clear, quick, slightly nasal voice and a Scottish accent. Very serious about everything. A natural child actor, never cartoonish.", "You have to knock three times or he gets frightened. I made that rule. I also made the rule about the soup, but nobody keeps it.", 1, ""),
    "jakob": ("A weather-beaten old hunter in his late sixties with a gravelly, quiet tenor and a rural Norfolk accent. Patient, wry, speaks low as if an animal might hear. Natural film acting.", "Stand still long enough, and the wood forgets that you are there. The trick is not to forget it yourself. That is how my brother went.", 1, ""),
    "hound": ("Something very old that is not used to words, neither man nor woman, with a low, hoarse, breathy whisper and long pauses. Quite calm and without malice, telling a plain fact. Natural film acting, not a narrator.", "We hear everything that you say in front of us. We never answer. It is only on this one night that we are asked.", .92, "dream"),
    "burgher": ("A plump, talkative town merchant in his late forties with a round, fruity baritone and a jovial Yorkshire accent. Fussy, friendly, easily worried. Natural film acting.", "Come in, come in, you are letting the cold in and the profit out! Now, what can I do for you? You look like a man who knows what things are worth.", 1., ""),
    "youth": ("A lanky lad of seventeen with a light, cracking tenor voice and a Newcastle accent. Eager, cheeky, a little breathless. Natural film acting.", "I was only gone for a minute, I swear. Well, maybe two. There was a dog, you see, and it had somebody's hat, and I thought, that is worth a look.", 1., ""),
    "maid": ("A lively young woman of twenty-two with a bright, warm, laughing mezzo voice and a soft West Country English accent. Quick, open, tender underneath. Natural film acting.", "You should have seen his face! He stood there with the goose under his arm, and he said good morning to the wrong sister. I laughed until I had to sit down.", 1., ""),
    "granny": ("A tiny, kind old woman past eighty with a soft, creaky, high alto voice and a rural Lancashire accent. Slow, twinkling, motherly. Natural film acting.", "Sit down here beside me, love, there is room. I have buried two husbands and a goat, and I still bake on Saturdays. So do not tell me that it is all over.", 1., ""),
    "caspar": ("A tired deserter in his thirties with a hoarse, level tenor and an East Midlands English accent. Wary, dry, decent underneath. Natural film acting.", "We walked for nine days, and on the tenth we stopped being soldiers. Nobody gave an order. We only stopped.", 1.0, ""),
    "vroni": ("An angry, clever woman of about thirty-five with a dark, husky alto voice and an Irish accent. Mocking at first, shaken underneath. Natural film acting.", "They wrote it all down in such a beautiful hand. You could not read it without crying, it was so neat, and it was all lies.", 1.0, ""),
    "gori": ("A stubborn poacher in his fifties with a low, rasping, quiet voice and a rural Welsh accent. Slow, bitter, proud. Natural film acting.", "The forest does not belong to him because he has a paper. I was born under that tree. Ask it, it will tell you.", 1.0, ""),
    "pater": ("A shabby swindler in his sixties with an oily, singsong, trembling baritone and an educated British accent. Smooth like a preacher, then suddenly small and ashamed. Natural film acting.", "Blessings, blessings, my dear people, and only two pennies for each door. It is not much, is it, for a quiet night?", 1.0, ""),
    "schinder": ("A soft-spoken, polite, chilling man in his forties with a light, pleasant, toneless voice and a slight Cornish accent. Never raises it. Natural film acting.", "Sit down, sit down, the soup is hot. You have come a long way, and nobody knows that you are here. That is what I like about the winter.", 1.0, ""),
    "wolf": ("A brutal, weary old sergeant of fifty with a deep, gravelly bass voice and a Glaswegian accent. Amused, blunt, with something broken in it. Natural film acting.", "I have buried better officers than the one who sent me here. Some of them had even died first. Drink up, comrade, it is a long road.", 1.0, ""),
    "beak": ("", "", .86, "crone"),
}
# The same throat under another mask
SAME = {"beak": "walburga", "stranger": "benedikt", "saint": "benedikt", "soldier": "matthias"}
CRONE = ("That was the face I wear for guests.",)


def lines():
    """Everything said through say() or bark(), and the lines handed over in lists: ["agnes", "She is eleven weeks old."]"""
    out = {}
    for f in sorted(SCRIPTS.rglob("*.gd")):
        for call, who, text in re.findall(r'(\bsay\(|\bbark\(|\[)"(\w+)",\s*"((?:[^"\\]|\\.)*)"', f.read_text(encoding="utf8")):
            if call == "[" and (who not in CAST or text[-1:] not in tuple(".!?")):
                continue
            out[who + "_" + hashlib.md5((who + text).encode()).hexdigest()[:10]] = (who, text)
    return out


def spoken():
    """What the game already has. Only new lines are recorded; to record one again, delete its .ogg."""
    f = VOICE / "index.json"
    return {k: v for k, v in json.loads(f.read_text()).items() if (VOICE / f"{k}.ogg").exists()} if f.exists() else {}


def resample(a, k):
    n = int(len(a) / k)
    return np.interp(np.arange(n) * k, np.arange(len(a)), a)


def low(a, hz, sr, order=2):
    f = np.fft.rfftfreq(len(a), 1 / sr)
    return np.fft.irfft(np.fft.rfft(a) / np.sqrt(1 + (f / hz) ** (2 * order)), len(a))


def high(a, hz, sr, order=2):
    return a - low(a, hz, sr, order)


def room(a, sr, secs, mix, dark=3500):
    rng = np.random.default_rng(4)
    t = np.arange(int(sr * secs)) / sr
    ir = low(rng.normal(size=len(t)) * np.exp(-t * 5.5 / secs), dark, sr)
    ir /= np.sqrt((ir ** 2).sum())
    a = np.concatenate([a, np.zeros(int(sr * secs * .6))])
    wet = np.fft.irfft(np.fft.rfft(a, 2 * len(a)) * np.fft.rfft(ir, 2 * len(a)))[:len(a)]
    return a * (1 - mix * .4) + wet * mix


def treat(a, sr, how):
    t = np.arange(len(a)) / sr
    if how == "rough":
        a = a + .35 * high(np.tanh(low(a, 900, sr) * 9) * .12, 150, sr)
    elif how == "cracked":
        wob = np.cumsum(1 + .012 * np.sin(t * 2 * np.pi * 6.1) + .006 * np.sin(t * 2 * np.pi * 9.7))
        a = np.interp(wob, np.arange(len(a)), a) * (1 + .10 * np.sin(t * 2 * np.pi * 7.1))
    elif how == "dream":
        a = room(low(a, 4200, sr), sr, 1.8, .55)
    elif how == "holy":
        shift = np.interp(np.arange(len(a)) - 420 - 60 * np.sin(t * 3), np.arange(len(a)), a)
        a = room(a + .45 * shift, sr, 2.2, .42, 5000)
    elif how == "ice":
        a = room(a + .3 * high(a, 2600, sr), sr, 1.3, .30, 7500)
    elif how == "crone":
        g = np.sign(np.sin(t * 2 * np.pi * 46)) * .5 + .5
        a = room(a * (.65 + .35 * low(g, 300, sr)) + .4 * np.tanh(a * 6) * .15, sr, 1.0, .25, 5000)
    elif how == "beast":
        sub = np.sin(np.cumsum(np.full(len(a), 2 * np.pi * 38 / sr)))
        env = low(np.abs(a), 18, sr)
        a = a + .55 * env * sub * 2 + .30 * low(np.tanh(a * 8) * .16, 1400, sr) + .35 * np.interp(np.arange(len(a)) - 300, np.arange(len(a)), a)
        a = room(a, sr, 1.1, .22, 2400)
    elif how == "mask":
        a = room(low(a, 1500, sr, 3) + .15 * a, sr, .35, .4, 1800)
    return a


VOWEL = {**dict.fromkeys("ɑaɐʌæɒAIW", "a"), **dict.fromkeys("eɛɜəᵊ", "e"), **dict.fromkeys("iɪj", "i"), **dict.fromkeys("oɔOQ", "o"), **dict.fromkeys("uʊwY", "u")}
CONS = {**dict.fromkeys("pbm", "p"), **dict.fromkeys("fv", "f"), **dict.fromkeys("szʃʒʤʧ", "s"), **dict.fromkeys("tdnlɾðθkɡŋɹrh", "d")}


def mouth(ph, a, sr):
    """Lip shapes at 20 per second: phonemes laid over the spoken part, closed where the voice is silent."""
    seq = []
    for c in ph:
        if c in VOWEL:
            seq.append((VOWEL[c], 1.5))
        elif c == "ː" and seq:
            seq[-1] = (seq[-1][0], seq[-1][1] + .8)
        elif c in CONS:
            seq.append((CONS[c], .75))
    n = int(np.ceil(len(a) / sr * 20))
    env = np.array([np.sqrt((a[int(i * sr / 20):int((i + 1) * sr / 20)] ** 2).mean()) for i in range(n)])
    on = env > max(env.max() * .07, 1e-4)
    if not seq or not on.any():
        return "-" * n
    edges = np.cumsum([d for _, d in seq])
    k, out, total = 0, "", on.sum()
    for i in range(n):
        if on[i]:
            out += seq[min(int(np.searchsorted(edges, (k + .5) / total * edges[-1])), len(seq) - 1)][0]
            k += 1
        else:
            out += "-"
    return out


def model(path):
    import torch
    from qwen_tts import Qwen3TTSModel
    torch.manual_seed(1648)
    torch.cuda.set_per_process_memory_fraction(.8)  # past this Windows starts swapping to main memory and everything crawls
    return Qwen3TTSModel.from_pretrained(path, device_map="cuda:0", dtype=torch.bfloat16, attn_implementation="sdpa")


def design(path, work):
    import soundfile as sf
    m = model(path)
    (work / "ref").mkdir(parents=True, exist_ok=True)
    todo = [(w, c) for w, c in CAST.items() if c[0] and not (work / "ref" / f"{w}.wav").exists()]
    for i in range(0, len(todo), 4):
        part = todo[i:i + 4]
        out, sr = m.generate_voice_design(text=[c[1] for _, c in part], instruct=[c[0] for _, c in part], language=["English"] * len(part))
        for (w, _), a in zip(part, out):
            sf.write(work / "ref" / f"{w}.wav", a, sr)
            print("DESIGNED", w, round(len(a) / sr, 1), "s", flush=True)


def speak(path, work, size=20):
    import soundfile as sf
    import torch
    m = model(path)
    # Turning codes into sound takes far more memory than speaking, so the batch is unpacked one line at a time
    codec = m.model.speech_tokenizer
    whole = codec.decode
    def one_by_one(items):
        out = [whole([i]) for i in items]
        return [w for ws, _ in out for w in ws], out[0][1]
    codec.decode = one_by_one
    raw = work / "raw"
    raw.mkdir(parents=True, exist_ok=True)
    by, done = {}, spoken()
    for key, (who, text) in sorted(lines().items(), key=lambda q: len(q[1][1])):
        if key not in done and not (raw / f"{key}.wav").exists():
            by.setdefault(SAME.get(who, who), []).append((key, text))
    for who, part in by.items():
        prompt = m.create_voice_clone_prompt(ref_audio=str(work / "ref" / f"{who}.wav"), ref_text=CAST[who][1])
        for i in range(0, len(part), size):
            p = part[i:i + size]
            out, sr = m.generate_voice_clone(text=[t for _, t in p], language=["English"] * len(p), voice_clone_prompt=prompt * len(p), max_new_tokens=60 + max(len(t) for _, t in p) * 2)
            for (key, _), a in zip(p, out):
                sf.write(raw / f"{key}.wav", a, sr)
            torch.cuda.empty_cache()
        print("SPOKEN", who, len(part), flush=True)


def words(s):
    return re.sub(r"[^a-z ]", "", s.lower().replace("-", " ")).split()


def check(path, work):
    """Names come out in many spellings, so a line passes when most of its words and its length are right."""
    import difflib
    import soundfile as sf
    import torch
    from transformers import pipeline
    asr = pipeline("automatic-speech-recognition", model=path, device=0, dtype=torch.float16)
    done = spoken()
    have = [(k, w, t) for k, (w, t) in lines().items() if k not in done and (work / "raw" / f"{k}.wav").exists()]
    def audio():
        for k, _, _ in have:
            a, sr = sf.read(work / "raw" / f"{k}.wav", dtype="float32")
            yield {"raw": np.interp(np.arange(0, len(a), sr / 16000), np.arange(len(a)), a).astype("f4"), "sampling_rate": 16000}
    bad = 0
    for (k, who, text), r in zip(have, asr(audio(), batch_size=16)):
        a, sr = sf.read(work / "raw" / f"{k}.wav")
        like = difflib.SequenceMatcher(None, "".join(words(text)), "".join(words(r["text"]))).ratio()
        pace = len(text) / (len(a) / sr)
        numbers = re.search(r"\d", r["text"])  # it writes them as figures
        if like < (.80 if len(text) > 25 else .6) and not numbers or pace < 4.5 and len(text) > 14 or pace > 26:
            bad += 1
            print(f"BAD {k} {like:.2f} {pace:.0f}/s | {text} | {r['text'].strip()}")
            (work / "raw" / f"{k}.wav").unlink()
    print("CHECKED", len(have), "BAD", bad)


def finish(onnx, voices, work, out):
    import soundfile as sf
    from kokoro_onnx import Kokoro
    k = Kokoro(onnx, voices)
    out.mkdir(exist_ok=True)
    data = spoken()
    for key, (who, text) in lines().items():
        src = work / "raw" / f"{key}.wav"
        if key in data or not src.exists():
            continue
        a, sr = sf.read(src)
        _, _, pitch, how = CAST[who]
        if text in CRONE:
            pitch, how = .86, "crone"
        a = high(resample(np.asarray(a, float), pitch), 60, sr)
        quiet = np.flatnonzero(np.abs(a) > np.abs(a).max() * .03)
        a = a[max(quiet[0] - 600, 0):quiet[-1] + 2400]
        a[-1200:] *= np.linspace(1, 0, 1200)
        shapes = mouth(k.tokenizer.phonemize(text, "en-gb"), a, sr)
        a = treat(a, sr, how)
        loud = np.sqrt((a[np.abs(a) > np.abs(a).max() * .05] ** 2).mean())
        a = np.tanh(a * (.12 / loud) * 1.1) / 1.1
        a *= min(1, .93 / np.abs(a).max())
        sf.write(out / f"{key}.ogg", a.astype("f4"), sr, format="OGG", subtype="VORBIS")
        data[key] = {"len": round(len(a) / sr, 2), "v": shapes}
    have = lines()
    data = {i: data[i] for i in have if i in data}
    print("INDEX", len(data), "of", len(have), "lines,", round(sum(d["len"] for d in data.values()) / 60, 1), "minutes; missing", [i for i in have if i not in data][:5])
    (out / "index.json").write_text(json.dumps(data))


if __name__ == "__main__":
    sys.path[:0] = [p for p in (str(ROOT / ".tools" / "tts310"),) if sys.argv[1] == "finish" and Path(p).exists()]
    {"design": design, "speak": speak, "check": check, "finish": finish}[sys.argv[1]](*[Path(p) if i or sys.argv[1] == "finish" and i > 1 else p for i, p in enumerate(sys.argv[2:])])
