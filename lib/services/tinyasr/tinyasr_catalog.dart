// Taken from the model repository; codes are as reported by the engine.

const tinyAsrBaseUrl =
    'https://huggingface.co/TelegramMessenger/TinyASR/resolve/0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239/models/';

class TinyAsrFile {
  const TinyAsrFile(this.name, this.sha256, this.size, [this.codes = '']);

  final String name;
  final String sha256;
  final int size;
  final String codes;

  String get localName => name.substring(0, name.length - '.gz'.length);
}

const tinyAsrVad = TinyAsrFile(
    'silero_vad.onnx.gz',
    '4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13',
    1936861);

/// Language identification, needed to choose between several languages.
const tinyAsrLid = TinyAsrFile(
    'tinylid.bin.gz',
    '40237963d6012b31ac8a62a3efe887f0a1a1a07ed6dd99bf0b3e48b739029876',
    3877996);

const tinyAsrPacks = [
  TinyAsrFile(
      'am.tzf.gz',
      '51a75b6df8bdc1b1d220015c5a9849499dfe63b8e1c59b7e9d4fa5777f6bb827',
      36730123,
      'am'),
  TinyAsrFile(
      'ar.tzf.gz',
      'ab77dcb6a17fd2b4b0d0ecf1534f6b1147ab28dbabcd6e5a4c4340bdd5eeb4e3',
      31288180,
      'ar,ar-EG,ar-Levantine,ar-Gulf,ar-IQ,ar-MA,ar-DZ,ar-TN,ar-LY,ar-SD,ar-YE,ar-MR'),
  TinyAsrFile(
      'be.tzf.gz',
      '550c75a2e67f7d9a8f9a294a30d174ea3d4e6823035ce7905581f034c406f744',
      36771925,
      'be'),
  TinyAsrFile(
      'bg-sr-hr-bs-sl-mk.tzf.gz',
      '5a0818f88129b4ca15a6e5684901329a056661d9b8b8025d69ac8bb242d9d189',
      36792910,
      'bg,sr,sr_latn,hr,bs,sl,mk'),
  TinyAsrFile(
      'bn.tzf.gz',
      'acf676cdf33b97072f83224a5af7af105f1a4d86d7e448b6a4afc5d387cba791',
      35834382,
      'bn'),
  TinyAsrFile(
      'el.tzf.gz',
      'd3f8672c1908d2bcc34c92ee33b32ea89deea0c0e94559b923d5b4a7f3cc2361',
      35845004,
      'el'),
  TinyAsrFile(
      'en-es-it-pt.tzf.gz',
      '7f2dcfcf16abd076769291aff538afa48ae08697c1ec69b90c7b9896f28b2e20',
      32201841,
      'en,es,it,pt'),
  TinyAsrFile(
      'en-fa.tzf.gz',
      '026ec5da9f9eede7619f2c18e1fe2766a389dd6368f998572d2edc7cb9e36411',
      30111631,
      'en,fa'),
  TinyAsrFile(
      'en-km.tzf.gz',
      '3c967ecf85208ef859f8610084df306b844f01a82f072aeda1413f960774d590',
      30127841,
      'en,km'),
  TinyAsrFile(
      'en-ru-uk.tzf.gz',
      '5215d4e6c90b9c119f1267862d83833ba5b6ea9c28c5df4ebefe4265e26f2f53',
      33400935,
      'en,ru,uk'),
  TinyAsrFile(
      'fa.tzf.gz',
      '88dce8f9af55e337f325834222808017fe5764a35e5a8ac52375b4779808e71f',
      35815690,
      'fa'),
  TinyAsrFile(
      'fr-de.tzf.gz',
      'bad824503ae2250abab9004e36e863746e540209e01200a2294314e185a6b226',
      32274593,
      'fr,de'),
  TinyAsrFile(
      'gu-bn-pa-si-or-as.tzf.gz',
      '5199fb8981ed019731d7baa1b078043607814b9c10ee76f0ef741a4583d9c83d',
      38290793,
      'gu,bn,pa,si,or,as'),
  TinyAsrFile(
      'he.tzf.gz',
      'dcda824d137c690816796803af6dfccaab82beb3a1d9387e446803b12aa2d365',
      37799563,
      'he'),
  TinyAsrFile(
      'hi-mr-ur.tzf.gz',
      'e3e961db0dfb0fc7508b70015280a1e7aae97d5a458840ca08b7d475e59a94ed',
      31845582,
      'hi,hi-Deva,mr,mr-Deva,ur'),
  TinyAsrFile(
      'hu-fi-et.tzf.gz',
      '1a9748a89206e1dd0d34111d36e9c26e6ce81118da9258287601adcaaebca353',
      37774766,
      'hu,fi,et'),
  TinyAsrFile(
      'id-ms.tzf.gz',
      '5f4dc3a9a59b4ffbac3dfcef3cbd487c1859cb3967f38c1400e7a85230ae7eac',
      31307736,
      'id,ms'),
  TinyAsrFile(
      'ja.tzf.gz',
      'a45ae9ceefd835f445129186d305162ee40a2c7603b2c8bd762e4a51cbb303d7',
      38764152,
      'ja,ja-Hira,ja-Kana'),
  TinyAsrFile(
      'ka-hy.tzf.gz',
      '28977ea8f4dae34968e1bc8f717dc8c34773fdbad97e5991c4fa369e22e5d73b',
      36813389,
      'ka,hy'),
  TinyAsrFile(
      'kk-ky.tzf.gz',
      '9af0bc3bb49824d7c5e02a9f81118b19d5d8984af75479a8ab18e8e0ccc7bd12',
      37766858,
      'kk,ky'),
  TinyAsrFile(
      'ko.tzf.gz',
      '90628502ceb88b0d06f7d47a0d01f2a2c5be7ff5df940050c8a58837396a24f0',
      37771646,
      'ko'),
  TinyAsrFile(
      'ku.tzf.gz',
      '142e1985f19571e75761fecd7d40d27d67f6c21090e4245cdebbb28205b08ae8',
      36787158,
      'ku-Kurmanji,ku-Sorani'),
  TinyAsrFile(
      'lt-lv.tzf.gz',
      '908d833e27a77289c20ff114b9567e45836d33eb7b79af037df649906b7d6991',
      36807639,
      'lt,lv'),
  TinyAsrFile(
      'mn.tzf.gz',
      '4ad0c074a4996f2e7de27a96504b5967fb53dc218b1c701c7c7b34d87f50f295',
      36715471,
      'mn'),
  TinyAsrFile(
      'my.tzf.gz',
      'd0deec7b8c745e5f66424c3b98e745d300b0c5f881372a040216dfcbdffda7ce',
      35838550,
      'my'),
  TinyAsrFile(
      'nl-sv-no-da-is-af.tzf.gz',
      'f3953e13b986071c11fc333ae6d9ca973fc0a67e9364fb5203e4ac7082e8d234',
      38278216,
      'nl,sv,no-Bokmål,no-Nynorsk,da,is,af'),
  TinyAsrFile(
      'pl-cs-sk.tzf.gz',
      '66ecf9a7b787e9dc77e8b1eb56357e38f309101ea8c531825b34961f8da891fd',
      31813763,
      'pl,cs,sk'),
  TinyAsrFile(
      'ro-sq.tzf.gz',
      '3ded1e7a2330cf38ebabbf1521d90f91ab6f3c32fbf01be009910fc190546d91',
      36809390,
      'ro,sq'),
  TinyAsrFile(
      'ta-te-kn-ml.tzf.gz',
      '650a602c38c3472f0edc7aed79419fa059dc1b8887dc2e49e2333503add04853',
      38749394,
      'ta,te,kn,ml'),
  TinyAsrFile(
      'tg.tzf.gz',
      '362f72d70df36b7c7dfeb78b440165d2c3035468dcb39eed0997aa371ebe2f69',
      36742394,
      'tg'),
  TinyAsrFile(
      'th-lo.tzf.gz',
      '0293cfe94a3a344c308365e348570427d6436f7bcc737da961d69eedc4c2b7d8',
      36804870,
      'th,lo'),
  TinyAsrFile(
      'tk.tzf.gz',
      '17c8a03f92f6a80f3d20536fea81b685b8fe801f7b2226c767cf0f27fb27c967',
      36778359,
      'tk'),
  TinyAsrFile(
      'tr-az.tzf.gz',
      '8c24de3262e4615cb0734a32be7ebf9e48eaddf60d9a9bfd4f95d16bb0691a78',
      31313496,
      'tr,az'),
  TinyAsrFile(
      'tt-ba.tzf.gz',
      '3417ec872ce7cd9fff0935534a01d788d05b66d5c3e1b6c84f2b46d020442052',
      37754681,
      'tt,ba'),
  TinyAsrFile(
      'uz.tzf.gz',
      '28593eb4d94907077162a508c3953913e25ee1ae7e1c49888812e86e4a955546',
      34192838,
      'en,uz-Latn,uz-Latin-Russian,uz-Cyrl'),
  TinyAsrFile(
      'vi.tzf.gz',
      '57435cb0ccc03aabd571b15fe550dcb5474f7abc75d4e7f541aaa7d5cf6d25fe',
      36794068,
      'vi'),
  TinyAsrFile(
      'yue.tzf.gz',
      '8e7cce5aed5c546930259bb7f0eb5073b72194c2a403775b5b30e00c32fec29e',
      39728127,
      'yue'),
  TinyAsrFile(
      'zh.tzf.gz',
      '533cd1ccf30fc6f4e0308dfa81f80f0323bacc51a927c1850a24e7a8e176bb59',
      37248428,
      'zh-Hans,zh-Hant'),
];

