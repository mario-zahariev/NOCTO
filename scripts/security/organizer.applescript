-- Run only on an ephemeral macOS runner containing the freshly built NOCTO archive.
on run argv
    set exportDirectory to item 1 of argv
    tell application "System Events"
        tell application process "Xcode"
            set frontmost to true
            repeat 30 times
                if exists window "Archives" then exit repeat
                delay 1
            end repeat
            if not (exists window "Archives") then error "Archives window unavailable"
            set archiveRow to missing value
            repeat with elementRef in (entire contents of window "Archives")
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
            repeat with itemRef in (entire contents of window "Archives")
                if role of itemRef is "AXMenuItem" and (name of itemRef starts with "Generate Privacy Report") then set exportItem to contents of itemRef
            end repeat
            if exportItem is missing value then error "Generate Privacy Report menu item unavailable"
            click exportItem
            repeat 15 times
                if exists sheet 1 of window "Archives" then exit repeat
                delay 1
            end repeat
            if not (exists sheet 1 of window "Archives") then error "Privacy Report export sheet unavailable"
            keystroke "g" using {command down, shift down}
            delay 0.5
            keystroke exportDirectory
            key code 36
            delay 1
            click button "Save" of sheet 1 of window "Archives"
        end tell
    end tell
end run
