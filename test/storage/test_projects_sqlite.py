"""Exercise the exact v8 storage SQL on host SQLite, not Android sqflite."""
import sqlite3
import re
import unittest
from pathlib import Path
SOURCE=(Path(__file__).resolve().parents[2]/'lib/features/canvas/data/canvas_repository.dart').read_text()

def ddl(name):
    return re.search(r"'''\s*(CREATE TABLE (?:IF NOT EXISTS )?"+name+r" \(.*?\))\s*'''",SOURCE,re.S).group(1)
DDL=[ddl(n) for n in ('canvas_notes','note_formula_pins','note_study_content','note_card_reviews','study_projects','study_project_notes','study_note_links')]
MEMBERS=re.search(r"'''\s*(SELECT m.project_id,m.note_id.*?)\s*'''",SOURCE,re.S).group(1)
LINKS=re.search(r"'''\s*(SELECT l.id,l.source_id,l.target_id,l.relation.*?)\s*'''",SOURCE,re.S).group(1)
REMOVE=re.search(r"where:\s*'(id = \? AND owner_scope = \? AND \(source_id = \? OR target_id = \?\))'",SOURCE).group(1)

class ProjectStorage(unittest.TestCase):
    def setUp(self):
        self.db=sqlite3.connect(':memory:')
        for statement in DDL[:4]: self.db.execute(statement)
        self.db.execute('PRAGMA user_version=7')
        for n,title,owner in (('a','Vectors','alice'),('b','Forces','alice'),('c','Private','bob')):
            self.db.execute('INSERT INTO canvas_notes(id,owner_user_id,title,strokes_json,flashcards_json,created_at,updated_at) VALUES (?,?,?,?,?,?,?)',(n,owner,title,'[1]','[2]',1,1))
        self.before=self.db.execute('SELECT * FROM canvas_notes').fetchall()
        for statement in DDL[4:]: self.db.execute(statement)
        self.db.execute('PRAGMA user_version=8')

    def test_projects_membership_scope_and_removal_preserve_notes(self):
        self.assertEqual(self.before,self.db.execute('SELECT * FROM canvas_notes').fetchall())
        self.db.execute("INSERT INTO study_projects VALUES ('p','account:alice','Dynamics')")
        self.db.executemany('INSERT INTO study_project_notes VALUES (?,?)',[('p','a'),('p','b'),('p','c')])
        self.assertEqual(set(self.db.execute(MEMBERS,('account:alice','alice')).fetchall()),{('p','a'),('p','b')})
        self.assertEqual(self.db.execute(MEMBERS,('account:bob','bob')).fetchall(),[])
        self.db.execute("DELETE FROM study_project_notes WHERE project_id='p'")
        self.db.execute("DELETE FROM study_projects WHERE id='p' AND owner_scope='account:alice'")
        self.assertEqual(self.before,self.db.execute('SELECT * FROM canvas_notes').fetchall())

    def test_directed_links_backlinks_unique_and_live_titles(self):
        self.db.execute("INSERT INTO study_note_links VALUES ('l','account:alice','a','b','appliesTo')")
        self.db.execute("INSERT OR IGNORE INTO study_note_links VALUES ('dupe','account:alice','a','b','appliesTo')")
        self.db.execute("INSERT INTO study_note_links VALUES ('hidden','account:alice','a','c','related')")
        self.assertEqual(self.db.execute(LINKS,('account:alice','a','a','alice','alice')).fetchall(),[('l','a','b','appliesTo','Vectors','Forces')])
        self.assertEqual(self.db.execute(LINKS,('account:alice','b','b','alice','alice')).fetchall(),[('l','a','b','appliesTo','Vectors','Forces')])
        self.assertEqual(self.db.execute(LINKS,('account:bob','a','a','bob','bob')).fetchall(),[])
        self.db.execute("UPDATE canvas_notes SET title='Mechanics' WHERE id='b'")
        self.assertEqual(self.db.execute(LINKS,('account:alice','a','a','alice','alice')).fetchone()[-1],'Mechanics')
        self.db.execute('DELETE FROM study_note_links WHERE '+REMOVE,('l','account:bob','b','b'))
        self.assertEqual(self.db.execute('SELECT count(*) FROM study_note_links WHERE id=?',('l',)).fetchone()[0],1)
        self.db.execute('DELETE FROM study_note_links WHERE '+REMOVE,('l','account:alice','b','b'))
        self.assertEqual(self.db.execute(LINKS,('account:alice','a','a','alice','alice')).fetchall(),[])
        self.assertEqual(self.db.execute('SELECT count(*) FROM canvas_notes').fetchone()[0],3)
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute("INSERT INTO study_note_links VALUES ('self','account:alice','a','a','related')")

if __name__=='__main__':unittest.main()
