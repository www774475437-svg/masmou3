"""Builds the library's lists from the track lists of the Internet Archive.

    python3 tool/build_catalog.py ITEMS_DIR

ITEMS_DIR holds one JSON per item, as https://archive.org/metadata/<identifier> returns it.
Writes catalog/books.json, catalog/review.json and catalog/b/<id>.json, and the same under assets/catalog/.
tool/over.json and tool/picked.json, when there, correct a name, a section or a kind by hand,
and say whose an item is when its uploader did not.
Only small text is written; the sound stays where it is published.
"""
import glob, json, os, re, sys

VERSION = 4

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


# The sheikhs of the library: (words in the uploader's «creator», full name, short name, kept out of sight)
KHD, BDR, SDN, AJL, JSM, USM, SHM, THR, ABD = ('عبد الكريم الخضير', 'عبد الرزاق البدر', 'وليد السعيدان', 'عبد الرحمن العجلان', 'فيصل الجاسم',
                                               'صالح العصيمي', 'صالح السحيمي', 'محمد هشام الطاهري', 'عبد المحسن العباد')
RAJ, ZMD, SAS, LHD = 'عبد العزيز الراجحي', 'زيد بن محمد المدخلي', 'صالح آل الشيخ', 'صالح اللحيدان'
SHEIKHS = [
    (r'عثيمين', UTH, 'ابن عثيمين', 0), (r'بن باز', BAZ, 'ابن باز', 0), (r'الألباني', ALB, 'الألباني', 0), (r'الفوزان', FAW, 'الفوزان', 0),
    (r'عبد الكريم الخضير|^الشيخ الخضير حفظه الله$', KHD, 'الخضير', 0),
    (r'عبد الرزاق بن عبد المحسن', BDR, 'عبد الرزاق البدر', 0),
    (r'عبد المحسن العباد', ABD, 'العباد', 0),
    (r'وليد السعيدان', SDN, 'السعيدان', 1),
    (r'عبد الرحمن العجلان', AJL, 'العجلان', 0),
    (r'فيصل الجاسم', JSM, 'الجاسم', 0),
    (r'صالح العصيمي', USM, 'العصيمي', 0),
    (r'صالح بن سعد السحيمي', SHM, 'السحيمي', 0),
    (r'محمد هشام الطاهري', THR, 'الطاهري', 1),
    (r'عبد العزيز الراجحي', RAJ, 'الراجحي', 0),
    (r'زيد بن محمد بن هادي المدخلي', ZMD, 'زيد المدخلي', 0),
    (r'^صالح آل الشيخ$|صالح بن عبد العزيز آل الشيخ', SAS, 'صالح آل الشيخ', 0),
    (r'صالح بن محمد اللحيدان', LHD, 'اللحيدان', 0),
    (r'عبد الله الغنيمان', 'عبد الله الغنيمان', 'الغنيمان', 1),
    (r'سالم بن سعد الطويل', 'سالم الطويل', 'سالم الطويل', 0),
    (r'^الشيخ عطية محمد سالم', 'عطية محمد سالم', 'عطية سالم', 1),
    (r'عبد السلام (بن محمد )?الشويعر', 'عبد السلام الشويعر', 'الشويعر', 0),
    (r'عبد الرحمن المحمود', 'عبد الرحمن المحمود', 'المحمود', 1),
    (r'صالح بن عبد الله العبود', 'صالح العبود', 'العبود', 1),
    (r'سعد بن ناصر الشثري', 'سعد الشثري', 'الشثري', 1),
    (r'^الشيخ عبد المحسن القاسم', 'عبد المحسن القاسم', 'عبد المحسن القاسم', 0),
    (r'عزيز بن فرحان العنزي', 'عزيز بن فرحان العنزي', 'عزيز العنزي', 0),
    (r'خالد بن على المشيقح|خالد بن علي المشيقح', 'خالد المشيقح', 'المشيقح', 1),
    (r'وصي الله بن محمد عباس', 'وصي الله عباس', 'وصي الله عباس', 1),
    (r'محمد علي فركوس', 'محمد علي فركوس', 'فركوس', 1),
]
SHORT = {name: short for _, name, short, _h in SHEIKHS}
HIDDEN = {name for _, name, _s, h in SHEIKHS if h}


