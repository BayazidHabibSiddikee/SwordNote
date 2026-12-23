enum StudyRelation {
  related('Related to', 'Related from'),
  explains('Explains', 'Explained by'),
  prerequisite('Prerequisite for', 'Requires'),
  appliesTo('Applies to', 'Application of'),
  contrasts('Contrasts with', 'Contrasted by');

  const StudyRelation(this.outgoing, this.incoming);
  final String outgoing, incoming;
}

class StudyProject {
  StudyProject({
    required this.id,
    required this.title,
    required List<String> noteIds,
  }) : noteIds = List.unmodifiable(noteIds);
  final String id, title;
  final List<String> noteIds;
  static String validateTitle(String raw) {
    final title = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (title.isEmpty || title.length > 80)
      throw const FormatException('Use a project name of 1–80 characters.');
    return title;
  }
}

class StudyConnection {
  const StudyConnection({
    required this.id,
    required this.otherNoteId,
    required this.otherTitle,
    required this.relation,
    required this.outgoing,
  });
  final String id, otherNoteId, otherTitle;
  final StudyRelation relation;
  final bool outgoing;
  String get label => outgoing ? relation.outgoing : relation.incoming;
}
