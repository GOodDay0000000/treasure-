import json, sys, re, os, ast

D = sys.argv[1]
rows = [json.loads(l) for l in open(os.path.join(D, 'easton.jsonl'), encoding='utf8') if l.strip()]
by = {}
for r in rows:
    by.setdefault(r['term'].strip().lower(), r)

PEOPLE = """Aaron Abel Abigail Abimelech Abner Abraham Absalom Adam Agrippa Ahab Ahaz Amos Andrew Anna Annas Apollos Aquila Asa Asher
Balaam Barabbas Barak Barnabas Bartholomew Bathsheba Benjamin Boaz Caiaphas Cain Caleb Cornelius Cyrus Daniel Darius David Deborah
Delilah Dinah Eli Elijah Elisha Elisabeth Enoch Ephraim Esau Esther Eve Ezekiel Ezra Felix Festus Gad Gideon Goliath Habakkuk Hagar
Haggai Ham Hannah Herod Hezekiah Hosea Isaac Isaiah Ishmael Issachar Jacob James Japheth Jehoshaphat Jephthah Jeremiah Jeroboam Jesse
Jezebel Joab Job Joel John Jonah Jonathan Joseph Joshua Josiah Judah Judas Jude Laban Lazarus Leah Levi Lot Luke Lydia Malachi Mark
Martha Mary Matthew Matthias Melchizedek Methuselah Micah Michal Miriam Mordecai Moses Naaman Naboth Nahum Naomi Naphtali Nathan
Nathanael Nebuchadnezzar Nehemiah Nicodemus Noah Obadiah Onesimus Paul Peter Pharaoh Philemon Philip Phinehas Pilate Priscilla Rachel
Rahab Rebekah Rehoboam Reuben Ruth Samson Samuel Sarah Saul Seth Shem Silas Simeon Simon Solomon Stephen Thomas Timothy Titus Uriah
Zacchaeus Zacharias Zebulun Zechariah Zedekiah Zephaniah Zerubbabel Zipporah"""
PLACES = """Ai Antioch Ararat Assyria Athens Babel Babylon Beersheba Bethany Bethel Bethlehem Bethsaida Caesarea Calvary Cana Canaan Capernaum
Carmel Corinth Damascus Eden Edom Egypt Emmaus Ephesus Euphrates Galatia Galilee Gath Gaza Gethsemane Gilgal Golgotha Gomorrah Goshen
Haran Hebron Horeb Israel Jabbok Jericho Jerusalem Jordan Judea Kadesh Lebanon Macedonia Mamre Megiddo Mizpah Moab Moriah Nazareth
Nile Nineveh Olives Patmos Persia Philippi Philistines Rome Samaria Sharon Shechem Shiloh Sidon Sinai Sodom Tarshish Tarsus
Thessalonica Tyre Ur Zion"""
TERMS = """Adoption Altar Angel Anointing Antichrist Apostle Ark Atonement Baptism Bishop Blasphemy Blood Bread Church Circumcision
Conversion Covenant Creation Cross Deacon Devil Disciple Elder Election Faith Fall Fasting Feasts Forgiveness Gentiles Glory God Gospel
Grace Heaven Hell Hope Idolatry Immanuel Incarnation Inspiration Jehovah Jubilee Judgment Justification Law Leaven Leprosy Levites
Love Manna Mediator Messiah Miracles Passover Pentecost Pharisees Prayer Predestination Priest Prophet Propitiation Psalms Publican
Rabbi Ransom Reconciliation Redemption Regeneration Repentance Resurrection Revelation Righteousness Sabbath Sacrifice Sadducees
Saint Salvation Sanctification Sanhedrim Satan Scribes Sin Synagogue Tabernacle Temple Tithe Trinity Worship Zealot"""
MULTI = {
    'person': ['John the Baptist', 'Iscariot', 'Jesus', 'Christ', 'Herod Antipas', 'Herod Agrippa I.', 'Agrippa II.'],
    'place': ['Red Sea', 'Salt Sea', 'Olivet'],
    'term': ['Anoint', 'Election of Grace', 'Fall of man', 'Fast', 'Feast', 'Forgiveness of sin', 'Levite', 'Miracle', 'Reconcilation', 'Resurrection of Christ', 'Resurrection of the dead', 'Zealots', 'Lamb', 'Mercy-seat', 'Urim', 'Tabernacles, Feast of', 'Ark of the Covenant', 'High priest', 'Holy Ghost', 'Kingdom of God', 'Lamb of God', "Lord's Supper",
             'Mercy seat', 'Son of man', 'Unleavened bread', 'Urim and Thummim', 'Commandments, the ten', 'Feast of tabernacles'],
}

wanted = [(w, 'person') for w in PEOPLE.split()] + [(w, 'place') for w in PLACES.split()] + [(w, 'term') for w in TERMS.split()]
for cat, ws in MULTI.items():
    wanted += [(w, cat) for w in ws]

found, missing, seen = [], [], set()
for w, cat in wanted:
    r = by.get(w.lower())
    if r is None:
        # 'Moses' 같은 기본형이 없으면 접두 일치 하나 허용
        cands = [k for k in by if k.startswith(w.lower() + ',') or k.startswith(w.lower() + ' (')]
        r = by[cands[0]] if cands else None
    if r is None or r['term'] in seen:
        missing.append(w)
        continue
    seen.add(r['term'])
    defs = r['definitions']
    try:
        parts = ast.literal_eval(defs) if isinstance(defs, str) and defs.startswith('[') else defs
    except Exception:
        parts = [defs]
    if isinstance(parts, str):
        parts = [parts]
    text = '\n'.join(p.strip() for p in parts if p and p.strip())
    found.append({'id': len(found) + 1, 'term': r['term'], 'category': cat, 'source_text': text})

print('found', len(found), 'missing', len(missing))
print('missing:', missing)
lens = sorted(len(f['source_text']) for f in found)
print('chars min/median/max', lens[0], lens[len(lens) // 2], lens[-1], 'total', sum(lens))
json.dump(found, open(os.path.join(D, 'selected.json'), 'w', encoding='utf8'), ensure_ascii=False, indent=1)