def who_of(creator):
    """The sheikh's clean name, or '' when the item is by someone who was not chosen."""
    c = creator if isinstance(creator, str) else ' '.join(creator or [])
    c = re.sub(r'\s+', ' ', c.replace('عبدال', 'عبد ال')).strip()
    if ',' in c or '،' in c or ' / ' in c:
        # a gathering of several sheikhs is nobody's own
        return ''
    for pat, name, _s, _h in SHEIKHS:
        if re.search(pat, c):
            return name
    return ''


def tidy(raw):
    """An item's title as its uploader wrote it → a clean name for the book."""
    t = re.sub(r'\(?\s*PDF\s*\+?\s*(MP3)?\s*\)?', ' ', raw or '', flags=re.I)
    t = t.replace('\u200f', '').replace('\u200e', '').replace('ـ', '').replace('ا\u0655', 'إ').replace('ا\u0654', 'أ')
    t = re.sub(r'\s*(رحمهما الله|رحمه الله تعالى|رحمه الله|حفظه الله تعالى|حفظه الله)', '', t)
    t = re.sub(r'\s+', ' ', t).strip()
    # quotes: the page direction threw the closing one to the head of the line
    t = re.sub('[“”„‟"]', '"', t)
    t = re.sub(r"(?<![\u0621-\u064A])'|'(?![\u0621-\u064A])", '"', t)
    if t.startswith('"'):
        t = t[1:].strip() + '"'
    if t.count('"') % 2:
        t = t + '"' if not t.endswith('"') else t[:-1]
    out, opened = [], False
    for ch in t:
        if ch == '"':
            out.append('»' if opened else '«'); opened = not opened
        else:
            out.append(ch)
    t = re.sub(r'«\s+', '«', re.sub(r'\s+»', '»', ''.join(out)))
    t = balance(t)
    m = re.match(r'^\((\d+)\)\s*(.+)$', t)
    if m:
        t = '%s (%d)' % (m.group(2), int(m.group(1)))
    # the days a course was held say nothing to the listener; the year stays when it tells two apart
    t = re.sub(r'\s*-?\s*في الفترة\s.*$', '', t)
    t = re.sub(r'\s*\d{1,2}\s*-\s*\d{1,2}\s*/\s*\d{1,2}\s*/\s*\d{4}\s*هـ?$', '', t)
    t = re.sub(r'\s*\d{1,2}-\d{4}/\d{1,2}/\d{1,2}\s*هـ?', '', t)
    t = re.sub(r'(\d{4})\s*-\s*(\d{4})\s*ه(?![\u0621-\u064A])', r'\1 - \2 هـ', t)
    t = re.sub(r'(\d{4})\s*ه(?![\u0621-\u064A])', r'\1 هـ', t)
    t = re.sub(r'\(0+(\d+)\)', r'(\1)', t)
    t = re.sub(r'\s+:', ':', t)
    t = re.sub(r'\(\s+', '(', re.sub(r'\s+\)', ')', t))
    t = t.replace('الإعتقاد', 'الاعتقاد').replace('الإعتصام', 'الاعتصام').replace('لإبن', 'لابن').replace('الاسلام', 'الإسلام')
    return re.sub(r'\s+', ' ', t).strip(' -_.،')


HON = r'(?:شيخ الإسلام|الإمام المجدد|الإمام|الشيخ القاضي|الشيخ|العلامة|الحافظ|المجدد)'
LHON = r'(?:لشيخ الإسلام|للإمام المجدد|للإمام|للشيخ القاضي|للشيخ|للعلامة|للحافظ|للمجدد)'


