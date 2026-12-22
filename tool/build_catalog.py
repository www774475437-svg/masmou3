"""Builds the library's lists from the track lists of the Internet Archive.

    python3 tool/build_catalog.py ITEMS_DIR

ITEMS_DIR holds one JSON per item, as https://archive.org/metadata/<identifier> returns it.
Writes catalog/books.json and catalog/b/<id>.json, and the same under assets/catalog/.
Only small text is written; the sound stays where it is published.
"""
import glob, json, os, re, sys

VERSION = 2

UTH = 'محمد بن صالح العثيمين'
BAZ = 'عبد العزيز بن باز'
ALB = 'محمد ناصر الدين الألباني'
FAW = 'صالح بن فوزان الفوزان'

AQ, TF, HD, FQ, US, UQ, MS, AD, RQ, FT = ('العقيدة', 'التفسير', 'الحديث', 'الفقه', 'أصول الفقه', 'علوم القرآن', 'مصطلح الحديث',
                                           'الآداب وطلب العلم', 'الرقائق والمواعظ', 'الفتاوى واللقاءات')

# identifier → (title, section, the book's own author when it is an explanation, order on the first page)
BOOKS = {
    'Riyad_As-Salihin_al-othaymeen': ('شرح رياض الصالحين', HD, 'النووي', 100),
    'alwasetiyah_1': ('شرح العقيدة الواسطية (الشرح الأول)', AQ, 'ابن تيمية', 95),
    'alwasetiyah_2': ('شرح العقيدة الواسطية (الشرح الثاني)', AQ, 'ابن تيمية', 60),
    'Hilyat_Talib_Elm': ('شرح حلية طالب العلم', AD, 'بكر أبو زيد', 94),
    'Charh_al-Mumti3': ('الشرح الممتع على زاد المستقنع', FQ, 'الحجاوي', 93),
    'Sahih_Bukhari_alothaymeen': ('شرح صحيح البخاري', HD, 'البخاري', 92),
    'Sahih_Muslim_alothaymeen': ('شرح صحيح مسلم', HD, 'مسلم', 91),
    'Bologh_Al-Maram_al-othaymeen': ('شرح بلوغ المرام', HD, 'ابن حجر', 90),
    'Sharh_Bologh_al-mokhtasar': ('الشرح المختصر لبلوغ المرام', HD, 'ابن حجر', 70),
    'Tanbeh_Afham': ('تنبيه الأفهام بشرح عمدة الأحكام', HD, 'عبد الغني المقدسي', 72),
    'meshkat_almasabeeh_othaimeen': ('التعليق على مشكاة المصابيح', HD, 'التبريزي', 50),
    'Sharh_Hadith_Jibril': ('شرح حديث جبريل في الإسلام والإيمان والإحسان', HD, '', 65),
    'Agedet_Ahl-Elsunh': ('شرح عقيدة أهل السنة والجماعة', AQ, '', 85),
    'Qawaid_al-Muthla_1': ('شرح القواعد المثلى (الشرح الأول)', AQ, '', 80),
    'Qawaid_al-Muthla_2': ('شرح القواعد المثلى (الشرح الثاني)', AQ, '', 55),
    'alnooniyah': ('شرح الكافية الشافية «النونية» (الشرح الأول)', AQ, 'ابن القيم', 75),
    'alnooniyah_2': ('شرح الكافية الشافية «النونية» (الشرح الثاني)', AQ, 'ابن القيم', 50),
    'Tawheed_Anbiyaa': ('توحيد الأنبياء والمرسلين من النونية', AQ, 'ابن القيم', 45),
    'Aqidah_as-Safaraniya': ('شرح العقيدة السفارينية', AQ, 'السفاريني', 74),
    'altadmoriyah_othaimeen': ('شرح العقيدة التدمرية', AQ, 'ابن تيمية', 73),
    'Sharh_Al-Hamawiya': ('شرح الفتوى الحموية', AQ, 'ابن تيمية', 72),
    'Iqtida_alsirat_almostaqeem': ('شرح اقتضاء الصراط المستقيم', AQ, 'ابن تيمية', 71),
    'sharh_osool': ('شرح الأصول من علم الأصول', US, '', 80),
    'sharh_mandhomat_osool_fiqh': ('شرح منظومة أصول الفقه وقواعده', US, '', 70),
    'kawaid_fusul_kasimi': ('شرح قواعد الأصول ومعاقد الفصول', US, 'صفي الدين البغدادي', 60),
    'Qawaeed_wal_Osool': ('شرح القواعد والأصول الجامعة', US, 'السعدي', 65),
    'mukhtasar_altahreer_othaimeen': ('شرح مختصر التحرير', US, 'ابن النجار', 55),
    'nadhm_alwaraqat_othaimeen': ('شرح نظم الورقات', US, 'العمريطي', 62),
    'altaabeerat_alwadihat_othaimeen': ('التعليق على التعبيرات الواضحات', US, '', 50),
    'qawaid_ibn_rajab_othaimeen': ('شرح قواعد ابن رجب', FQ, 'ابن رجب', 55),
    'fiqh_ibadat': ('مختصر فقه العبادات', FQ, '', 82),
    'Tacheel_Fara2ed': ('تسهيل الفرائض', FQ, '', 60),
    'Siyasa_Shariyya': ('التعليق على السياسة الشرعية', FQ, 'ابن تيمية', 58),
    'alsiyam_alfrou3': ('التعليق على كتاب الصيام من الفروع', FQ, 'ابن مفلح', 52),
    'osool_altafseer_1': ('شرح أصول في التفسير (الشرح الأول)', UQ, '', 70),
    'osool_altafseer_2': ('شرح أصول في التفسير (الشرح الثاني)', UQ, '', 50),
    'moqadimat_altafseer': ('شرح مقدمة التفسير', UQ, 'ابن تيمية', 68),
    'alqawaed_alhesan_othaimeen': ('التعليق على القواعد الحسان', UQ, 'السعدي', 66),
    'Nukhbat_al_Fikr': ('شرح نخبة الفكر (الشرح الأول)', MS, 'ابن حجر', 70),
    'Nukhbat_al_Fikr_2': ('شرح نخبة الفكر (الشرح الثاني)', MS, 'ابن حجر', 50),
    'Sharh_Bayqoniyah': ('شرح المنظومة البيقونية', MS, 'البيقوني', 80),
    'majmu3': ('التعليق على مقدمة المجموع', AD, 'النووي', 70),
    'Sharh_almimiah': ('التعليق على القصيدة الميمية', RQ, 'ابن القيم', 70),
    '078-114_Tafseer_Juz_Amma': ('تفسير جزء عم', TF, '', 88),
    'Men_a7kam_Al-Quran': ('من أحكام القرآن الكريم', TF, '', 40),
    'Men_a7kam_Al-Quran_001_002': ('من أحكام القرآن الكريم: الفاتحة والبقرة', TF, '', 41),
    'noor_ala_darb': ('فتاوى نور على الدرب', FT, '', 80),
    'Fatawa_Noor_ala_Darb_Hajj': ('فتاوى نور على الدرب: الحج والعمرة', FT, '', 60),
    'leqa_bab_maftooh': ('لقاء الباب المفتوح', FT, '', 79),
    'leqa_bab_maftooh_01': ('لقاء الباب المفتوح: الطهارة والوضوء', FT, '', 40),
    'leqa_bab_maftooh_02': ('لقاء الباب المفتوح: التيمم والمسح على الخفين', FT, '', 40),
    'leqa_bab_maftooh_03': ('لقاء الباب المفتوح: الأذان', FT, '', 40),
    'leqa_bab_maftooh_04': ('لقاء الباب المفتوح: الصلاة', FT, '', 40),
    'leqa_bab_maftooh_05': ('لقاء الباب المفتوح: أحكام المساجد', FT, '', 40),
    'leqa_bab_maftooh_06': ('لقاء الباب المفتوح: الجمعة والعيد والكسوف', FT, '', 40),
    'leqa_bab_maftooh_07': ('لقاء الباب المفتوح: الجنائز والمقابر', FT, '', 40),
    'leqa_bab_maftooh_09': ('لقاء الباب المفتوح: الزكاة والصدقات', FT, '', 40),
    'leqa_bab_maftooh_08': ('لقاء الباب المفتوح: جمع الصلاة وقصرها', FT, '', 40),
    'leqa_bab_maftooh_10': ('لقاء الباب المفتوح: الصيام', FT, '', 40),
    'alleqaa_shahry': ('اللقاء الشهري', FT, '', 78),
    'Fatawa_al-Haram_an-Nabawi': ('فتاوى الحرم النبوي', FT, '', 70),
    'Fatawa_nisaeya': ('الفتاوى النسائية', FT, '', 50),
    'Fatawa_ibn_Othaimeen_1': ('أسئلة عامة في مسجد ذي النورين', FT, '', 30),
    'Kanz_Tamin_1': ('الكنز الثمين في فتاوى ابن عثيمين (1)', FT, '', 45),
    'Kanz_Tamin_1b': ('الكنز الثمين في فتاوى ابن عثيمين (2)', FT, '', 44),
    'Kanz_Tamin_2': ('الكنز الثمين في فتاوى ابن عثيمين (3)', FT, '', 43),
    # ابن باز
    'Ketab_Taw7eed_Ibn_Baz': ('شرح كتاب التوحيد', AQ, 'محمد بن عبد الوهاب', 90),
    'Durar_Suniya_Ibn-Baz': ('التعليق على الدرر السنية', AQ, '', 40),
    'Riyad_As-Salihin_ibn-Baz': ('شرح رياض الصالحين', HD, 'النووي', 80),
    'Bologh_Al-Maram_Ibn_Baz': ('شرح بلوغ المرام', HD, 'ابن حجر', 78),
    'Sahih_Al-Bukhari_ibn-Baz': ('شرح صحيح البخاري', HD, 'البخاري', 77),
    'Sahih_Muslim_ibn-Baz': ('التعليق على صحيح مسلم', HD, 'مسلم', 76),
    'Al-Muwatta_ibn-baz': ('التعليق على موطأ الإمام مالك', HD, 'مالك', 60),
    'Ahadith_mina_ida3a': ('أحاديث من الإذاعة', RQ, '', 55),
    'Ramadan_ibn-baz': ('شرح وظائف شهر رمضان', FQ, '', 50),
    'Rahabiya_Ibn_Baz': ('شرح متن الرحبية', FQ, 'الرحبي', 52),
    # الفوزان
    'sharh_lom3at_al-i3tikad': ('شرح لمعة الاعتقاد', AQ, 'ابن قدامة', 70),
    'Qabas_Mn_3aqedah_Islameya': ('قبس من العقيدة الإسلامية', AQ, '', 50),
    'Sharh_Sunnah_Barbahari': ('شرح السنة', AQ, 'البربهاري', 72),
    'Sharh_Fatwa_Hamawiya_Al-Fawzan': ('شرح الفتوى الحموية', AQ, 'ابن تيمية', 60),
    'Sharh_Omda__Fawzan': ('شرح عمدة الفقه', FQ, 'ابن قدامة', 70),
    'Sharh__Akhsar_Mokhtasarat': ('شرح أخصر المختصرات', FQ, 'ابن بلبان', 65),
    'Ata3leq_Mokhtasar': ('التعليق المختصر المفيد على كتاب التوحيد', AQ, 'محمد بن عبد الوهاب', 62),
    'Molakhas_Fiqhi': ('الملخص الفقهي', FQ, '', 75),
    'Sharh_Mandhoumat_Adab': ('شرح منظومة الآداب الشرعية', AD, 'ابن عبد القوي', 68),
    # الألباني
    'Silsilat_Al-Huda_Wan-Noor': ('سلسلة الهدى والنور', FT, '', 85),
    'Bakiyat_Douros_Albani': ('مجالس لم تُنشر من قبل', FT, '', 40),
}
ORD = ['الأولى', 'الثانية', 'الثالثة', 'الرابعة', 'الخامسة', 'السادسة', 'السابعة', 'الثامنة']
for n in range(1, 9):
    BOOKS['Fatawa_Jami3_al-Kabir_Ibn-Baz_0%d_' % n] = ('فتاوى الجامع الكبير: المجموعة %s' % ORD[n - 1], FT, '', 50 - n)

