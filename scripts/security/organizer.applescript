-- Run only on an ephemeral macOS runner containing the freshly built NOCTO archive.
on run argv
    set exportDirectory to item 1 of argv
    tell application "System Events"
        tell application process "Xcode"
            set frontmost to true
            set organizerWindow to missing value
            repeat with attempt from 1 to 45
                repeat with candidate in windows
                    set windowName to name of candidate as text
                    if windowName contains "Archives" or windowName contains "Organizer" then
                        set organizerWindow to contents of candidate
                        exit repeat
                    end if
                end repeat
                if organizerWindow is not missing value then exit repeat
                if attempt is 6 then
                    set windowMenu to menu 1 of menu bar item "Window" of menu bar 1
                    if exists menu item "Organizer" of windowMenu then click menu item "Organizer" of windowMenu
                end if
                delay 1
            end repeat
            if organizerWindow is missing value then error "Organizer unavailable. Xcode windows on the isolated runner: " & (name of windows as text)
            set archiveRow to missing value
            repeat with elementRef in (entire contents of organizerWindow)
                if role of elementRef is "AXRow" then
                    try
                        if selected of elementRef and (role of parent of elementRef is "AXTable") then set archiveRow to contents of elementRef
                    end try
                end if
            end repeat
            if archiveRow is missing value then error "No selected archive row in the Organizer table"
            perform action "AXShowMenu" of archiveRow
            delay 1
            set exportItem to missing value
            repeat with itemRef in (entire contents of organizerWindow)
                if role of itemRef is "AXMenuItem" and (name of itemRef starts with "Generate Privacy Report") then set exportItem to contents of itemRef
            end repeat
            if exportItem is missing value then error "Generate Privacy Report menu item unavailable"
            click exportItem
            repeat 15 times
                if exists sheet 1 of organizerWindow then exit repeat
                delay 1
            end repeat
            if not (exists sheet 1 of organizerWindow) then error "Privacy Report export sheet unavailable"
            keystroke "g" using {command down, shift down}
            delay 0.5
            keystroke exportDirectory
            key code 36
            delay 1
            click button "Save" of sheet 1 of organizerWindow
        end tell
    end tell
end run