def split_author(t):
    """«شرح كشف الشبهات للإمام محمد بن عبد الوهاب» → the book, and whose book it is."""
    m = re.match(r'^(.{6,}?)\s+' + LHON + r'\s+(.{4,60})$', t)
    if m and not re.search(r'[(«]| - |\d', m.group(2)):
        return m.group(1).strip(), re.sub(r'^(?:' + HON + r'\s+)+', '', m.group(2)).strip()
    m = re.match(r'^(.{6,}?)\s+ل((?:ابن|أبي|أبو)\s.{3,40})$', t)
    if m and '(' not in m.group(2):
        return m.group(1).strip(), re.sub(r'^أبي ', 'أبو ', m.group(2)).strip()
    m = re.match(r'^(.{6,}?)\s+لل([\u0621-\u064A]{4,12})$', t)
    if m and m.group(2) not in ('مذهب', 'مبتدئين', 'ناشئة', 'نساء', 'حجاج', 'مسلمين', 'مسلم', 'صائمين', 'فتوى', 'علوم'):
        return m.group(1).strip(), 'ال' + m.group(2)
    return t, ''


SR, LG, MX = 'السيرة والتاريخ', 'اللغة العربية', 'متفرقات'
SECTIONS = [
    (FT, 'فتاوى|فتاوي|نور على الدرب|لقاء|اللقاء|لقاءات|أسئلة|مختارات|أجوبة|سؤال'),
    (UQ, 'مقدمة التفسير|أصول التفسير|أصول في التفسير|قواعد في التفسير|القواعد في التفسير|القواعد الحسان|علوم القرآن|فضائل القرآن|حملة القرآن|'
         'التجويد|الجزرية|تحفة الأطفال|تدبر|مقدمة في أصول|الإتقان|المحرر في علوم'),
    (MS, 'مصطلح|البيقونية|نخبة الفكر|نزهة النظر|ألفية العراقي|ألفية الحديث|ابن الصلاح|الباعث الحثيث|الموقظة|علوم الحديث|قصب السكر|العلل|'
         'مناهج شراح|شروح كتب السنة|الحديث التحليلي|تدريب الراوي|اللؤلؤ المكنون|ألفية السيوطي|التخريج|أحوال الأسانيد|علوم الآثار|مناهج المحدثين|غرامي صحيح'),
    (US, 'أصول الفقه|الورقات|ورقات|قواعد الأصول|القواعد الفقهية|القواعد والأصول|مختصر التحرير|روضة الناظر|البلبل|مراقي السعود|القواعد الأصولية|'
         'ترجيحات الأصول|مجمع الأصول|من علم الأصول|تدور عليها الأحكام|الأصول والقواعد|مقاصد الشريعة|الموافقات|في أصول الفقه'),
    (AD, 'طالب العلم|طلب العلم|حلية|الآداب|آداب|تذكرة السامع|مكتبته|التعالم|وصية|مختصر الحقوق|النصيحة|عنوان الحكم|عنوان الحِكم|'
         'جمل العلم|مهمات العلم|أصول العلم|أساس العلم|الدرس الواحد|اليوم الواحد|منتخب الأبواب|فضل علم السلف|فضل العلم|العلم الشرعي|أخلاق|الأدب المفرد|روضة العقلاء|كتاب العلم|النقاية|الرياض الناضرة'),
    (FQ, 'منهج السالكين|منار السبيل|دليل الطالب|زاد المستقنع|الروض المربع|الكافي|العدة في شرح العمدة|الإقناع|أخصر المختصرات|بلوغ القاصد|'
         'الدرر البهية|عمدة الفقه|المقنع|الملخص الفقهي|بداية المجتهد|المحلى|المغني|الفروع|عدة الباحث|هداية المحتار|ضوابط الفقهاء|ألفية الفقهاء|نيل المآرب|كشاف القناع|الناسك|المناسك|مناسك|منسك|الخرقي|فقه الإمام'),
    (AQ, 'كتاب التوحيد|الاعتصام|أصول السنة|شرح السنة|السنة للبربهاري|كتاب الإيمان|الرد على الجهمية|الانتصار لأهل الحديث|خلق أفعال|'
         'محمد بن عبد الوهاب|الدرر السنية|أئمة الدعوة|كتاب الفتن|كتاب السنة|الدروس المهمة|العقائد|رائية الزنجاني|شهادتي|لامية شيخ الإسلام|الأسماء والصفات|كشف شبه|رفع القبور|أصل الإسلام|عبادة الله|جماعة المسلمين|فتح الرحيم'),
    (HD, 'البخاري|(?<![ء-ي])مسلم(?![ء-ي])|تقريب الأسانيد|الترمذي|أبي داود|النسائي|ابن ماجه|ابن ماجة|الموطأ|بلوغ المرام|عمدة الأحكام|رياض الصالحين|الأربعين|الأربعون|المحرر|مشكاة|الدارمي|'
         'حديث|أحاديث|السنن|المنتقى|جامع العلوم|اللؤلؤ والمرجان|جوامع الأخبار|تعليم الأحب|الصحيحين|الترغيب|المسند|الجامع الصحيح|سبل السلام|نيل الأوطار|التجريد الصريح|بهجة قلوب'),
    (TF, 'تفسير|التفسير|سورة|آية الكرسي|جزء عم|جزء تبارك|أضواء البيان|هدايات|وقفات مع'),
    (SR, 'السيرة|سيرة|الرحيق المختوم|تاريخ|البداية والنهاية|الخلفاء|الصحابة|تراجم|زاد المعاد|أشرف البرية|الشمائل|شمائل|هدي النبي|قصص|الفصول في'),
    (LG, 'الآجرومية|ألفية ابن مالك|النحو|قطر الندى|ملحة الإعراب|البلاغة|الصرف|لامية الأفعال|اللغة العربية'),
    (AQ, 'عقيد|الاعتقاد|التوحيد|الواسطية|الطحاوية|التدمرية|الحموية|لمعة|كشف الشبهات|الأصول الثلاثة|ثلاثة الأصول|القواعد الأربع|نواقض الإسلام|'
         'مسائل الجاهلية|فضل الإسلام|الأصول الستة|ستة أصول|السنة|الشريعة للآجري|الإبانة|تكفير|التكفير|نونية|الحائية|اللامية|سلم الوصول|معارج القبول|أعلام السنة|'
         'الإيمان|القدر|الأسماء|الصفات|القواعد المثلى|الشرك|البدع|السلف|الجماعة|فتح المجيد|تطهير|الجهمية|الدين الإسلامي|الإسلام دين كامل|عن الإسلام|زيارة القبور|'
         'الأرجوزة|ابن أبي زيد|العبودية|الفرقان بين|اقتضاء الصراط|التوسل|الوسيلة|السفارينية|الدرة المضية|شبهات|المعتزلة|الخوارج|الأشاعرة|الرافضة|أهل السنة|منهاج السنة|'
         'تجريد|قرة عيون|القول المفيد|القول السديد|حق الله|الولاء|مسائل مستنبطة|ثلاث مسائل|الرسالة الشخصية|رسالة الإمام|رسالة الشيخ|رسائل الإمام|كلمة الإخلاص|لا إله إلا الله|منهج الحق|المحجة|منهج'),
    (FQ, 'فقه|الفقه|العمدة|المناسك|مناسك|منسك|الناسك|الحج|الصيام|الصلاة|الطهارة|الزكاة|الجنائز|الفرائض|الرحبية|البرهانية|البيوع|النكاح|المواريث|'
         'وظائف|الجهاد|الطبية|السياسة الشرعية|الحسبة|رفع الملام|أحكام|المعاملات|الربا|الأطعمة|اللباس|الحدود|القضاء|العمرة|الأضحية|زكاة|صيام|صلاة'),
    (RQ, 'مواعظ|موعظة|الرقائق|الزهد|القلوب|الرمضانية|رمضان|خطب|الداء والدواء|الوابل الصيب|الفوائد|فوائد|الكبائر|دعاء|تلاوات|محاضرات|محاضرة|كلمات|'
         'الذكر|الأذكار|الدعاء|التوبة|الصبر|الشكر|ذئبان جائعان|مجالس|دروس الحرم|دروس عامة|حلقات|نصائح|وصايا|تزكية|عدة الصابرين|إغاثة اللهفان|مدارج|الجواب الكافي|طريق الهجرتين|قيام الليل|الكلم الطيب|المتعبد|السير إلى الله|القلب|يضاعف بها الثواب|إلى أحد إخوانه'),
]


