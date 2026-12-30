/*
 * This file is part of the Code::Blocks IDE and licensed under the GNU Lesser General Public License, version 3
 * http://www.gnu.org/licenses/lgpl-3.0.html
 */

#ifndef CODEBLOCKS_EDITOR_HELPER_H
#define CODEBLOCKS_EDITOR_HELPER_H

#include "settings.h" // DLLIMPORT
#include <set>
#include <wx/string.h>

class wxScintilla;

namespace cb
{
/// Function which is used to setup the markers for the folding margin in an editor control.
/// The id is the value stored in editor:folding/indicator config
DLLIMPORT void SetFoldingMarkers(wxScintilla *stc, int id);

DLLIMPORT void UnderlineFoldedLines(wxScintilla *stc, bool underline);

/** Sub-styles of wxSCI_C_IDENTIFIER used for semantic token colouring.
  *
  * Scintilla 3.7.5 has no dedicated C++ class/method/variable styles. The C++
  * lexer can, however, reclassify identifiers through sub-styles. Three of
  * them are reserved here; their inactive-code counterparts are +0x40.
  * The values are allocated at runtime and verified by
  * EnsureSemanticTokenStyles(), so a different Scintilla allocation would be
  * detected instead of silently applying colours to the wrong styles.
  */
enum SemanticTokenStyle
{
    styleSemanticClass    = 128,
    styleSemanticMethod   = 129,
    styleSemanticVariable = 130,
    styleSemanticCount    = 3
};

/// Make sure the three semantic identifier sub-styles are allocated on \p stc.
/// Returns false when the control is null or Scintilla did not return the
/// expected style numbers.
DLLIMPORT bool EnsureSemanticTokenStyles(wxScintilla* stc);

/// Replace the semantic identifier lists on \p stc.
/// Identifiers are separated by spaces, tabs or newlines. This resets the
/// lexer classifiers first, because wxScintilla::SetIdentifiers() appends.
/// Call this after SetLexer() and before the final Colourise().
DLLIMPORT bool SetSemanticIdentifiers(wxScintilla* stc,
                                      const wxString& classes,
                                      const wxString& methods,
                                      const wxString& variables);

/// Same as above, but takes the identifier sets directly and removes
/// duplicates between them (class > method > variable) before applying.
DLLIMPORT bool SetSemanticIdentifiers(wxScintilla* stc,
                                      std::set<wxString> classes,
                                      std::set<wxString> methods,
                                      std::set<wxString> variables);
} // namespace cb

#endif // CODEBLOCKS_EDITOR_HELPER_H
