"""Verify actual repository v7 SQL in host SQLite, not native sqflite."""
import re
import sqlite3
import unittest
from pathlib import Path
S=(Path(__file__).resolve().parents[2]/'lib/features/canvas/data/canvas_repository.dart').read_text()
NOTES=re.search(r"'''\s*(CREATE TABLE canvas_notes \(.*?\))\s*'''",S,re.S).group(1)
PINS=re.search(r"'''\s*(CREATE TABLE IF NOT EXISTS note_formula_pins \(.*?\))\s*'''",S,re.S).group(1)
STUDY=re.search(r"'''\s*(CREATE TABLE IF NOT EXISTS note_study_content \(.*?\))\s*'''",S,re.S).group(1)
REVIEWS=re.search(r"'''\s*(CREATE TABLE IF NOT EXISTS note_card_reviews \(.*?\))\s*'''",S,re.S).group(1)
LIST=re.search(r"'''\s*(SELECT r.note_id, r.card_key, r.payload.*?)\s*'''",S,re.S).group(1)
RECORD_WHERE=re.search(r"where: '(note_id = \? AND owner_scope = \? AND card_key = \?)'",S).group(1)

class ReviewStorage(unittest.TestCase):
    def setUp(self):
        self.db=sqlite3.connect(':memory:')
        for ddl in (NOTES,PINS,STUDY): self.db.execute(ddl)
        self.db.execute('PRAGMA user_version=6')
        self.db.execute("INSERT INTO canvas_notes(id,title,strokes_json,flashcards_json,created_at,updated_at) VALUES ('n','Note','[1]','[2]',1,1)")
        self.db.execute("INSERT INTO note_formula_pins VALUES ('p','n',NULL,'pin',1)")
        self.db.execute("INSERT INTO note_study_content VALUES ('n','guest','typed')")
        self.before=self.db.execute('SELECT * FROM canvas_notes').fetchall()
        self.db.execute(REVIEWS)
        self.db.execute('PRAGMA user_version=7')

    def test_additive_schema_preserves_ink_card_pin_text_and_review(self):
        self.assertEqual(self.db.execute('SELECT * FROM canvas_notes').fetchall(),self.before)
        self.assertEqual(self.db.execute('SELECT count(*) FROM note_formula_pins').fetchone()[0],1)
        self.assertEqual(self.db.execute('SELECT count(*) FROM note_study_content').fetchone()[0],1)
        self.db.execute("INSERT INTO note_card_reviews VALUES ('n','guest','key1','history1')")
        self.db.execute("INSERT OR REPLACE INTO canvas_notes(id,title,strokes_json,flashcards_json,created_at,updated_at) VALUES ('n','Changed','[1]','[2]',1,2)")
        self.assertEqual(self.db.execute(LIST,(None,)).fetchall(),[('n','key1','history1')])
        self.db.execute("INSERT OR REPLACE INTO note_card_reviews VALUES ('n','guest','key1','history2')")
        self.assertEqual(self.db.execute('SELECT payload FROM note_card_reviews WHERE '+RECORD_WHERE,('n','guest','key1')).fetchone(),('history2',))
        self.assertEqual(self.db.execute('SELECT count(*) FROM note_card_reviews').fetchone()[0],1)

    def test_claim_does_not_expose_other_accounts_review_history(self):
        self.db.execute("INSERT INTO note_card_reviews VALUES ('n','guest','key1','old')")
        self.db.execute("UPDATE OR IGNORE note_card_reviews SET owner_scope='account:alice' WHERE note_id='n' AND owner_scope='guest'")
        self.db.execute("UPDATE canvas_notes SET owner_user_id='alice' WHERE id='n'")
        self.assertEqual(self.db.execute(LIST,('alice',)).fetchall(),[('n','key1','old')])
        self.assertEqual(self.db.execute(LIST,('bob',)).fetchall(),[])
        self.db.execute("UPDATE canvas_notes SET owner_user_id='bob' WHERE id='n'")
        self.assertEqual(self.db.execute(LIST,('bob',)).fetchall(),[])
        self.db.execute("INSERT INTO note_card_reviews VALUES ('n','account:bob','key1','bob history')")
        self.assertEqual(self.db.execute(LIST,('bob',)).fetchall(),[('n','key1','bob history')])
        self.assertEqual(self.db.execute('SELECT count(*) FROM note_card_reviews').fetchone()[0],2)

if __name__=='__main__':
    unittest.main()
