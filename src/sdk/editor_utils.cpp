/*
 * This file is part of the Code::Blocks IDE and licensed under the GNU Lesser General Public License, version 3
 * http://www.gnu.org/licenses/lgpl-3.0.html
 */

#include "sdk_precomp.h"
#include "editor_utils.h"

#include <wx/tokenzr.h>

#ifndef CB_PRECOMP
    #include <wx/wxscintilla.h>

    #include "logmanager.h"
    #include "manager.h"
#endif // CB_PRECOMP

namespace cb
{

static void SetMarkerStyle(wxScintilla *stc, int marker, int markerType, wxColor fore, wxColor back)
{
    stc->MarkerDefine(marker, markerType);
    stc->MarkerSetForeground(marker, fore);
    stc->MarkerSetBackground(marker, back);
}

void SetFoldingMarkers(wxScintilla *stc, int id)
{
    wxColor f(0xff, 0xff, 0xff); // foreground colour
    wxColor b(0x80, 0x80, 0x80); // background colour
    // Arrow
    if (id == 0)
    {
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEROPEN,    wxSCI_MARK_ARROWDOWN,  f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDER,        wxSCI_MARK_ARROW,      f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERSUB,     wxSCI_MARK_BACKGROUND, f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERTAIL,    wxSCI_MARK_BACKGROUND, f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEREND,     wxSCI_MARK_ARROW,      f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEROPENMID, wxSCI_MARK_ARROWDOWN,  f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERMIDTAIL, wxSCI_MARK_BACKGROUND, f, b);
    }
    // Circle
    else if (id == 1)
    {
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEROPEN,    wxSCI_MARK_CIRCLEMINUS,          f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDER,        wxSCI_MARK_CIRCLEPLUS,           f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERSUB,     wxSCI_MARK_VLINE,                f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERTAIL,    wxSCI_MARK_LCORNERCURVE,         f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEREND,     wxSCI_MARK_CIRCLEPLUSCONNECTED,  f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEROPENMID, wxSCI_MARK_CIRCLEMINUSCONNECTED, f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERMIDTAIL, wxSCI_MARK_TCORNER,              f, b);
    }
    // Square
    else if (id == 2)
    {
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEROPEN,    wxSCI_MARK_BOXMINUS,          f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDER,        wxSCI_MARK_BOXPLUS,           f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERSUB,     wxSCI_MARK_VLINE,             f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERTAIL,    wxSCI_MARK_LCORNER,           f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEREND,     wxSCI_MARK_BOXPLUSCONNECTED,  f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEROPENMID, wxSCI_MARK_BOXMINUSCONNECTED, f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERMIDTAIL, wxSCI_MARK_TCORNER,           f, b);
    }
    // Simple
    else if (id == 3)
    {
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEROPEN,    wxSCI_MARK_MINUS,      f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDER,        wxSCI_MARK_PLUS,       f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERSUB,     wxSCI_MARK_BACKGROUND, f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERTAIL,    wxSCI_MARK_BACKGROUND, f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEREND,     wxSCI_MARK_PLUS,       f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDEROPENMID, wxSCI_MARK_MINUS,      f, b);
        SetMarkerStyle(stc, wxSCI_MARKNUM_FOLDERMIDTAIL, wxSCI_MARK_BACKGROUND, f, b);
    }
}

void UnderlineFoldedLines(wxScintilla *stc, bool underline)
{
    stc->SetFoldFlags(underline ? wxSCI_FOLDFLAG_LINEAFTER_CONTRACTED : 0);
}

bool EnsureSemanticTokenStyles(wxScintilla* stc)
{
    if (!stc)
        return false;

    // A live lexer instance is created by SetLexer(). An already allocated
    // range belongs to that instance, so reuse it instead of leaking slots.
    // Validate the length too: a shorter range would silently ignore
    // SetIdentifiers() for the remaining semantic styles.
    const int start = stc->GetSubStylesStart(wxSCI_C_IDENTIFIER);
    if (start > 0)
    {
        const int length = stc->GetSubStylesLength(wxSCI_C_IDENTIFIER);
        if (start == styleSemanticClass && length >= styleSemanticCount)
            return true;
        Manager::Get()->GetLogManager()->DebugLog(wxString::Format(
            "Semantic highlighting: unexpected identifier sub-styles (start=%d, length=%d; expected %d, >=%d)",
            start, length, (int)styleSemanticClass, (int)styleSemanticCount));
        return false;
    }

    // Scintilla 3.7.5 starts sub-styles at 0x80. No other code in this tree
    // allocates sub-styles, so asking for three slots gives 128, 129 and 130.
    // A negative return (no slots left) or a different base is rejected.
    const int allocated = stc->AllocateSubStyles(wxSCI_C_IDENTIFIER, styleSemanticCount);
    const int length = stc->GetSubStylesLength(wxSCI_C_IDENTIFIER);
    if (allocated == styleSemanticClass && length >= styleSemanticCount)
    {
        Manager::Get()->GetLogManager()->DebugLog("Semantic highlighting: EnsureSemanticTokenStyles: allocated sub-styles");
        return true;
    }
    Manager::Get()->GetLogManager()->DebugLog(wxString::Format(
        "Semantic highlighting: could not allocate identifier sub-styles (returned=%d, length=%d; expected %d, >=%d)",
        allocated, length, (int)styleSemanticClass, (int)styleSemanticCount));
    return false;
}

/// A name can only belong to one classifier; keep the most specific kind.
static void RemoveSemanticDuplicates(std::set<wxString>& classes,
                                     std::set<wxString>& methods,
                                     std::set<wxString>& variables)
{
    for (const wxString& name : classes)
    {
        methods.erase(name);
        variables.erase(name);
    }
    for (const wxString& name : methods)
        variables.erase(name);
}

static std::set<wxString> ParseSemanticNames(const wxString& names)
{
    std::set<wxString> result;
    wxStringTokenizer tokenizer(names, " \t\r\n");
    while (tokenizer.HasMoreTokens())
        result.insert(tokenizer.GetNextToken());
    return result;
}

static wxString JoinSemanticNames(const std::set<wxString>& names)
{
    wxString result;
    for (std::set<wxString>::const_iterator it = names.begin(); it != names.end(); ++it)
    {
        if (!result.empty())
            result += _T(' ');
        result += *it;
    }
    return result;
}

bool SetSemanticIdentifiers(wxScintilla* stc,
                            const wxString& classes,
                            const wxString& methods,
                            const wxString& variables)
{
    return SetSemanticIdentifiers(stc,
                                  ParseSemanticNames(classes),
                                  ParseSemanticNames(methods),
                                  ParseSemanticNames(variables));
}

bool SetSemanticIdentifiers(wxScintilla* stc,
                            std::set<wxString> classes,
                            std::set<wxString> methods,
                            std::set<wxString> variables)
{
    if (!stc)
        return false;

    RemoveSemanticDuplicates(classes, methods, variables);

    // wxScintilla::SetIdentifiers() appends to a classifier. Freeing first
    // also clears the cached word-to-style maps, which is required when a
    // theme or the semantic lists change at runtime.
    stc->FreeSubStyles();
    if (!EnsureSemanticTokenStyles(stc))
        return false;

    stc->SetIdentifiers(styleSemanticClass,    JoinSemanticNames(classes));
    stc->SetIdentifiers(styleSemanticMethod,   JoinSemanticNames(methods));
    stc->SetIdentifiers(styleSemanticVariable, JoinSemanticNames(variables));
    Manager::Get()->GetLogManager()->DebugLog("Semantic highlighting: SetSemanticIdentifiers: identifiers set");
    return true;
}

} // namespace cb
