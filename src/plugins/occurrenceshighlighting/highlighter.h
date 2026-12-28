/*
 * This file is part of the Code::Blocks IDE and licensed under the GNU General Public License, version 3
 * http://www.gnu.org/licenses/gpl-3.0.html
 */

#ifndef HIGHLIGHTER_H
#define HIGHLIGHTER_H

// For compilers that support precompilation, includes <wx/wx.h>
#include <wx/wxprec.h>

#ifndef WX_PRECOMP
    #include <wx/wx.h>
#endif

#include <set>

#include <editor_hooks.h>

class cbStyledTextCtrl;

class Highlighter
{
    public:
        Highlighter(std::set<wxString> &texts);
        virtual ~Highlighter();
        void Call(cbEditor*, wxScintillaEvent&);

        void TextsChanged();

    private:
        void OnEditorUpdateUI(cbEditor *ctrl);

        void ClearAllIndications(cbStyledTextCtrl* stc)const;
        void ClearAllIndications()const;
        void DoSetIndications(cbEditor* ctrl, const struct HighlighterConfig& config);
        void OnEditorChangeTextRange(cbEditor* ctrl, int start, int end);
        void HighlightOccurrencesOfSelection(cbEditor* ctrl);

        std::set<wxString>&           m_Texts;
        bool                  m_AlreadyChecked;
        cbEditor*             m_OldCtrl;
        wxArrayInt            m_InvalidatedRangesStart;
        wxArrayInt            m_InvalidatedRangesEnd;
        std::pair<long, long> m_HighlightSelectedOccurencesLastPos;
        cbStyledTextCtrl*     m_OldHighlightSelectionCtrl;
};

#endif // HIGHLIGHTER_H
