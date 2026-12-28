# Local recognition, explicit chemistry lookup

Passive handwriting analysis (including an ink-only notebook reopened and
reanalyzed) only detects a candidate compound name. It never requests PubChem
and does not wait on the network. Reopened recognized text can also surface a
candidate without a request. A student may tap **Look up in PubChem · online**
after reviewing the displayed candidate; only that detected term is sent for
name lookup. Existing online molecule previews, Pro 3D enrichment, and explicit
2D structure insertion remain available. An inserted structure stores its
image bytes with the note.

A network error leaves handwriting, recognized text, save/reopen and local
visualization usable. The lookup button allows retry. Changing the ink or
starting a new recognition invalidates the old lookup so late results do not
repopulate an unrelated study. This update does not change pretrained Digital
Ink accuracy, add a paid provider, or create a release.
