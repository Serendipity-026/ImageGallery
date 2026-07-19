on run argv
    if (count of argv) is not 1 then error "Expected one Phase 7 scenario"
    set scenarioName to item 1 of argv

    tell application "System Events"
        tell process "ImageGallery"
            set frontmost to true
            repeat 80 times
                if exists window 1 then exit repeat
                delay 0.1
            end repeat
            if not (exists window 1) then error "ImageGallery window did not appear"

            set windowPosition to position of window 1
            set windowSize to size of window 1
            set originX to item 1 of windowPosition
            set originY to item 2 of windowPosition
            set windowWidth to item 1 of windowSize

            if scenarioName is "scroll" then
                click at {originX + 620, originY + 260}
                repeat 16 times
                    key code 121
                    delay 0.16
                end repeat
                repeat 8 times
                    key code 116
                    delay 0.16
                end repeat
            else if scenarioName is "resize" then
                set size of window 1 to {900, 680}
                delay 1.5
                set size of window 1 to {1440, 900}
                delay 1.5
                set size of window 1 to {1100, 760}
                delay 1.5
                set size of window 1 to {1280, 800}
            else if scenarioName is "filter" then
                -- Click the always-visible trailing NSSearchField directly.
                -- Repeated Command-F routing can be swallowed by AppKit after
                -- a prior run restores toolbar first-responder state.
                click at {originX + windowWidth - 190, originY + 42}
                delay 0.5
                keystroke "a" using command down
                key code 51
                keystroke "phase7-099"
                delay 2.0
                keystroke "a" using command down
                key code 51
                delay 2.0
                key code 53
            else if scenarioName is "viewer" then
                click at {originX + 500, originY + 260}
                delay 0.5
                key code 36 using command down
                delay 2.0
                key code 124
                delay 1.0
                key code 123
                delay 1.0
                key code 53
            else
                error "Unsupported Phase 7 scenario: " & scenarioName
            end if
        end tell
    end tell
end run