KITAB = {'kitab tahara': 'كتاب الطهارة', 'kitab al-salat': 'كتاب الصلاة', "kitab al-janaa'iz": 'كتاب الجنائز', 'kitab al-zakat': 'كتاب الزكاة',
         'kitab al-siyam': 'كتاب الصيام', 'kitab al-hajj': 'كتاب الحج', 'kitab al-boyoo': 'كتاب البيوع', 'kitab nikah': 'كتاب النكاح',
         'kitab talaq': 'كتاب الطلاق', 'kitab radaa': 'كتاب الرضاع', 'kitab nafaqat': 'كتاب النفقات', 'kitab hadhanah': 'كتاب الحضانة',
         'kitab al-jinayat': 'كتاب الجنايات', 'kitab diyat': 'كتاب الديات', 'kitab hudood': 'كتاب الحدود', 'kitab al-jihad': 'كتاب الجهاد',
         'kitab at3ima': 'كتاب الأطعمة', 'kitab aymanwa w nodor': 'كتاب الأيمان والنذور', "kitab al-jami'": 'كتاب الجامع'}


def who_of(creator):
    c = creator if isinstance(creator, str) else ' '.join(creator or [])
    if 'عثيمين' in c: return UTH
    if 'باز' in c: return BAZ
    if 'الألباني' in c: return ALB
    if 'الفوزان' in c: return FAW
    return re.sub(r'^(الشيخ|الدكتور|د\.)\s+', '', c).replace('رحمه الله', '').replace('حفظه الله', '').strip()


