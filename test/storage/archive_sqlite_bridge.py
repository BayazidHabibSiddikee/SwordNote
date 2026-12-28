"""Host-only SQLite bridge for the Dart archive repository integration test."""
import json
import re
import sqlite3
import sys
from pathlib import Path

source = (Path(__file__).resolve().parents[2] /
          'lib/features/canvas/data/canvas_repository.dart').read_text()
source += (Path(__file__).resolve().parents[2] / 'lib/features/sources/data/pdf_bookshelf_repository.dart').read_text()
db = sqlite3.connect(sys.argv[1] if len(sys.argv) > 1 else ':memory:', isolation_level=None)
db.row_factory = sqlite3.Row
for name in ('canvas_notes', 'note_formula_pins', 'note_study_content',
             'note_card_reviews', 'study_projects', 'study_project_notes',
             'study_note_links', 'note_reading_sources', 'note_source_annotations', 'note_pdf_documents', 'note_pdf_chunks', 'note_sync_baselines'):
    ddl = re.search(r"'''\s*(CREATE TABLE (?:IF NOT EXISTS )?" + name +
                    r" \(.*?\))\s*'''", source, re.S).group(1)
    db.execute(ddl.replace("CREATE TABLE ", "CREATE TABLE IF NOT EXISTS ", 1) if "IF NOT EXISTS" not in ddl else ddl)

for line in sys.stdin:
    try:
        call = json.loads(line)
        cursor = db.execute(call['sql'], call.get('args', []))
        print(json.dumps({'rows': [dict(row) for row in cursor.fetchall()],
                          'id': cursor.lastrowid, 'changed': cursor.rowcount}), flush=True)
    except Exception as error:
        print(json.dumps({'error': str(error)}), flush=True)
