"""Apply the exact bookshelf DDL on a v9-shaped database."""
import re,sqlite3,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
BASE=(ROOT/'lib/features/canvas/data/canvas_repository.dart').read_text()
PDF=(ROOT/'lib/features/sources/data/pdf_bookshelf_repository.dart').read_text()
def ddl(src,name):
    return re.search(r"'''\s*(CREATE TABLE (?:IF NOT EXISTS )?"+name+r" \(.*?\))\s*'''",src,re.S).group(1)
class PdfBookshelfMigration(unittest.TestCase):
    def test_additive_upgrade_and_same_owner_base_replace_preserve_pdf(self):
        db=sqlite3.connect(':memory:')
        db.execute(ddl(BASE,'canvas_notes'))
        db.execute(ddl(BASE,'note_reading_sources'))
        db.execute("INSERT INTO canvas_notes(id,title,strokes_json,created_at,updated_at) VALUES ('n','Study','[]',1,1)")
        before=db.execute('SELECT * FROM canvas_notes').fetchall()
        for name in ('note_pdf_documents','note_pdf_chunks'):db.execute(ddl(PDF,name))
        self.assertEqual(db.execute('SELECT * FROM canvas_notes').fetchall(),before)
        db.execute("INSERT INTO note_pdf_documents VALUES ('p','n','guest','a.pdf','a',5,1,1,1)")
        db.execute("INSERT INTO note_pdf_chunks VALUES ('p',0,'JVBERi0=')")
        db.execute("INSERT OR REPLACE INTO canvas_notes(id,title,strokes_json,created_at,updated_at) VALUES ('n','Renamed','[]',1,2)")
        self.assertEqual(db.execute("SELECT filename FROM note_pdf_documents").fetchone(),('a.pdf',))
        self.assertEqual(db.execute("SELECT encoded FROM note_pdf_chunks").fetchone(),('JVBERi0=',))
        with self.assertRaises(sqlite3.IntegrityError):
            db.execute("INSERT INTO note_pdf_documents VALUES ('q','n','guest','b.pdf','a',5,1,1,1)")
        db.close()
