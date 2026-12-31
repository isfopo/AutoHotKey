#Requires AutoHotkey v2.0

; Finds and selects tabs in Windows Terminal.

; Selects the tab with this title if there is exactly one. Returns how many there are.
; With clean, it compares the titles without their status symbols.
SelectOnlyTab(window, title, clean := false) {
    static UIA_ControlTypePropertyId := 30003, UIA_TabItemControlTypeId := 50019
    static UIA_SelectionItemPatternId := 10010, TreeScope_Descendants := 4, VT_I4 := 3
    static uia := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
    matches := 0, root := 0, condition := 0, tabs := 0, match := 0
    try {
        ComCall(6, uia, "Ptr", window, "Ptr*", &root)  ; ElementFromHandle
        value := Buffer(24, 0)
        NumPut("UShort", VT_I4, value), NumPut("Int", UIA_TabItemControlTypeId, value, 8)
        ComCall(23, uia, "Int", UIA_ControlTypePropertyId, "Ptr", value, "Ptr*", &condition)  ; CreatePropertyCondition
        ComCall(6, root, "Int", TreeScope_Descendants, "Ptr", condition, "Ptr*", &tabs)  ; FindAll
        ComCall(3, tabs, "Int*", &count := 0)  ; Length
        Loop count {
            ComCall(4, tabs, "Int", A_Index - 1, "Ptr*", &tab := 0)  ; GetElement
            ComCall(23, tab, "Ptr*", &text := 0)  ; CurrentName
            name := text ? StrGet(text) : ""
            DllCall("oleaut32\SysFreeString", "Ptr", text)
            if ((clean ? CleanTabTitle(name) : name) == title && ++matches = 1)
                match := tab
            else
                ObjRelease(tab)
        }
        if (matches = 1) {
            ComCall(16, match, "Int", UIA_SelectionItemPatternId, "Ptr*", &pattern := 0)  ; GetCurrentPattern
            ComCall(3, pattern, "HRESULT")  ; Select
            ObjRelease(pattern)
        }
    }
    for pointer in [root, condition, tabs, match]
        if (pointer)
            ObjRelease(pointer)
    return matches
}

; Removes the changing symbol that Claude Code puts before a title
CleanTabTitle(title) => RegExReplace(title, "^[^\p{L}\p{N}\p{P}]+(?=.)")