def sect(title):
    for cat, words in SECTIONS:
        if re.search(words, title):
            return cat
    return MX


def kind_of(title, cat, matn):
    """«b» a book explained or read; «s» a series: lectures, courses, meetings, answers."""
    if cat == FT:
        return 's'
    if re.search(r'شرح|شروح|التعليق|تعليق|قراءة|في كتاب|متن |متون|منظومة|تفسير|حاشية|نظم |مختصر|كتاب ', title) or matn:
        return 'b'
    # a name with no word of explaining or reading in it is a series of lessons or talks
    return 's'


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
    t = re.sub(r'(?i)[_\s-]*up[_\s-]*by[_\s-]*[a-z0-9_]+', '', t)
    t = re.sub(r'\s+', ' ', t)
    low = t.lower()
    m = re.match(r"^(kitab [a-z0-9' \-]+?)\s*(\d+)$", low)
    if m and m.group(1).strip() in KITAB:
        return '%s (%d)' % (KITAB[m.group(1).strip()], int(m.group(2)))
    if not re.search('[\u0621-\u064A]', t) and tape_of(name):
        # a label in Latin letters left by a machine says nothing
        return tape_of(name)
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


# Old books that are series, not one book explained
SERIES = {'Ahadith_mina_ida3a', 'Men_a7kam_Al-Quran', 'Men_a7kam_Al-Quran_001_002', 'Qabas_Mn_3aqedah_Islameya'}


