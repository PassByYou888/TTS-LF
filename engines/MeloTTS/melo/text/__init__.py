from .symbols import *


_symbol_to_id = {s: i for i, s in enumerate(symbols)}


def cleaned_text_to_sequence(cleaned_text, tones, language, symbol_to_id=None):
    """Converts a string of text to a sequence of IDs corresponding to the symbols in the text.
    Args:
      text: string to convert to a sequence
    Returns:
      List of integers corresponding to the symbols in the text
    """
    symbol_to_id_map = symbol_to_id if symbol_to_id else _symbol_to_id
    phones = [symbol_to_id_map[symbol] for symbol in cleaned_text]
    tone_start = language_tone_start_map[language]
    tones = [i + tone_start for i in tones]
    lang_id = language_id_map[language]
    lang_ids = [lang_id for i in phones]
    return phones, tones, lang_ids


def get_bert(norm_text, word2ph, language, device):
    # 本地精简：只按需导入当前语言用到的 BERT 模块（避免 Windows 无日/韩/法/西依赖时报错）
    if language == 'ZH':
        from .chinese_bert import get_bert_feature as fn
    elif language == 'EN':
        from .english_bert import get_bert_feature as fn
    elif language == 'ZH_MIX_EN':
        from .chinese_mix import get_bert_feature as fn
    else:
        raise ValueError('language not enabled in local test: ' + str(language))
    return fn(norm_text, word2ph, device)