def secs_of(f):
    l = str(f.get('length') or '0')
    try:
        if ':' in l:
            s = 0.0
            for x in l.split(':'):
                s = s * 60 + float(x)
            return int(round(s))
        return int(round(float(l)))
    except ValueError:
        return 0


def natural(name):
    return [int(x) if x.isdigit() else x.lower() for x in re.split(r'(\d+)', name)]


def balance(t):
    """Brackets that the page direction left open are closed."""
    t = t.strip()
    if t.startswith('(') and t.count('(') > t.count(')'):
        t = t[1:].strip()
    if t.count('(') > t.count(')'):
        t += ')'
    if t.count(')') > t.count('('):
        t = t.rstrip(')') if t.endswith(')') and t.count(')') - t.count('(') == 1 else t
    return t.strip()


SIDE = {'a': 'أ', 'b': 'ب', 'A': 'أ', 'B': 'ب'}


def tape_of(name):
    """«الشريط 12 (أ)» from a file name like 12a.mp3 or 002_Al-Baqarah_12a.mp3."""
    base = re.sub(r'\.[A-Za-z0-9]+$', '', name)
    m = re.search(r'(\d+)\s*([abAB])$', base)
    if m:
        return 'الشريط %d (%s)' % (int(m.group(1)), SIDE[m.group(2)])
    m = re.search(r'(\d+)\D*$', base)
    if m:
        return 'الشريط %d' % int(m.group(1))
    return ''