def main(src):
    over = {}
    here = os.path.dirname(os.path.abspath(__file__))
    for name in ('over.json', 'picked.json'):
        f = os.path.join(here, name)
        if os.path.exists(f):
            over.update(json.load(open(f, encoding='utf-8')))
    ids_file = os.path.join(here, 'ids.json')
    ids = json.load(open(ids_file, encoding='utf-8')) if os.path.exists(ids_file) else {}
    taken = set(ids.values())
    cf = os.path.join(here, 'covers.json')
    covers = json.load(open(cf, encoding='utf-8')) if os.path.exists(cf) else {}
    books = []
    os.makedirs('catalog/b', exist_ok=True)
    os.makedirs('assets/catalog/b', exist_ok=True)
    for old in glob.glob('catalog/b/*.json') + glob.glob('assets/catalog/b/*.json'):
        os.remove(old)
    for ident in BOOKS:
        if ident not in ids:
            ids[ident] = slug(ident)
            taken.add(ids[ident])
    for p in sorted(glob.glob(os.path.join(src, '*.json'))):
        d = json.load(open(p, encoding='utf-8'))
        m = d.get('metadata') or {}
        ident = m.get('identifier')
        files = [f for f in d.get('files', []) if f['name'].lower().endswith(('.mp3', '.m4a')) and f.get('source') == 'original']
        if not ident or not files:
            continue
        ov = over.get(ident) or {}
        if ov.get('x'):
            continue
        who = ov.get('a') or who_of(m.get('creator'))
        if not who:
            continue
        files.sort(key=lambda f: natural(f['name']))
        raw = m.get('title') or ''
        if isinstance(raw, list):
            raw = raw[0] if raw else ''
        rank = 0
        if ident in BOOKS:
            title, cat, matn, rank = BOOKS[ident]
            kind = 's' if cat == FT or ident in SERIES else 'b'
        else:
            mm = re.match(r'^(\d{3})_Tafseer', ident)
            if mm and who == UTH:
                title, matn, cat, kind = re.sub(r'\s+', ' ', re.sub(r'\(PDF \+ MP3\)', '', raw)).strip(), '', TF, 'b'
                rank = 40 - int(mm.group(1)) / 10.0
            else:
                title, matn = split_author(tidy(raw))
                cat = sect(title)
                kind = kind_of(title, cat, matn)
                if mm:
                    # a commentary uploaded surah by surah stays in the order of the Qur'an
                    rank = 30 - int(mm.group(1)) / 20.0
        title, cat, matn, kind = ov.get('t', title), ov.get('c', cat), ov.get('o', matn), ov.get('k', kind)
        chapters, seen = [], {}
        for f in files:
            # a scrap of a few seconds is not a recording
            if secs_of(f) < 5 or (ov.get('not') and ov['not'] in f['name']):
                continue
            t = clean(f.get('title'), f['name'], title) or 'المقطع %d' % (len(chapters) + 1)
            chapters.append([t, f['name'], secs_of(f), int(f.get('size') or 0)])
        if not chapters:
            continue
        if ov.get('a'):
            # a number stuck to the last word of a file's name was taken for the tape: the number at its head is the true one
            tapes = [c for c in chapters if re.fullmatch(r'الشريط \d+', c[0])]
            if len(tapes) == len(chapters) and max(int(c[0].split()[1]) for c in tapes) > 1500:
                # the uploader's own serial numbers are not the order of the lessons
                for i, c in enumerate(chapters):
                    c[0] = 'المقطع %d' % (i + 1)
                tapes = []
            if len(tapes) > 2 and len(set(c[0] for c in tapes)) < len(tapes) * 0.6:
                for i, c in enumerate(chapters):
                    if re.fullmatch(r'الشريط \d+', c[0]):
                        mm2 = re.match(r'^\D{0,3}(\d+)', c[1])
                        c[0] = 'المقطع %d' % (int(mm2.group(1)) if mm2 else i + 1)
        if ov.get('so'):
            # the names begin differently, the tape numbers are true: they give the order
            if ov['so'] == 2:
                # the number stands between brackets in the middle of the file's name
                num = lambda c: int(re.search(r'[\[({]\s*(\d+)', c[1]).group(1))
            elif ov['so'] == 3:
                num = lambda c: int(re.search(r'\d+', c[1]).group())
            else:
                num = lambda c: int(re.search(r'\d+', c[0]).group())
            chapters.sort(key=num)
            if ov['so'] == 2:
                for i, c in enumerate(chapters):
                    c[0] = 'المقطع %d' % (i + 1)
        if ov.get('seq'):
            # the numbers in the names are pages, not tapes
            for i, c in enumerate(chapters):
                c[0] = 'المجلس %d' % (i + 1)
        if 'r' in ov:
            if len(chapters) == 1:
                chapters[0][0] = 'الكتاب كاملًا'
            elif any(re.fullmatch(r'الشريط \d+', c[0]) for c in chapters):
                # the words after the number in the file's name say what is read in it
                for i, c in enumerate(chapters):
                    if not re.fullmatch(r'الشريط \d+', c[0]):
                        continue
                    stem = re.sub(r'\.(lite|mp3|m4a)', '', c[1].split('/')[-1], flags=re.I).replace('_', ' ')
                    stem = stem.split('»')[-1] if '»' in stem else re.split(r'\d+', stem, maxsplit=1)[-1]
                    stem = re.sub(r'^[\s\-.،:(]+|[\s\-.،(]+$', '', re.sub(r'\s+', ' ', stem))
                    c[0] = stem[:120] if len(re.findall(r'[ء-ي]', stem)) > 5 else 'المجلس %d' % (i + 1)
        # the same words on many recordings: a number tells them apart
        counts = {}
        for c in chapters:
            counts[c[0]] = counts.get(c[0], 0) + 1
        for c in chapters:
            if counts[c[0]] > 1:
                seen[c[0]] = seen.get(c[0], 0) + 1
                c[0] = '%s (%d)' % (c[0], seen[c[0]])
        total = sum(c[2] for c in chapters)
        if not rank:
            # the longer works of a sheikh come first among his own
            rank = (30 if kind == 'b' else 22) + min(7, int(total / 3600 / 12))
        rank = ov.get('p', rank)
        if ident not in ids:
            # a book keeps its id for ever: the listener's place in it is kept under it
            bid, n = slug(ident), 1
            while bid in taken:
                n += 1
                bid = '%s-%d' % (slug(ident), n)
            ids[ident] = bid
            taken.add(bid)
        bid = ids[ident]
        body = json.dumps({'id': bid, 'ch': chapters}, ensure_ascii=False, separators=(',', ':'))
        waits = bool(who in HIDDEN or ov.get('h') or over.get('#' + who) or ov.get('q'))
        # what waits for review does not ride in the app: its list is brought when it is opened
        for root in ('catalog',) if waits else ('catalog', 'assets/catalog'):
            open('%s/b/%s.json' % (root, bid), 'w', encoding='utf-8').write(body)
        b = {'id': bid, 't': title, 'a': who, 'c': cat, 'o': matn, 'p': rank, 'k': kind,
             'u': 'https://archive.org/download/' + ident, 'n': len(chapters), 'd': total, 'z': sum(c[3] for c in chapters)}
        if who in HIDDEN or ov.get('h') or over.get('#' + who):
            b['h'] = 1
        if ov.get('q'):
            b['q'] = 1
        if 'r' in ov:
            b['r'] = ov['r']  # read aloud, and by whom when he is known
        if ov.get('g'):
            b['g'] = ov['g']  # the subject of a book that stands in the section of the read books
        if covers.get(ident):
            b['im'] = covers[ident]
        books.append(b)
    json.dump(ids, open(ids_file, 'w', encoding='utf-8'), ensure_ascii=False, indent=0, sort_keys=True)
    books.sort(key=lambda b: -b['p'])
    # two works of one sheikh under one name: a number tells them apart
    names = {}
    for b in books:
        names.setdefault((b['a'], b['t'], 'r' in b), []).append(b)
    for same in names.values():
        if len(same) > 1:
            shown = [b for b in same if not b.get('h') and not b.get('q')]
            if len(shown) == 1:
                # the one everyone sees keeps its name; those that wait are numbered after it
                for i, b in enumerate([b for b in same if b is not shown[0]]):
                    b['t'] = '%s (%d)' % (b['t'], i + 2)
            else:
                for i, b in enumerate(same):
                    b['t'] = '%s (%d)' % (b['t'], i + 1)
    # what everyone sees, and apart from it what waits for the owner's eye: kept out of sight, or in doubt
    seen_by_all = [b for b in books if not b.get('h') and not b.get('q')]
    waiting = [b for b in books if b.get('h') or b.get('q')]
    short = {n: s for n, s in SHORT.items() if any(b['a'] == n for b in books)}
    for b in books:
        if b['a'] not in short and over.get('@' + b['a']):
            short[b['a']] = over['@' + b['a']]
    # installed apps take a new list only when its number is higher: it rises by itself with every change
    version = VERSION
    try:
        before = json.load(open('catalog/books.json', encoding='utf-8'))
        waited = json.load(open('catalog/review.json', encoding='utf-8'))
        same = before['books'] == seen_by_all and waited['books'] == waiting
        version = max(VERSION, before['v'] if same else before['v'] + 1)
    except (OSError, ValueError, KeyError):
        pass
    out = json.dumps({'v': version, 'who': short, 'books': seen_by_all}, ensure_ascii=False, separators=(',', ':'))
    rev = json.dumps({'v': version, 'books': waiting}, ensure_ascii=False, separators=(',', ':'))
    for root in ('catalog', 'assets/catalog'):
        open(root + '/books.json', 'w', encoding='utf-8').write(out)
        open(root + '/review.json', 'w', encoding='utf-8').write(rev)
    for name, bs in (('seen', seen_by_all), ('waiting', waiting)):
        print(name, len(bs), 'books,', sum(b['n'] for b in bs), 'recordings,', round(sum(b['d'] for b in bs) / 3600), 'hours')


if __name__ == '__main__':
    main(sys.argv[1])