/// Selectable languages, code to display name.
const tinyAsrLanguages = {
  'am': 'Amharic',
  'ar': 'Arabic',
  'ar-EG': 'Arabic (Egypt)',
  'ar-Levantine': 'Arabic (Levant)',
  'ar-Gulf': 'Arabic (Gulf)',
  'ar-IQ': 'Arabic (Iraq)',
  'ar-MA': 'Arabic (Morocco)',
  'ar-DZ': 'Arabic (Algeria)',
  'ar-TN': 'Arabic (Tunisia)',
  'ar-LY': 'Arabic (Libya)',
  'ar-SD': 'Arabic (Sudan)',
  'ar-YE': 'Arabic (Yemen)',
  'ar-MR': 'Arabic (Mauritania)',
  'be': 'Belarusian',
  'bg': 'Bulgarian',
  'sr': 'Serbian (Cyrillic)',
  'sr_latn': 'Serbian (Latin)',
  'hr': 'Croatian',
  'bs': 'Bosnian',
  'sl': 'Slovenian',
  'mk': 'Macedonian',
  'bn': 'Bengali',
  'el': 'Greek',
  'en': 'English',
  'es': 'Español',
  'it': 'Italiano',
  'pt': 'Português',
  'fa': 'Persian',
  'km': 'Khmer',
  'ru': 'Russian',
  'uk': 'Ukrainian',
  'fr': 'Français',
  'de': 'Deutsch',
  'gu': 'Gujarati',
  'pa': 'Punjabi',
  'si': 'Sinhala',
  'or': 'Odia',
  'as': 'Assamese',
  'he': 'Hebrew',
  'hi': 'Hindi',
  'mr': 'Marathi',
  'ur': 'Urdu',
  'hu': 'Hungarian',
  'fi': 'Finnish',
  'et': 'Estonian',
  'id': 'Indonesian',
  'ms': 'Malay',
  'ja': 'Japanese',
  'ka': 'Georgian',
  'hy': 'Armenian',
  'kk': 'Kazakh',
  'ky': 'Kyrgyz',
  'ko': 'Korean',
  'ku-Kurmanji': 'Kurdish (Kurmanji)',
  'ku-Sorani': 'Kurdish (Sorani)',
  'lt': 'Lithuanian',
  'lv': 'Latvian',
  'mn': 'Mongolian',
  'my': 'Burmese',
  'nl': 'Nederlands',
  'sv': 'Swedish',
  'no-Bokmål': 'Norwegian (Bokmål)',
  'no-Nynorsk': 'Norwegian (Nynorsk)',
  'da': 'Danish',
  'is': 'Icelandic',
  'af': 'Afrikaans',
  'pl': 'Polish',
  'cs': 'Czech',
  'sk': 'Slovak',
  'ro': 'Romanian',
  'sq': 'Albanian',
  'ta': 'Tamil',
  'te': 'Telugu',
  'kn': 'Kannada',
  'ml': 'Malayalam',
  'tg': 'Tajik',
  'th': 'Thai',
  'lo': 'Lao',
  'tk': 'Turkmen',
  'tr': 'Turkish',
  'az': 'Azerbaijani',
  'tt': 'Tatar',
  'ba': 'Bashkir',
  'uz-Latn': 'Uzbek (Latin)',
  'uz-Cyrl': 'Uzbek (Cyrillic)',
  'vi': 'Vietnamese',
  'yue': 'Cantonese',
  'zh-Hans': 'Chinese (Simplified)',
  'zh-Hant': 'Chinese (Traditional)',
};

/// Packs that understand [code], the preferred one first: the larger English
/// model, and dedicated packs over shared ones.
List<TinyAsrFile> tinyAsrPacksFor(String code) {
  final packs = tinyAsrPacks
      .where((p) => p.codes.split(',').contains(code))
      .toList();
  if (packs.isEmpty) {
    throw ArgumentError.value(code, 'code', 'Unsupported TinyASR language');
  }
  int rank(TinyAsrFile p) => code == 'en'
      ? (p.name.startsWith('en-es') ? 0 : 1)
      : p.codes.length;
  return packs..sort((a, b) => rank(a).compareTo(rank(b)));
}

/// The pack to download for [code].
TinyAsrFile tinyAsrPackFor(String code) => tinyAsrPacksFor(code).first;
