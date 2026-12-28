import SwiftUI

/// Every icon the app draws. Each case is one Material Symbols (Rounded) image in the asset catalog:
/// 20 points at its natural size, kept as a vector and rendered as a template, so it takes the tint.
///
/// To add an icon, add a case, run `python3 scripts/fetch_icons.py` and commit the new imageset.
enum Icon: String, CaseIterable {
    case add
    case addCircle = "add_circle"
    case arrowBack = "arrow_back"
    case arrowDownward = "arrow_downward"
    case arrowUpward = "arrow_upward"
    case check
    case chevronLeft = "chevron_left"
    case chevronRight = "chevron_right"
    case closedCaption = "closed_caption"
    case code
    case copyright
    case delete
    case devices
    case expandLess = "expand_less"
    case expandMore = "expand_more"
    case fastForward = "fast_forward"
    case fastRewind = "fast_rewind"
    case gesture
    case help
    case home
    case info
    case keyboard
    case keyboardArrowDown = "keyboard_arrow_down"
    case keyboardArrowLeft = "keyboard_arrow_left"
    case keyboardArrowRight = "keyboard_arrow_right"
    case keyboardArrowUp = "keyboard_arrow_up"
    case keyboardBackspace = "keyboard_backspace"
    case keyboardCommandKey = "keyboard_command_key"
    case keyboardControlKey = "keyboard_control_key"
    case keyboardOptionKey = "keyboard_option_key"
    case keyboardReturn = "keyboard_return"
    case keyboardTab = "keyboard_tab"
    case language
    case link
    case linkOff = "link_off"
    case looksOne = "looks_one"
    case looksThree = "looks_3"
    case looksTwo = "looks_two"
    case menu
    case moreHoriz = "more_horiz"
    case playCircle = "play_circle"
    case playPause = "play_pause"
    case powerSettingsNew = "power_settings_new"
    case refresh
    case remove
    case search
    case settings
    case settingsInputAntenna = "settings_input_antenna"
    case shift
    case stopCircle = "stop_circle"
    case touchApp = "touch_app"
    case tune
    case tvRemote = "tv_remote"
    case volumeDown = "volume_down"
    case volumeOff = "volume_off"
    case volumeUp = "volume_up"

    /// The icon at its natural size.
    var image: Image {
        Image(rawValue)
    }
}

extension Label where Title == Text, Icon == Image {
    /// SwiftUI's `Label(_:image:)` takes an image name. This one takes an icon's image.
    init(_ titleKey: LocalizedStringKey, image: Image) {
        self.init { Text(titleKey) } icon: { image }
    }
}
