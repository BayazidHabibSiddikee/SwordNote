"""Exercise repository v6 SQL with SQLite; not a native sqflite test."""
import re
import sqlite3
import unittest
from pathlib import Path

SOURCE = (Path(__file__).resolve().parents[2] / "lib/features/canvas/data/canvas_repository.dart").read_text()
NOTES = re.search(r"'''\s*(CREATE TABLE canvas_notes \(.*?\))\s*'''", SOURCE, re.S).group(1)
PINS = re.search(r"'''\s*(CREATE TABLE IF NOT EXISTS note_formula_pins \(.*?\))\s*'''", SOURCE, re.S).group(1)
STUDY = re.search(r"'''\s*(CREATE TABLE IF NOT EXISTS note_study_content \(.*?\))\s*'''", SOURCE, re.S).group(1)
JOIN = re.search(r"_joinStudyContent = '''\s*(.*?)\s*'''", SOURCE, re.S).group(1)
VISIBLE = re.search(r"where: '(id = \? AND \(owner_user_id IS NULL OR owner_user_id = \?\))'", SOURCE).group(1)
CLAIM = re.search(r'where: "(note_id = \? AND owner_scope = \'guest\')"', SOURCE).group(1)

class StudyContentStorage(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(':memory:')
        self.db.execute(NOTES)
        self.db.execute(PINS)
        self.db.execute('PRAGMA user_version=5')
        self.db.execute("INSERT INTO canvas_notes(id,owner_user_id,title,strokes_json,flashcards_json,recognized_text,created_at,updated_at) VALUES ('a',NULL,'Old note','[1]','[2]','F=mg',1,1)")
        self.db.execute("INSERT INTO note_formula_pins VALUES ('pin-a','a',NULL,'formula payload',1)")
        self.before = self.db.execute('SELECT * FROM canvas_notes').fetchall()
        self.db.execute(STUDY)
        self.db.execute('PRAGMA user_version=6')

    def payload(self):
        return self.db.execute(JOIN+' WHERE n.id = ?', ('a',)).fetchone()[-1]

    def test_additive_schema_preserves_old_note_and_pins(self):
        self.assertEqual(self.db.execute('SELECT * FROM canvas_notes').fetchall(), self.before)
        self.assertIsNone(self.payload())
        self.assertEqual(self.db.execute('SELECT count(*) FROM note_formula_pins').fetchone()[0],1)
        self.db.execute("INSERT INTO note_study_content VALUES ('a','guest','typed text')")
        self.db.execute("INSERT OR REPLACE INTO canvas_notes(id,owner_user_id,title,strokes_json,flashcards_json,recognized_text,created_at,updated_at) VALUES ('a',NULL,'New name','[1]','[2]','new ink',1,2)")
        self.assertEqual(self.payload(),'typed text')
        self.assertEqual(self.db.execute('SELECT strokes_json,flashcards_json FROM canvas_notes').fetchone(),('[1]','[2]'))

    def test_guest_claim_does_not_expose_content_to_another_owner(self):
        self.db.execute("INSERT INTO note_study_content VALUES ('a','guest','typed text')")
        self.db.execute(f'UPDATE OR IGNORE note_study_content SET owner_scope=? WHERE {CLAIM}',('account:alice','a'))
        self.db.execute("UPDATE canvas_notes SET owner_user_id='alice' WHERE id='a'")
        self.assertEqual(self.payload(),'typed text')
        self.assertEqual(self.db.execute(f'SELECT id FROM canvas_notes WHERE {VISIBLE}', ('a','bob')).fetchall(),[])
        self.db.execute("UPDATE canvas_notes SET owner_user_id='bob' WHERE id='a'")
        self.assertIsNone(self.payload())
        self.db.execute("INSERT INTO note_study_content VALUES ('a','account:bob','bob text')")
        self.assertEqual(self.payload(),'bob text')
        self.db.execute("UPDATE canvas_notes SET owner_user_id='alice' WHERE id='a'")
        self.assertEqual(self.payload(),'typed text')

if __name__=='__main__':
    unittest.main()
