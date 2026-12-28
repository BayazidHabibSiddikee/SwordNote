"""Test exact Dart DDL and source access query using host SQLite."""
import re,sqlite3,unittest
from pathlib import Path
S=(Path(__file__).resolve().parents[2]/'lib/features/canvas/data/canvas_repository.dart').read_text()
def ddl(name):
    return re.search(r"'''\s*(CREATE TABLE (?:IF NOT EXISTS )?"+name+r" \(.*?\))\s*'''",S,re.S).group(1)
OLD=[ddl(n) for n in ('canvas_notes','note_formula_pins','note_study_content','note_card_reviews','study_projects','study_project_notes','study_note_links')]
NEW=[ddl(n) for n in ('note_reading_sources','note_source_annotations')]
LIST=re.search(r"'''\s*(SELECT s\.\* FROM note_reading_sources.*?)\s*'''",S,re.S).group(1)
REQUIRE=re.search(r"where:\s*'(id = \? AND note_id = \? AND owner_scope = \?)'",S).group(1)

class ReadingStorage(unittest.TestCase):
    def setUp(self):
        self.db=sqlite3.connect(':memory:')
        for statement in OLD:self.db.execute(statement)
        self.db.execute('PRAGMA user_version=8')
        self.db.execute("INSERT INTO canvas_notes(id,title,strokes_json,recognized_text,created_at,updated_at) VALUES ('n','Old','[1]','F=mg',1,1)")
        self.before=self.db.execute("SELECT * FROM canvas_notes").fetchall()
        for statement in NEW:self.db.execute(statement)
        self.db.execute('PRAGMA user_version=9')

    def test_source_and_annotation_migrate_without_changing_note(self):
        self.assertEqual(self.before,self.db.execute('SELECT * FROM canvas_notes').fetchall())
        self.db.execute("INSERT INTO note_reading_sources VALUES ('s','n','guest','Title','Pasted','a\nb','digest',1)")
        self.db.execute("INSERT INTO note_source_annotations VALUES ('a','s','digest',2,2,'b','remark',2)")
        self.assertEqual(self.db.execute(LIST,('n',None)).fetchone()[5],'a\nb')
        self.assertEqual(self.db.execute("SELECT COUNT(*) FROM note_source_annotations WHERE source_id = ?",('s',)).fetchone()[0],1)
        self.db.execute("INSERT OR REPLACE INTO canvas_notes(id,title,strokes_json,recognized_text,created_at,updated_at) VALUES ('n','Renamed','[1]','F=mg',1,3)")
        self.assertEqual(self.db.execute(LIST,('n',None)).fetchone()[0],'s')
        self.assertEqual(self.db.execute('SELECT quote,comment FROM note_source_annotations').fetchone(),('b','remark'))
        self.assertEqual(self.db.execute('SELECT strokes_json,recognized_text FROM canvas_notes').fetchone(),('[1]','F=mg'))

    def test_claim_access_keeps_annotation_with_source_and_hides_cross_owner(self):
        self.db.execute("INSERT INTO note_reading_sources VALUES ('s','n','guest','Title','Pasted','a\nb','digest',1)")
        self.db.execute("INSERT INTO note_source_annotations VALUES ('a','s','digest',2,2,'b','remark',2)")
        self.db.execute("UPDATE note_reading_sources SET owner_scope='account:alice' WHERE note_id='n' AND owner_scope='guest'")
        self.db.execute("UPDATE canvas_notes SET owner_user_id='alice' WHERE id='n'")
        self.assertEqual(self.db.execute(LIST,('n','alice')).fetchone()[0],'s')
        self.assertEqual(self.db.execute(LIST,('n','bob')).fetchall(),[])
        self.assertEqual(self.db.execute('SELECT id FROM note_reading_sources WHERE '+REQUIRE,('s','n','account:bob')).fetchall(),[])
        self.assertEqual(self.db.execute('SELECT id FROM note_source_annotations WHERE source_id=?',('s',)).fetchone(),('a',))
        self.db.execute("UPDATE canvas_notes SET owner_user_id='bob' WHERE id='n'")
        self.assertEqual(self.db.execute(LIST,('n','bob')).fetchall(),[])

if __name__=='__main__':unittest.main()