def clean(title, name, book_title):
    t = (title or '').strip()
    # letters that came broken from an old encoding
    if not t or re.search(r'[À-ÿ]{3}', t):
        return tape_of(name)
    t = t.replace('\u200f', '').replace('\u200e', '').replace('ـ', '')
    t = re.sub(r'\s+', ' ', t)
    low = t.lower()
    m = re.match(r"^(kitab [a-z0-9' \-]+?)\s*(\d+)$", low)
    if m and m.group(1).strip() in KITAB:
        return '%s (%d)' % (KITAB[m.group(1).strip()], int(m.group(2)))
    t = re.sub(r'\s*-\s*(الشيخ )?محمد بن عثيمين\s*$', '', t)
    t = re.sub(r'\s*/\s*الشيخ ابن عثيمين\s*$', '', t)
    # a number of order before the words: 001_ , 12 - , 03. , 040_
    t = re.sub(r'^\(?\d{1,4}[a-bA-B]?\)?\s*[_\-\.:]+\s*', '', t)
    t = re.sub(r'^[_\-\.: ]+', '', t)
    t = re.sub(r'^\.\.\.\s*', '', t)
    # «01a تفسير سورة البقرة»: only the tape is left to say; «078 تفسير سورة النبأ» keeps the surah
    m = re.match(r'^(\d{1,3})\s*([abAB])?\s+(تفسير سورة .+)$', t)
    if m:
        if m.group(2) or book_title.startswith('تفسير سورة'):
            return 'الشريط %d%s' % (int(m.group(1)), ' (%s)' % SIDE[m.group(2)] if m.group(2) else '')
        return m.group(3)
    # the book's own name at the head of every line says nothing
    for head in (book_title, re.sub(r'^شرح ', '', book_title), re.sub(r'\s*\(.*$', '', book_title)):
        if head and len(head) > 5 and t.startswith(head) and len(t) > len(head):
            t = t[len(head):].strip(' -_:')
            break
    t = re.sub(r'-\s*\d{1,3}$', '', t).strip()
    m = re.match(r'^(\d{1,3})\s+(كتاب .+)$', t) or re.match(r'^\((\d{1,3})\)\s*(كتاب .+)$', t)
    if m:
        t = '%s (%d)' % (m.group(2).strip(), int(m.group(1)))
    m = re.match(r'^(كتاب .+?)\s+(\d{1,3})(?:__\d+)?$', t)
    if m:
        t = '%s (%d)' % (m.group(1).strip(), int(m.group(2)))
    t = re.sub(r'\(0+(\d+)\)', r'(\1)', t)
    m = re.match(r'^(\d{1,3})\s*\(\s*([أب])\s*\)\s*[:\-]\s*(.+)$', t)
    if m and len(m.group(3)) > 3:
        t = m.group(3)
    m = re.match(r'^الشريط 0*(\d+)$', t)
    if m:
        return 'الشريط %d' % int(m.group(1))
    t = balance(t)
    # the book's own name before the tape: «شرح رياض الصالحين 01(أ): ...»
    m = re.match(r'^(?:\(?)(?:شرح |التعليق على )?[^:()]{2,60}?\s*\(?(\d{1,3})\s*\(?\s*([أب])\s*\)?\)?\s*[:\-]\s*(.+)$', t)
    if m and len(m.group(3)) > 3:
        t = m.group(3)
    else:
        m = re.match(r'^[^:()]{2,60}?\s*\((\d{1,3})\)\s*[:\-]\s*(.+)$', t)
        if m and len(m.group(2)) > 3 and not t.startswith('كتاب'):
            t = m.group(2)
    m = re.match(r'^الشريط \d+\s*-?\s*الوجه (الأول|الاول|الثاني)\s*:\s*(.+)$', t)
    if m:
        t = m.group(2)
    m = re.match(r'^الشريط \d+ \( ?[أب] ?\)\s*(.+)$', t)
    if m:
        t = m.group(1)
    t = re.sub(r'^\(\d+\s*[أب]?\)\s*:\s*', '', t)
    t = balance(t)
    t = re.sub(r'\(0+(\d+)\)', r'(\1)', t)
    m = re.match(r'^(\d[\d\-]*)\s+(تفسير (?:الآية|الآيات) رقم)$', t)
    if m:
        t = '%s %s' % (m.group(2), m.group(1))
    # a stray digit stuck to the last word («...العيد2») says nothing
    t = re.sub(r'(?<=[\u0621-\u064A؟?])\d$', '', t).strip()
    bare = re.sub(r'[\s\d_\-\.()]+', '', t)
    if not bare or bare == re.sub(r'[\s\d_\-\.()]+', '', book_title):
        return tape_of(name)
    if re.fullmatch(r'\d+', t):
        return tape_of(name) or 'المقطع %d' % int(t)
    return t[:160].strip(' -_.:،')


