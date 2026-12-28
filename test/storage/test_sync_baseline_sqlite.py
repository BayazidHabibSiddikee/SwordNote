"""Exercise the additive v10->v11 baseline DDL against a real local SQLite."""
import re
import sqlite3
import unittest
from pathlib import Path

SOURCE = (Path(__file__).resolve().parents[2] /
          "lib/features/canvas/data/canvas_repository.dart").read_text()

def ddl(name):
    return re.search(r"'''\s*(CREATE TABLE (?:IF NOT EXISTS )?" + name +
                     r" \(.*?\))\s*'''", SOURCE, re.S).group(1)

class BaselineMigrationTest(unittest.TestCase):
    def test_additive_upgrade_keeps_original_rows_and_scopes_hashes(self):
        db = sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        db.execute(ddl("canvas_notes"))
        db.execute("PRAGMA user_version=10")
        for note_id, owner in [("guest", None), ("alice-note", "alice")]:
            db.execute("INSERT INTO canvas_notes(id,owner_user_id,title,strokes_json,created_at,updated_at) VALUES(?,?,?,?,?,?)",
                       (note_id, owner, "Original", "[]", 10, 20))
        original = db.execute("SELECT * FROM canvas_notes ORDER BY id").fetchall()
        db.execute(ddl("note_sync_baselines"))
        db.execute(ddl("note_sync_baselines"))
        db.execute("PRAGMA user_version=11")
        self.assertEqual(db.execute("SELECT * FROM canvas_notes ORDER BY id").fetchall(), original)
        db.execute("INSERT INTO note_sync_baselines VALUES(?,?,?)",("alice-note","alice","a"*64))
        db.execute("INSERT INTO note_sync_baselines VALUES(?,?,?)",("alice-note","bob","b"*64))
        self.assertEqual(db.execute("SELECT digest FROM note_sync_baselines WHERE owner_user_id=?",("alice",)).fetchone(),("a"*64,))
        with self.assertRaises(sqlite3.IntegrityError):
            db.execute("INSERT INTO note_sync_baselines VALUES(?,?,?)",("alice-note","alice","c"*64))
        self.assertEqual(db.execute("SELECT * FROM canvas_notes ORDER BY id").fetchall(),original)

if __name__ == "__main__":
    unittest.main()