def slug(ident):
    s = re.sub(r'[^a-z0-9]+', '-', ident.lower()).strip('-')
    return s


def main(src):
    books = []
    os.makedirs('catalog/b', exist_ok=True)
    os.makedirs('assets/catalog/b', exist_ok=True)
    for old in glob.glob('catalog/b/*.json') + glob.glob('assets/catalog/b/*.json'):
        os.remove(old)
    for p in sorted(glob.glob(os.path.join(src, '*.json'))):
        d = json.load(open(p, encoding='utf-8'))
        m = d.get('metadata') or {}
        ident = m.get('identifier')
        files = [f for f in d.get('files', []) if f['name'].lower().endswith(('.mp3', '.m4a')) and f.get('source') == 'original']
        if not ident or not files:
            continue
        files.sort(key=lambda f: natural(f['name']))
        raw = re.sub(r'\(PDF \+ MP3\)', '', m.get('title') or '').strip()
        if ident in BOOKS:
            title, cat, matn, rank = BOOKS[ident]
        else:
            title, matn, rank = balance(raw), '', 30
            sub = m.get('subject'); sub = sub if isinstance(sub, str) else ' '.join(sub or [])
            cat = TF if 'تفسير' in raw else AQ if 'عقيد' in sub + raw or 'توحيد' in raw else HD if 'حديث' in sub else FQ if 'فقه' in sub else FT if 'فتاو' in sub + raw else 'متفرقات'
            mm = re.match(r'^(\d{3})_Tafseer', ident)
            if mm:
                rank = 40 - int(mm.group(1)) / 10.0
                title = re.sub(r'\s+', ' ', raw)
        chapters, seen = [], {}
        for f in files:
            # a scrap of a few seconds is not a recording
            if secs_of(f) < 5:
                continue
            t = clean(f.get('title'), f['name'], title) or 'المقطع %d' % (len(chapters) + 1)
            chapters.append([t, f['name'], secs_of(f), int(f.get('size') or 0)])
        # the same words on many recordings: a number tells them apart
        counts = {}
        for c in chapters:
            counts[c[0]] = counts.get(c[0], 0) + 1
        for c in chapters:
            if counts[c[0]] > 1:
                seen[c[0]] = seen.get(c[0], 0) + 1
                c[0] = '%s (%d)' % (c[0], seen[c[0]])
        bid = slug(ident)
        body = json.dumps({'id': bid, 'ch': chapters}, ensure_ascii=False, separators=(',', ':'))
        for root in ('catalog', 'assets/catalog'):
            open('%s/b/%s.json' % (root, bid), 'w', encoding='utf-8').write(body)
        books.append({'id': bid, 't': title, 'a': who_of(m.get('creator')), 'c': cat, 'o': matn, 'p': rank,
                      'u': 'https://archive.org/download/' + ident, 'n': len(chapters),
                      'd': sum(c[2] for c in chapters), 'z': sum(c[3] for c in chapters)})
    books.sort(key=lambda b: -b['p'])
    out = json.dumps({'v': VERSION, 'books': books}, ensure_ascii=False, separators=(',', ':'))
    for root in ('catalog', 'assets/catalog'):
        open(root + '/books.json', 'w', encoding='utf-8').write(out)
    print(len(books), 'books,', sum(b['n'] for b in books), 'recordings,', round(sum(b['d'] for b in books) / 3600), 'hours')


if __name__ == '__main__':
    main(sys.argv[1])
